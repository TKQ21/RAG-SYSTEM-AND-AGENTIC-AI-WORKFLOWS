# Multi-Tenant (Company) SaaS Conversion + Delete Fix

## 1. Why documents don't delete today

`chat_history.document_id` has a foreign key to `documents.id` with no delete rule. As soon as a document is referenced by a chat message, deleting the document fails with a foreign-key error — and in the user-facing delete path that error is never surfaced, so the UI just silently keeps the document.

Fix: change that foreign key to clear the reference on delete (`ON DELETE SET NULL`), delete chunks + document in one server-side function, and surface any error in the UI toast.

## 2. Tenant model (one app, one database, full isolation)

New tables:

- `companies` — `company_name`, `company_code` (unique), `status` (active/inactive)
- `profiles` — one row per user: `company_id`, `email`, `name`, created/updated stamps
- `app_role` enum extended to `super_admin`, `company_admin`, `company_user`; roles stay in the existing `user_roles` table (never on profiles)

`company_id` added to: `documents`, `document_chunks`, `knowledge_spaces`, `space_members`, `chat_sessions`, `chat_history`, `search_logs`.

Security helpers (all `SECURITY DEFINER`, so nothing is readable from the client):

- `current_company_id()` — reads the caller's company from `profiles`, never from the request
- `is_super_admin()`, `is_company_admin()`
- A trigger on every tenant table forces `company_id = current_company_id()` on insert and blocks changing it on update, so a client-supplied `company_id` is ignored entirely.

## 3. RLS rewrite

Every tenant table's policies are replaced with: `company_id = current_company_id() OR is_super_admin()`, plus the existing per-user ownership rules for personal rows. Writes additionally require the correct role (company admins for documents/spaces/users, everyone for their own chat). `companies` is readable only for your own company (super admin sees all); only super admin can insert/update/deactivate.

## 4. RAG retrieval isolation (filter at the database level)

`match_document_chunks` gains a mandatory company filter resolved *inside* the function from `current_company_id()` — the SQL `WHERE` clause carries `dc.company_id = <caller's company>`, so the vector index search itself never crosses tenants. No post-filtering anywhere. Same in the keyword-fallback and neighbour-expansion queries in the `agent-chat` function, and in the admin RPCs (`admin_user_overview`, `admin_recent_queries`, `admin_recent_documents`, `admin_all_spaces`) which become company-scoped unless the caller is super admin.

## 5. Login with Company Code

`/auth` gets a Company Code field alongside email + password. Flow:
1. Sign in with email/password.
2. Server-side function verifies the entered code matches the company on the user's profile and that the company is `active`; a mismatch signs the session straight back out.
3. Session then carries the user; authorization always derives the company from the database, never from the form.

Sign-up is by invitation only: a company admin (or super admin) creates users for their company, so a new account can never pick its own tenant.

## 6. Dashboards

- Existing `/admin` design is kept. It becomes automatically company-scoped: company name in the header, and only that company's users, documents, spaces, logs and stats. No company selector.
- New `/super-admin` area (super admin only, reusing the same visual style): create companies, list them with usage counts, activate/deactivate, create/manage company admins, cross-company stats.

## 7. Existing data migration (no deletion)

The migration creates one company for your current data and assigns every existing user, space, document, chunk, chat session, message and log to it. Default: `company_name = "NEXUS RAG"`, `company_code = "NEXUS"` — tell me if you want a different name/code and I'll use that instead. Nothing is dropped or emptied.

## 8. Acceptance tests

After implementation I'll run the isolation tests end-to-end in a browser against two seeded companies: cross-company document listing, RAG answers, direct-ID access attempts, forged `company_id` on upload, company admin reaching super-admin routes, and super admin managing all companies — and report each result.

## Technical notes

- Two migrations: (a) schema + company_id backfill + triggers + RLS, (b) function/RPC rewrites, so the backfill is verifiable before policies tighten.
- Edge functions touched: `agent-chat`, `process-document`, `ingest-source`, `reindex-document`, `suggest-followups` — each resolves company from the verified JWT and stamps it on writes.
- Front end touched: `Auth.tsx`, `useRole.ts` (adds `companyId`, `isSuperAdmin`), `Admin.tsx`, `SpaceManager.tsx`, `useAgentChat.ts`, `useSpaces.ts`, `App.tsx` routes. No redesign.
