import { useCallback, useEffect, useState } from "react";
import { Building2, Plus, RefreshCw, Power, Globe, Users, ShieldCheck, KeyRound, FileText, Search } from "lucide-react";
import { toast } from "sonner";
import { supabase } from "@/integrations/supabase/client";
import { formatDate } from "@/lib/format";
import { getCompanyStatusLabel, getNextCompanyStatus, isCompanyActive } from "@/lib/companyStatus";

interface CompanyRow {
  id: string;
  company_name: string;
  company_code: string;
  status: string;
  created_at: string;
  user_count: number;
  doc_count: number;
  chunk_count: number;
  query_count: number;
}

interface CompanyUserRow {
  user_id: string;
  email: string | null;
  name: string | null;
  roles: string[];
  created_at: string;
}

const api = () => supabase as any;

/** Multi-company control surface. Only rendered for a verified top-level account. */
export function CompanyManager() {
  const [rows, setRows] = useState<CompanyRow[]>([]);
  const [busy, setBusy] = useState(false);
  const [openId, setOpenId] = useState<string | null>(null);
  const [members, setMembers] = useState<Record<string, CompanyUserRow[]>>({});
  const [activity, setActivity] = useState<Record<string, { documents: any[]; queries: any[] }>>({});
  const [name, setName] = useState("");
  const [code, setCode] = useState("");
  const [domain, setDomain] = useState("");
  const [password, setPassword] = useState("");

  const load = useCallback(async () => {
    setBusy(true);
    const { data, error } = await api().rpc("super_admin_companies");
    if (error) toast.error(error.message);
    setRows((data as CompanyRow[]) || []);
    setBusy(false);
  }, []);

  useEffect(() => { load(); }, [load]);

  const loadUsers = async (companyId: string) => {
    const { data, error } = await api().rpc("super_admin_company_users", { _company_id: companyId });
    if (error) { toast.error(error.message); return; }
    setMembers((m) => ({ ...m, [companyId]: (data as CompanyUserRow[]) || [] }));
  };

  const loadActivity = async (companyId: string) => {
    const { data, error } = await api().rpc("super_admin_company_activity", { _company_id: companyId, _limit: 50 });
    if (error) { toast.error(error.message); return; }
    setActivity((a) => ({ ...a, [companyId]: (data as any) || { documents: [], queries: [] } }));
  };

  const toggleOpen = async (companyId: string) => {
    if (openId === companyId) { setOpenId(null); return; }
    setOpenId(companyId);
    if (!members[companyId]) await loadUsers(companyId);
    if (!activity[companyId]) await loadActivity(companyId);
  };

  const create = async () => {
    if (!name.trim() || !code.trim()) { toast.error("Name and access code are required"); return; }
    if (password.trim().length < 6) { toast.error("Admin password must be at least 6 characters"); return; }
    const { error } = await api().rpc("super_admin_create_company_full", {
      _name: name.trim(),
      _code: code.trim().toUpperCase(),
      _domain: domain.trim() ? domain.trim().toLowerCase() : null,
      _password: password.trim(),
    });
    if (error) { toast.error(error.message); return; }
    toast.success("Company created");
    setName(""); setCode(""); setDomain(""); setPassword("");
    load();
  };

  const setCompanyPassword = async (id: string, value: string): Promise<boolean> => {
    if (value.trim().length < 6) {
      toast.error("Use at least 6 characters for the company admin password");
      return false;
    }
    const { error } = await api().rpc("super_admin_set_company_password", { _company_id: id, _password: value.trim() });
    if (error) { toast.error(error.message); return false; }
    toast.success("Company admin password updated");
    return true;
  };


  const setStatus = async (id: string, status: string) => {
    const { error } = await api().rpc("super_admin_set_company_status", { _company_id: id, _status: status });
    if (error) { toast.error(error.message); return; }
    toast.success(status === "active" ? "Company activated" : "Company suspended; Admin access is blocked");
    await load();
  };

  const setCompanyDomain = async (id: string, value: string) => {
    const { error } = await api().rpc("super_admin_set_company_domain", {
      _company_id: id,
      _domain: value.trim() ? value.trim().toLowerCase() : null,
    });
    if (error) { toast.error(error.message); return; }
    toast.success("Email domain updated");
    load();
  };

  const setRole = async (userId: string, role: string, enabled: boolean, companyId: string) => {
    const { error } = await api().rpc("super_admin_set_role", { _user_id: userId, _role: role, _enabled: enabled });
    if (error) { toast.error(error.message); return; }
    toast.success("Access updated");
    loadUsers(companyId);
  };

  const moveUser = async (userId: string, companyId: string, fromCompanyId: string) => {
    const { error } = await api().rpc("super_admin_set_user_company", { _user_id: userId, _company_id: companyId });
    if (error) { toast.error(error.message); return; }
    toast.success("User moved");
    loadUsers(fromCompanyId);
    load();
  };

  return (
    <div className="space-y-4">
      {/* Create */}
      <div className="rounded-xl border border-neon-pink/25 bg-card/50 p-4">
        <div className="mb-3 flex items-center justify-between gap-2">
          <div className="flex items-center gap-2 text-[11px] font-bold uppercase tracking-wider text-neon-pink">
            <Building2 className="h-3.5 w-3.5" /> Companies ({rows.length})
          </div>
          <button
            onClick={load}
            className="flex items-center gap-1.5 rounded-lg border border-border px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-muted-foreground hover:text-foreground"
          >
            <RefreshCw className={`h-3 w-3 ${busy ? "animate-spin" : ""}`} /> Refresh
          </button>
        </div>
        <div className="flex flex-wrap gap-2">
          <input
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="Company name"
            className="min-w-[160px] flex-1 rounded-lg border border-border bg-background px-2.5 py-1.5 text-xs text-foreground outline-none focus:border-neon-pink/50"
          />
          <input
            value={code}
            onChange={(e) => setCode(e.target.value)}
            placeholder="Access code (e.g. ACME01)"
            className="min-w-[150px] rounded-lg border border-border bg-background px-2.5 py-1.5 text-xs uppercase text-foreground outline-none focus:border-neon-cyan/50"
          />
          <input
            value={domain}
            onChange={(e) => setDomain(e.target.value)}
            placeholder="Email domain (optional)"
            className="min-w-[160px] rounded-lg border border-border bg-background px-2.5 py-1.5 text-xs text-foreground outline-none focus:border-neon-purple/50"
          />
          <input
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            placeholder="Company admin password"
            className="min-w-[170px] rounded-lg border border-border bg-background px-2.5 py-1.5 text-xs text-foreground outline-none focus:border-neon-green/50"
          />

          <button
            onClick={create}
            className="flex items-center gap-1.5 rounded-lg border border-neon-pink/40 bg-neon-pink/10 px-3 py-1.5 text-[10px] font-bold uppercase tracking-wider text-neon-pink hover:bg-neon-pink/20"
          >
            <Plus className="h-3 w-3" /> Create
          </button>
        </div>
      </div>

      {/* List */}
      <div className="space-y-2">
        {rows.length === 0 && (
          <p className="rounded-xl border border-border/50 bg-card/40 p-4 text-[11px] text-muted-foreground">
            No companies yet — create the first one above.
          </p>
        )}
        {rows.map((c) => {
          const open = openId === c.id;
          const list = members[c.id] || [];
          return (
            <div key={c.id} className="rounded-xl border border-border/50 bg-card/40">
              <button
                onClick={() => toggleOpen(c.id)}
                className="flex w-full flex-wrap items-center gap-2 px-3 py-2.5 text-left text-[11px]"
              >
                <span className="min-w-0 flex-1 truncate font-bold text-foreground">{c.company_name}</span>
                <span className="rounded border border-neon-cyan/30 bg-neon-cyan/10 px-1.5 py-0.5 font-mono text-[10px] text-neon-cyan">
                  {c.company_code}
                </span>
                <span
                  className={`rounded border px-1.5 py-0.5 font-mono text-[10px] ${
                    isCompanyActive(c.status)
                      ? "border-neon-green/30 bg-neon-green/10 text-neon-green"
                      : "border-neon-red/30 bg-neon-red/10 text-neon-red"
                  }`}
                >
                  {getCompanyStatusLabel(c.status)}
                </span>
                <span className="font-mono text-[10px] text-muted-foreground">
                  {c.user_count} users · {c.doc_count} docs · {c.chunk_count} chunks · {c.query_count} queries
                </span>
                <span className="font-mono text-[10px] text-muted-foreground">{formatDate(c.created_at)}</span>
              </button>

              {open && (
                <div className="space-y-3 border-t border-border/40 px-3 py-3">
                  <div className="flex flex-wrap items-center gap-2">
                    <button
                      onClick={() => setStatus(c.id, getNextCompanyStatus(c.status))}
                      className="flex items-center gap-1.5 rounded-lg border border-neon-red/40 px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-neon-red hover:bg-neon-red/10"
                    >
                      <Power className="h-3 w-3" /> {isCompanyActive(c.status) ? "Suspend" : "Activate"}
                    </button>
                    <DomainEditor onSave={(v) => setCompanyDomain(c.id, v)} />
                  </div>

                  <div className="rounded-lg border border-neon-green/20 bg-background/30 p-2.5">
                    <p className="mb-1 text-[10px] font-bold uppercase tracking-wider text-neon-green">Company admin password</p>
                    <p className="mb-2 text-[10px] text-muted-foreground">Saved passwords cannot be viewed. Set or reset one here, then use it with this company name or access code on the Admin screen.</p>
                    <PasswordEditor onSave={(v) => setCompanyPassword(c.id, v)} />
                  </div>

                  <ActivityPanel data={activity[c.id]} />



                  <div>
                    <div className="mb-1.5 flex items-center gap-1.5 text-[10px] font-bold uppercase tracking-wider text-neon-purple">
                      <Users className="h-3 w-3" /> Members ({list.length})
                    </div>
                    {list.length === 0 ? (
                      <p className="text-[11px] text-muted-foreground">No users in this company yet.</p>
                    ) : (
                      <ul className="space-y-1.5">
                        {list.map((u) => {
                          const isCompanyAdmin = u.roles?.includes("company_admin");
                          return (
                            <li
                              key={u.user_id}
                              className="flex flex-wrap items-center gap-2 rounded-lg border border-border/40 bg-background/40 px-2.5 py-1.5 text-[11px]"
                            >
                              <span className="min-w-0 flex-1 truncate font-mono text-[11px] text-neon-cyan">
                                {u.email || u.user_id}
                              </span>
                              <span className="font-mono text-[10px] text-muted-foreground">
                                {isCompanyAdmin ? "admin" : "user"}
                              </span>
                              <button
                                onClick={() => setRole(u.user_id, "company_admin", !isCompanyAdmin, c.id)}
                                className="flex items-center gap-1 rounded border border-neon-green/40 px-2 py-0.5 text-[10px] font-bold uppercase tracking-wider text-neon-green hover:bg-neon-green/10"
                              >
                                <ShieldCheck className="h-3 w-3" /> {isCompanyAdmin ? "Revoke admin" : "Make admin"}
                              </button>
                              <select
                                value={c.id}
                                onChange={(e) => moveUser(u.user_id, e.target.value, c.id)}
                                className="rounded border border-border bg-background px-1.5 py-0.5 text-[10px] text-foreground outline-none"
                              >
                                {rows.map((r) => (
                                  <option key={r.id} value={r.id}>{r.company_name}</option>
                                ))}
                              </select>
                            </li>
                          );
                        })}
                      </ul>
                    )}
                  </div>
                </div>
              )}
            </div>
          );
        })}
      </div>
    </div>
  );
}

