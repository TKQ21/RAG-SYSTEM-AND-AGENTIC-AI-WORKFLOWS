CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS admin_password_hash text;

-- Set a company's admin password (top-level accounts only)
CREATE OR REPLACE FUNCTION public.super_admin_set_company_password(_company_id uuid, _password text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  IF _password IS NULL OR length(trim(_password)) < 6 THEN
    RAISE EXCEPTION 'password must be at least 6 characters';
  END IF;
  UPDATE public.companies
     SET admin_password_hash = extensions.crypt(trim(_password), extensions.gen_salt('bf')),
         updated_at = now()
   WHERE id = _company_id;
END;
$$;

-- Create a company together with its admin password
CREATE OR REPLACE FUNCTION public.super_admin_create_company_full(_name text, _code text, _domain text, _password text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE _id uuid;
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  _id := public.super_admin_create_company(_name, _code, _domain);
  IF _password IS NOT NULL AND length(trim(_password)) >= 6 THEN
    UPDATE public.companies
       SET admin_password_hash = extensions.crypt(trim(_password), extensions.gen_salt('bf'))
     WHERE id = _id;
  END IF;
  RETURN _id;
END;
$$;

-- Verify company name + password for the signed-in user's own company
CREATE OR REPLACE FUNCTION public.verify_company_admin_password(_company_name text, _password text)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE _row public.companies;
BEGIN
  IF auth.uid() IS NULL THEN RETURN false; END IF;
  SELECT * INTO _row FROM public.companies WHERE id = public.current_company_id();
  IF _row.id IS NULL THEN RETURN false; END IF;
  IF lower(trim(_company_name)) <> lower(_row.company_name)
     AND upper(trim(_company_name)) <> upper(_row.company_code) THEN
    RETURN false;
  END IF;
  IF _row.admin_password_hash IS NULL THEN RETURN false; END IF;
  RETURN _row.admin_password_hash = extensions.crypt(trim(_password), _row.admin_password_hash);
END;
$$;

-- Does the signed-in user's company have an admin password configured?
CREATE OR REPLACE FUNCTION public.my_company_has_admin_password()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT coalesce((SELECT admin_password_hash IS NOT NULL FROM public.companies WHERE id = public.current_company_id()), false);
$$;

-- Cross-company activity for top-level accounts
CREATE OR REPLACE FUNCTION public.super_admin_company_activity(_company_id uuid, _limit integer DEFAULT 50)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE _docs jsonb; _queries jsonb;
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  SELECT coalesce(jsonb_agg(x), '[]'::jsonb) INTO _docs FROM (
    SELECT d.id, d.name, d.status, d.chunk_count, d.size, d.created_at, p.email
      FROM public.documents d
      LEFT JOIN public.profiles p ON p.id = d.user_id
     WHERE d.company_id = _company_id
     ORDER BY d.created_at DESC LIMIT _limit
  ) x;
  SELECT coalesce(jsonb_agg(y), '[]'::jsonb) INTO _queries FROM (
    SELECT s.id, s.query, s.mode, s.results_count, s.latency_ms, s.success, s.created_at, p.email
      FROM public.search_logs s
      LEFT JOIN public.profiles p ON p.id = s.user_id
     WHERE s.company_id = _company_id
     ORDER BY s.created_at DESC LIMIT _limit
  ) y;
  RETURN jsonb_build_object('documents', _docs, 'queries', _queries);
END;
$$;

REVOKE ALL ON FUNCTION public.super_admin_set_company_password(uuid, text) FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_create_company_full(text, text, text, text) FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_company_activity(uuid, integer) FROM anon;
REVOKE ALL ON FUNCTION public.verify_company_admin_password(text, text) FROM anon;
GRANT EXECUTE ON FUNCTION public.super_admin_set_company_password(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.super_admin_create_company_full(text, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.super_admin_company_activity(uuid, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.verify_company_admin_password(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.my_company_has_admin_password() TO authenticated;