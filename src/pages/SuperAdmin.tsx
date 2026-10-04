import { useState } from "react";
import { Link, Navigate } from "react-router-dom";
import { ArrowLeft, Building2, KeyRound, Lock } from "lucide-react";
import { toast } from "sonner";
import { useAuth } from "@/hooks/useAuth";
import { useRole } from "@/hooks/useRole";
import { supabase } from "@/integrations/supabase/client";
import { CompanyManager } from "@/components/admin/CompanyManager";

/**
 * Hidden control room. Entry is a single password, verified in the backend.
 * A correct password grants the signed-in account top-level access.
 */
export default function SuperAdmin() {
  const { user, loading } = useAuth();
  const { isSuperAdmin, loading: roleLoading } = useRole(user?.id ?? null);
  const [unlocked, setUnlocked] = useState(false);
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [newPass, setNewPass] = useState("");

  const submit = async () => {
    if (busy) return;
    if (!password.trim()) { toast.error("Enter the control room password"); return; }
    setBusy(true);
    const { data, error } = await supabase.functions.invoke("control-room-login", { body: { password: password.trim() } });
    if (error || !data?.token_hash) {
      setBusy(false);
      let msg = "Wrong password";
      try { const b = await (error as any)?.context?.json?.(); if (b?.error) msg = b.error; } catch { /* ignore */ }
      toast.error(msg);
      return;
    }
    const { error: vErr } = await supabase.auth.verifyOtp({ token_hash: data.token_hash, type: "magiclink" });
    setBusy(false);
    if (vErr) { toast.error(vErr.message); return; }
    setPassword("");
    setUnlocked(true);
    toast.success("Control room unlocked");
  };

  const changePassword = async () => {
    if (newPass.trim().length < 6) { toast.error("Use at least 6 characters"); return; }
    const { error } = await (supabase as any).rpc("control_room_set_password", { _password: newPass.trim() });
    if (error) { toast.error(error.message); return; }
    setNewPass("");
    toast.success("Control room password updated");
  };

  if (loading || (user && roleLoading)) {
    return (
      <div className="flex h-screen items-center justify-center bg-background">
        <div className="h-8 w-8 animate-spin rounded-full border-2 border-neon-cyan border-t-transparent" />
      </div>
    );
  }

  if (!(unlocked && user) && !isSuperAdmin) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background px-4">
        <div className="w-full max-w-sm rounded-2xl border border-neon-cyan/25 bg-card/60 p-6">
          <div className="mb-4 flex items-center gap-2 text-neon-cyan">
            <Lock className="h-4 w-4" />
            <h1 className="text-sm font-bold uppercase tracking-wider">Control room</h1>
          </div>
          <p className="mb-4 text-[11px] text-muted-foreground">Enter the control room password.</p>
          <input
            autoFocus
            type="password"
            autoComplete="current-password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            onKeyDown={(e) => { if (e.key === "Enter") submit(); }}
            placeholder="Password"
            className="w-full rounded-lg border border-neon-cyan/30 bg-background px-3 py-2 text-sm text-foreground outline-none focus:border-neon-cyan/60"
          />
          <button
            onClick={submit}
            disabled={busy}
            className="mt-3 w-full rounded-lg border border-neon-cyan/40 bg-neon-cyan/10 px-4 py-2 text-xs font-bold uppercase tracking-wider text-neon-cyan transition-all hover:bg-neon-cyan/20 disabled:opacity-50"
          >
            {busy ? "Verifying…" : "Unlock"}
          </button>
          <Link to="/auth" className="mt-4 flex items-center justify-center gap-1.5 text-[10px] font-bold uppercase tracking-wider text-muted-foreground hover:text-neon-cyan">
            <ArrowLeft className="h-3 w-3" /> Back
          </Link>
        </div>
      </div>
    );
  }

  return (
    <div className="h-screen overflow-y-auto bg-background px-4 py-6 md:px-8">
      <div className="mx-auto max-w-6xl space-y-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-3">
            <Link
              to="/"
              className="flex items-center gap-1.5 rounded-lg border border-neon-cyan/30 bg-card/70 px-3 py-1.5 text-[11px] font-bold uppercase tracking-wider text-neon-cyan transition-all hover:bg-neon-cyan/10"
            >
              <ArrowLeft className="h-3.5 w-3.5" /> Back
            </Link>
            <div>
              <h1 className="flex items-center gap-2 text-lg font-bold text-neon-cyan" style={{ textShadow: "0 0 14px hsl(180 100% 60% / 0.45)" }}>
                <Building2 className="h-4 w-4" /> Control Room
              </h1>
              <p className="text-[11px] text-muted-foreground">All companies · users · uploads · questions</p>
            </div>
          </div>
          <div className="flex items-center gap-2 rounded-xl border border-neon-purple/25 bg-card/50 p-2">
            <KeyRound className="h-3.5 w-3.5 text-neon-purple" />
            <input
              type="password"
              value={newPass}
              onChange={(e) => setNewPass(e.target.value)}
              onKeyDown={(e) => { if (e.key === "Enter") changePassword(); }}
              placeholder="New control room password"
              className="w-44 rounded-lg border border-neon-purple/30 bg-background px-2.5 py-1.5 text-[12px] text-foreground outline-none focus:border-neon-purple/60"
            />
            <button
              onClick={changePassword}
              className="rounded-lg border border-neon-purple/40 bg-neon-purple/10 px-2.5 py-1.5 text-[10px] font-bold uppercase tracking-wider text-neon-purple transition-all hover:bg-neon-purple/20"
            >
              Change
            </button>
          </div>
        </div>
        <CompanyManager />
      </div>
    </div>
  );
}
