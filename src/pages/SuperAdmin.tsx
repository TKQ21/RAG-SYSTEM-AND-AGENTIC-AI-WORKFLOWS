import { Link, Navigate } from "react-router-dom";
import { ArrowLeft, ShieldAlert, Building2 } from "lucide-react";
import { useAuth } from "@/hooks/useAuth";
import { useRole } from "@/hooks/useRole";
import { CompanyManager } from "@/components/admin/CompanyManager";

/** Top-level control room, reachable from the login window. Role is verified in the backend. */
export default function SuperAdmin() {
  const { user, loading } = useAuth();
  const { isSuperAdmin, loading: roleLoading } = useRole(user?.id ?? null);

  if (loading || roleLoading) {
    return (
      <div className="flex h-screen items-center justify-center bg-background">
        <div className="h-8 w-8 animate-spin rounded-full border-2 border-neon-cyan border-t-transparent" />
      </div>
    );
  }
  if (!user) return <Navigate to="/auth" replace />;

  if (!isSuperAdmin) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background px-4">
        <div className="max-w-md rounded-2xl border border-neon-red/30 bg-card/60 p-6 text-center">
          <ShieldAlert className="mx-auto mb-3 h-8 w-8 text-neon-red" />
          <h1 className="mb-1 text-sm font-bold uppercase tracking-wider text-neon-red">Not available</h1>
          <p className="mb-4 text-[12px] text-muted-foreground">This area is restricted.</p>
          <Link to="/" className="inline-flex items-center gap-1.5 rounded-lg border border-neon-cyan/40 bg-neon-cyan/10 px-4 py-2 text-[11px] font-bold uppercase tracking-wider text-neon-cyan">
            <ArrowLeft className="h-3.5 w-3.5" /> Back to chat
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
        </div>
        <CompanyManager />
      </div>
    </div>
  );
}