function DomainEditor({ onSave }: { onSave: (value: string) => void }) {
  const [value, setValue] = useState("");
  return (
    <div className="flex items-center gap-1.5">
      <Globe className="h-3 w-3 text-neon-purple" />
      <input
        value={value}
        onChange={(e) => setValue(e.target.value)}
        placeholder="email domain"
        className="w-[160px] rounded-lg border border-border bg-background px-2 py-1 text-[11px] text-foreground outline-none focus:border-neon-purple/50"
      />
      <button
        onClick={() => onSave(value)}
        className="rounded-lg border border-neon-purple/40 bg-neon-purple/10 px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-neon-purple"
      >
        Save
      </button>
    </div>
  );
}

function PasswordEditor({ onSave }: { onSave: (value: string) => Promise<boolean> }) {
  const [value, setValue] = useState("");
  const [saving, setSaving] = useState(false);
  const save = async () => {
    if (saving) return;
    setSaving(true);
    const saved = await onSave(value);
    if (saved) setValue("");
    setSaving(false);
  };
  return (
    <div className="flex items-center gap-1.5">
      <KeyRound className="h-3 w-3 text-neon-green" />
      <input
        aria-label="New company admin password"
        type="password"
        value={value}
        onChange={(e) => setValue(e.target.value)}
        onKeyDown={(e) => { if (e.key === "Enter") void save(); }}
        placeholder="New password (6+ characters)"
        className="w-[170px] rounded-lg border border-border bg-background px-2 py-1 text-[11px] text-foreground outline-none focus:border-neon-green/50"
      />
      <button
        onClick={() => void save()}
        disabled={saving || value.trim().length < 6}
        className="rounded-lg border border-neon-green/40 bg-neon-green/10 px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-neon-green disabled:cursor-not-allowed disabled:opacity-50"
      >
        {saving ? "Saving…" : "Set / Reset"}
      </button>
    </div>
  );
}

