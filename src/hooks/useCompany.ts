import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";

export interface Company {
  id: string;
  company_name: string;
  company_code: string;
  status: string;
}

/**
 * Tenant context for the signed-in user. The company is always resolved
 * server-side from the user's profile row — never from the URL, a query
 * parameter or localStorage.
 */
export function useCompany(userId: string | null) {
  const [company, setCompany] = useState<Company | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let cancelled = false;
    if (!userId) {
      setCompany(null);
      setLoading(false);
      return;
    }
    setLoading(true);
    (async () => {
      // Ensure a tenant profile exists (resolved server-side from the verified email).
      await (supabase as any).rpc("provision_my_profile");
      const { data } = await (supabase as any).rpc("my_company");
      if (cancelled) return;
      setCompany((data as Company) || null);
      setLoading(false);
    })();

    return () => { cancelled = true; };
  }, [userId]);

  return { company, loading };
}
