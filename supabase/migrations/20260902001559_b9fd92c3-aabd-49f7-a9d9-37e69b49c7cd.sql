REVOKE ALL ON FUNCTION public.provision_my_profile() FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_all_users() FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_create_company(text, text, text) FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_set_company_domain(uuid, text) FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_set_role(uuid, text, boolean) FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_set_user_company(uuid, uuid) FROM anon;