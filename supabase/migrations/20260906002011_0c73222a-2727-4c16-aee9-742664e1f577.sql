CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS public.platform_settings (
  key text PRIMARY KEY,
  value text NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now()
);

GRANT ALL ON public.platform_settings TO service_role;

ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Super admin reads platform settings" ON public.platform_settings
  FOR SELECT TO authenticated USING (public.is_super_admin());

CREATE TRIGGER update_platform_settings_updated_at
  BEFORE UPDATE ON public.platform_settings
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

INSERT INTO public.platform_settings (key, value)
VALUES ('control_room_password_hash', crypt('kq641000', gen_salt('bf')))
ON CONFLICT (key) DO NOTHING;

-- Verify the control-room password and, on success, grant the caller top-level access.
CREATE OR REPLACE FUNCTION public.control_room_unlock(_password text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  _hash text;
  _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL OR _password IS NULL OR length(_password) = 0 THEN
    RETURN false;
  END IF;

  SELECT value INTO _hash FROM public.platform_settings WHERE key = 'control_room_password_hash';
  IF _hash IS NULL OR crypt(_password, _hash) <> _hash THEN
    RETURN false;
  END IF;

  INSERT INTO public.user_roles (user_id, role)
  VALUES (_uid, 'super_admin')
  ON CONFLICT (user_id, role) DO NOTHING;

  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.control_room_set_password(_password text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  IF _password IS NULL OR length(_password) < 6 THEN
    RAISE EXCEPTION 'password too short';
  END IF;
  INSERT INTO public.platform_settings (key, value)
  VALUES ('control_room_password_hash', crypt(_password, gen_salt('bf')))
  ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now();
END;
$$;

REVOKE ALL ON FUNCTION public.control_room_unlock(text) FROM anon;
REVOKE ALL ON FUNCTION public.control_room_set_password(text) FROM anon;
GRANT EXECUTE ON FUNCTION public.control_room_unlock(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.control_room_set_password(text) TO authenticated;