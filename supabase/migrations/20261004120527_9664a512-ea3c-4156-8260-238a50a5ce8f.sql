CREATE OR REPLACE FUNCTION public.verify_company_admin_password(_company_name text, _password text)
 RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public','extensions'
AS $function$
DECLARE _row public.companies; _mine uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Please sign in first'; END IF;
  SELECT * INTO _row FROM public.companies
   WHERE lower(company_name) = lower(trim(_company_name)) OR upper(company_code) = upper(trim(_company_name)) LIMIT 1;
  IF _row.id IS NULL THEN RAISE EXCEPTION 'Company not found'; END IF;
  IF _row.admin_password_hash IS NULL OR _row.admin_password_hash <> extensions.crypt(trim(_password), _row.admin_password_hash) THEN
    RAISE EXCEPTION 'Wrong company password';
  END IF;
  _mine := public.current_company_id();
  IF _mine IS DISTINCT FROM _row.id AND NOT public.has_role(auth.uid(), 'super_admin') THEN
    RAISE EXCEPTION 'This account is not part of company "%"', _row.company_name;
  END IF;
  RETURN true;
END; $function$;