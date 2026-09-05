import { useCallback, useState } from "react";
import { Lock, ShieldCheck, LogOut, Building2 } from "lucide-react";
import { toast } from "sonner";
import { useNavigate } from "react-router-dom";
import { supabase } from "@/integrations/supabase/client";

const UNLOCK_KEY = "nexus_admin_unlocked";

interface Props {
  /** Email of the signed-in account (shown once unlocked). */
  accountEmail: string;
  /** Resolved from the authenticated user's database role, never from typed input. */
  elevatedAccess: boolean;
  /** Rendered once unlocked. `elevated` is true only for a verified top-level account. */
  children: (elevated: boolean) => React.ReactNode;
}

/**
 * Company admin gate. The company name (or access code) plus the company's own
 * admin password are verified in the backend — nothing is stored in the browser.
 */
export function AdminPasswordGate({ accountEmail, elevatedAccess, children }: Props) {
  const navigate = useNavigate();
  const [unlocked, setUnlocked] = useState(false);
  const [company, setCompany] = useState("");
  const [value, setValue] = useState("");
  const [busy, setBusy] = useState(false);

  const submit = useCallback(async () => {
    if (busy) return;
    if (!company.trim() || !value.trim()) {
      toast.error("Enter your company name and password");
      return;
    }
    setBusy(true);
    const { data, error } = await (supabase as any).rpc("verify_company_admin_password", {
      _company_name: company.trim(),
      _password: value.trim(),
    });
    setBusy(false);
    if (error) { toast.error(error.message); return; }
    if (data !== true) { toast.error("Company name or password is wrong"); return; }
    sessionStorage.setItem(UNLOCK_KEY, "1");
    setUnlocked(true);
    setValue("");
  }, [busy, company, value]);

  if (unlocked) {
    return (
      <div className="relative h-screen overflow-y-auto">
        <div className="mx-auto max-w-5xl px-4 pt-5 md:px-8">
          <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-neon-green/25 bg-card/50 p-3">
            <span className="flex items-center gap-2 text-[11px] font-bold uppercase tracking-wider text-neon-green">
              <ShieldCheck className="h-3.5 w-3.5" /> Admin access unlocked · {accountEmail}
            </span>
            <button
              onClick={() => {
                sessionStorage.removeItem(UNLOCK_KEY);
                setUnlocked(false);
                setValue("");
                setCompany("");
                toast.success("Admin logged out");
                navigate("/", { replace: true });
              }}
              className="flex items-center gap-1.5 rounded-lg border border-neon-red/40 px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-neon-red transition-all hover:bg-neon-red/10"
            >
              <LogOut className="h-3 w-3" /> Logout
            </button>
          </div>
        </div>
        {children(elevatedAccess)}
      </div>
    );
  }

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="w-full max-w-sm rounded-2xl border border-neon-pink/25 bg-card/60 p-6">
        <div className="mb-4 flex items-center gap-2 text-neon-pink">
          <Lock className="h-4 w-4" />
          <h1 className="text-sm font-bold uppercase tracking-wider">Admin panel locked</h1>
        </div>
        <p className="mb-4 text-[11px] text-muted-foreground">
          Enter your company name (or access code) and your company admin password.
        </p>
        <div className="relative mb-2">
          <Building2 className="pointer-events-none absolute left-3 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-neon-cyan/70" />
          <input
            autoFocus
            value={company}
            onChange={(e) => setCompany(e.target.value)}
            onKeyDown={(e) => { if (e.key === "Enter") submit(); }}
            placeholder="Company name or code"
            className="w-full rounded-lg border border-neon-cyan/30 bg-background px-3 py-2 pl-9 text-sm text-foreground outline-none focus:border-neon-cyan/60"
          />
        </div>
        <input
          type="password"
          autoComplete="current-password"
          value={value}
          onChange={(e) => setValue(e.target.value)}
          onKeyDown={(e) => { if (e.key === "Enter") submit(); }}
          placeholder="Company admin password"
          className="w-full rounded-lg border border-neon-pink/30 bg-background px-3 py-2 text-sm text-foreground outline-none focus:border-neon-pink/60"
        />
        <button
          onClick={submit}
          disabled={busy}
          className="mt-3 w-full rounded-lg border border-neon-pink/40 bg-neon-pink/10 px-4 py-2 text-xs font-bold uppercase tracking-wider text-neon-pink transition-all hover:bg-neon-pink/20 disabled:opacity-50"
        >
          {busy ? "Verifying…" : "Unlock"}
        </button>
      </div>
    </div>
  );
}
