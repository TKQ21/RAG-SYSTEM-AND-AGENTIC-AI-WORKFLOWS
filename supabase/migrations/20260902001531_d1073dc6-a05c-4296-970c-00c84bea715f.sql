ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS email_domain text;
CREATE UNIQUE INDEX IF NOT EXISTS companies_email_domain_key ON public.companies (lower(btrim(email_domain))) WHERE email_domain IS NOT NULL;

CREATE OR REPLACE FUNCTION public.provision_my_profile()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE _uid uuid := auth.uid(); _email text; _confirmed timestamptz; _cid uuid; _existing uuid; _domain text;
BEGIN
  IF _uid IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'not signed in'); END IF;

  SELECT p.company_id INTO _existing FROM public.profiles p WHERE p.id = _uid;
  IF _existing IS NOT NULL THEN
    RETURN jsonb_build_object('ok', true, 'company_id', _existing);
  END IF;

  SELECT lower(u.email), u.email_confirmed_at INTO _email, _confirmed FROM auth.users u WHERE u.id = _uid;
  IF _email IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'no email'); END IF;

  _domain := split_part(_email, '@', 2);
  SELECT c.id INTO _cid FROM public.companies c
  WHERE c.status = 'active' AND c.email_domain IS NOT NULL
    AND lower(btrim(c.email_domain)) = _domain
  LIMIT 1;

  IF _cid IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'no_company_for_domain', 'domain', _domain);
  END IF;

  INSERT INTO public.profiles (id, company_id, email, name)
  VALUES (_uid, _cid, _email, split_part(_email, '@', 1))
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.user_roles (user_id, role) VALUES (_uid, 'company_user'::app_role)
  ON CONFLICT (user_id, role) DO NOTHING;

  RETURN jsonb_build_object('ok', true, 'company_id', _cid);
END $$;

REVOKE ALL ON FUNCTION public.provision_my_profile() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.provision_my_profile() TO authenticated, service_role;

DROP FUNCTION IF EXISTS public.super_admin_create_company(text, text);
CREATE OR REPLACE FUNCTION public.super_admin_create_company(_name text, _code text, _domain text DEFAULT NULL)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE _id uuid;
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  IF btrim(COALESCE(_name,'')) = '' OR btrim(COALESCE(_code,'')) = '' THEN
    RAISE EXCEPTION 'Company name and code are required';
  END IF;
  INSERT INTO public.companies (company_name, company_code, email_domain)
  VALUES (btrim(_name), upper(btrim(_code)), NULLIF(lower(btrim(COALESCE(_domain,''))), ''))
  RETURNING id INTO _id;
  RETURN _id;
END $$;

REVOKE ALL ON FUNCTION public.super_admin_create_company(text, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.super_admin_create_company(text, text, text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.super_admin_set_company_domain(_company_id uuid, _domain text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  UPDATE public.companies
  SET email_domain = NULLIF(lower(btrim(COALESCE(_domain,''))), '')
  WHERE id = _company_id;
END $$;

REVOKE ALL ON FUNCTION public.super_admin_set_company_domain(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.super_admin_set_company_domain(uuid, text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.super_admin_set_user_company(_user_id uuid, _company_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE _email text;
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.companies c WHERE c.id = _company_id) THEN
    RAISE EXCEPTION 'unknown company';
  END IF;
  SELECT lower(u.email) INTO _email FROM auth.users u WHERE u.id = _user_id;
  IF _email IS NULL THEN RAISE EXCEPTION 'unknown user'; END IF;

  INSERT INTO public.profiles (id, company_id, email, name)
  VALUES (_user_id, _company_id, _email, split_part(_email, '@', 1))
  ON CONFLICT (id) DO UPDATE SET company_id = EXCLUDED.company_id;

  INSERT INTO public.user_roles (user_id, role) VALUES (_user_id, 'company_user'::app_role)
  ON CONFLICT (user_id, role) DO NOTHING;
END $$;

REVOKE ALL ON FUNCTION public.super_admin_set_user_company(uuid, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.super_admin_set_user_company(uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.super_admin_all_users()
RETURNS TABLE(user_id uuid, email text, company_id uuid, company_name text, roles text[], created_at timestamp with time zone)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  RETURN QUERY
  SELECT u.id, lower(u.email), p.company_id, c.company_name,
         COALESCE(ARRAY(SELECT r.role::text FROM public.user_roles r WHERE r.user_id = u.id), '{}'::text[]),
         u.created_at
  FROM auth.users u
  LEFT JOIN public.profiles p ON p.id = u.id
  LEFT JOIN public.companies c ON c.id = p.company_id
  ORDER BY u.created_at ASC;
END $$;

REVOKE ALL ON FUNCTION public.super_admin_all_users() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.super_admin_all_users() TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.super_admin_set_role(_user_id uuid, _role text, _enabled boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  IF _role NOT IN ('company_admin','company_user') THEN RAISE EXCEPTION 'invalid role'; END IF;
  IF _enabled THEN
    INSERT INTO public.user_roles (user_id, role) VALUES (_user_id, _role::app_role)
    ON CONFLICT (user_id, role) DO NOTHING;
  ELSE
    DELETE FROM public.user_roles WHERE user_id = _user_id AND role = _role::app_role;
  END IF;
END $$;

REVOKE ALL ON FUNCTION public.super_admin_set_role(uuid, text, boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.super_admin_set_role(uuid, text, boolean) TO authenticated, service_role;