function ActivityPanel({ data }: { data?: { documents: any[]; queries: any[] } }) {
  if (!data) return null;
  return (
    <div className="grid gap-3 md:grid-cols-2">
      <div className="rounded-lg border border-border/40 bg-background/40 p-2.5">
        <div className="mb-1.5 flex items-center gap-1.5 text-[10px] font-bold uppercase tracking-wider text-neon-pink">
          <FileText className="h-3 w-3" /> Uploads ({data.documents?.length || 0})
        </div>
        <ul className="max-h-48 space-y-1 overflow-y-auto">
          {(data.documents || []).map((d) => (
            <li key={d.id} className="flex flex-wrap items-center gap-2 text-[10px] text-muted-foreground">
              <span className="min-w-0 flex-1 truncate text-foreground">{d.name}</span>
              <span className="font-mono">{d.chunk_count} chunks</span>
              <span className="truncate font-mono text-neon-cyan">{d.email || "—"}</span>
              <span className="font-mono">{formatDate(d.created_at)}</span>
            </li>
          ))}
          {(data.documents || []).length === 0 && <li className="text-[10px] text-muted-foreground">No uploads yet.</li>}
        </ul>
      </div>
      <div className="rounded-lg border border-border/40 bg-background/40 p-2.5">
        <div className="mb-1.5 flex items-center gap-1.5 text-[10px] font-bold uppercase tracking-wider text-neon-cyan">
          <Search className="h-3 w-3" /> Questions ({data.queries?.length || 0})
        </div>
        <ul className="max-h-48 space-y-1 overflow-y-auto">
          {(data.queries || []).map((q) => (
            <li key={q.id} className="flex flex-wrap items-center gap-2 text-[10px] text-muted-foreground">
              <span className="min-w-0 flex-1 truncate text-foreground">{q.query}</span>
              <span className="truncate font-mono text-neon-cyan">{q.email || "—"}</span>
              <span className="font-mono">{q.latency_ms} ms</span>
              <span className="font-mono">{formatDate(q.created_at)}</span>
            </li>
          ))}
          {(data.queries || []).length === 0 && <li className="text-[10px] text-muted-foreground">No questions yet.</li>}
        </ul>
      </div>
    </div>
  );
}
