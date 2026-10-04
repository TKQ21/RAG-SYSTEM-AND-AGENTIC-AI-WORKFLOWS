CREATE OR REPLACE FUNCTION public.control_room_check_service(_password text)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, extensions AS $$
DECLARE _hash text;
BEGIN
  SELECT value INTO _hash FROM public.platform_settings WHERE key = 'control_room_password_hash';
  IF _hash IS NULL OR _password IS NULL THEN RETURN false; END IF;
  RETURN extensions.crypt(_password, _hash) = _hash;
END $$;
REVOKE ALL ON FUNCTION public.control_room_check_service(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.control_room_check_service(text) TO service_role;