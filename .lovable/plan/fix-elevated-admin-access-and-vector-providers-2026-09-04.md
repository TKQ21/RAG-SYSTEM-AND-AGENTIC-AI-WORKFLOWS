# Fix elevated admin access and vector providers

## What will change
- Fix admin role resolution so the verified elevated account can reach company management reliably.
- Keep the normal Admin dashboard unchanged and replace its visible Companies tab with a discreet **S** icon at the end of the admin tabs.
- Keep company creation, status, domains, members, roles, and tenant moves exclusively behind the server-verified elevated role.
- Restore the project’s generated environment connection file through the managed backend connection rather than hardcoding credentials.
- Store Pinecone and Qdrant credentials in encrypted backend secrets and wire provider settings to actual backend configuration without exposing keys in the browser.

## Technical details
- Resolve elevated authorization from the existing database-backed role check, not email or browser storage.
- Prevent stale/hidden company tab state when elevated access is unavailable.
- Add provider endpoint/index configuration validation where required; API keys remain server-only.
- Validate with type checks/build logs and an authenticated browser flow if a managed auth session is available.
