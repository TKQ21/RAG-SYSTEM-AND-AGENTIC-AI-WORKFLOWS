-- ============ 1. COMPANIES ============
CREATE TABLE public.companies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  company_name text NOT NULL,
  company_code text NOT NULL,
  status text NOT NULL DEFAULT 'active',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX companies_code_key ON public.companies (upper(btrim(company_code)));
GRANT SELECT ON public.companies TO authenticated;
GRANT ALL ON public.companies TO service_role;
ALTER TABLE public.companies ENABLE ROW LEVEL SECURITY;
CREATE TRIGGER update_companies_updated_at BEFORE UPDATE ON public.companies
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============ 2. PROFILES ============
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id) ON DELETE RESTRICT,
  email text,
  name text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX profiles_company_idx ON public.profiles (company_id);
GRANT SELECT, UPDATE ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ============ 3. company_id COLUMNS ============
ALTER TABLE public.documents        ADD COLUMN company_id uuid REFERENCES public.companies(id) ON DELETE CASCADE;
ALTER TABLE public.document_chunks  ADD COLUMN company_id uuid REFERENCES public.companies(id) ON DELETE CASCADE;
ALTER TABLE public.knowledge_spaces ADD COLUMN company_id uuid REFERENCES public.companies(id) ON DELETE CASCADE;
ALTER TABLE public.space_members    ADD COLUMN company_id uuid REFERENCES public.companies(id) ON DELETE CASCADE;
ALTER TABLE public.chat_sessions    ADD COLUMN company_id uuid REFERENCES public.companies(id) ON DELETE CASCADE;
ALTER TABLE public.chat_history     ADD COLUMN company_id uuid REFERENCES public.companies(id) ON DELETE CASCADE;
ALTER TABLE public.search_logs      ADD COLUMN company_id uuid REFERENCES public.companies(id) ON DELETE CASCADE;

-- ============ 4. MIGRATE EXISTING DATA ============
DO $mig$
DECLARE _cid uuid;
BEGIN
  INSERT INTO public.companies (company_name, company_code, status)
  VALUES ('NEXUS RAG', 'NEXUS', 'active')
  RETURNING id INTO _cid;

  INSERT INTO public.profiles (id, company_id, email, name)
  SELECT u.id, _cid, u.email::text,
         COALESCE(u.raw_user_meta_data->>'name', u.raw_user_meta_data->>'full_name', split_part(u.email::text, '@', 1))
  FROM auth.users u
  ON CONFLICT (id) DO NOTHING;

  UPDATE public.documents        SET company_id = _cid WHERE company_id IS NULL;
  UPDATE public.document_chunks  SET company_id = _cid WHERE company_id IS NULL;
  UPDATE public.knowledge_spaces SET company_id = _cid WHERE company_id IS NULL;
  UPDATE public.space_members    SET company_id = _cid WHERE company_id IS NULL;
  UPDATE public.chat_sessions    SET company_id = _cid WHERE company_id IS NULL;
  UPDATE public.chat_history     SET company_id = _cid WHERE company_id IS NULL;
  UPDATE public.search_logs      SET company_id = _cid WHERE company_id IS NULL;

  -- existing admins become company admins
  INSERT INTO public.user_roles (user_id, role)
  SELECT r.user_id, 'company_admin'::app_role FROM public.user_roles r WHERE r.role = 'admin'::app_role
  ON CONFLICT (user_id, role) DO NOTHING;

  -- everyone else becomes a company user
  INSERT INTO public.user_roles (user_id, role)
  SELECT u.id, 'company_user'::app_role FROM auth.users u
  ON CONFLICT (user_id, role) DO NOTHING;

  -- earliest admin also becomes super admin
  INSERT INTO public.user_roles (user_id, role)
  SELECT u.id, 'super_admin'::app_role
  FROM auth.users u
  JOIN public.user_roles r ON r.user_id = u.id AND r.role = 'admin'::app_role
  ORDER BY u.created_at ASC LIMIT 1
  ON CONFLICT (user_id, role) DO NOTHING;
END $mig$;

ALTER TABLE public.documents        ALTER COLUMN company_id SET NOT NULL;
ALTER TABLE public.document_chunks  ALTER COLUMN company_id SET NOT NULL;
ALTER TABLE public.knowledge_spaces ALTER COLUMN company_id SET NOT NULL;
ALTER TABLE public.space_members    ALTER COLUMN company_id SET NOT NULL;
ALTER TABLE public.chat_sessions    ALTER COLUMN company_id SET NOT NULL;
ALTER TABLE public.search_logs      ALTER COLUMN company_id SET NOT NULL;

CREATE INDEX documents_company_idx        ON public.documents (company_id);
CREATE INDEX document_chunks_company_idx  ON public.document_chunks (company_id);
CREATE INDEX knowledge_spaces_company_idx ON public.knowledge_spaces (company_id);
CREATE INDEX chat_sessions_company_idx    ON public.chat_sessions (company_id);
CREATE INDEX chat_history_company_idx     ON public.chat_history (company_id);
CREATE INDEX search_logs_company_idx      ON public.search_logs (company_id);

-- ============ 5. FOREIGN KEY FIXES (document delete) ============
ALTER TABLE public.chat_history DROP CONSTRAINT IF EXISTS chat_history_document_id_fkey;
ALTER TABLE public.chat_history
  ADD CONSTRAINT chat_history_document_id_fkey
  FOREIGN KEY (document_id) REFERENCES public.documents(id) ON DELETE SET NULL;

ALTER TABLE public.document_chunks DROP CONSTRAINT IF EXISTS document_chunks_document_id_fkey;
ALTER TABLE public.document_chunks
  ADD CONSTRAINT document_chunks_document_id_fkey
  FOREIGN KEY (document_id) REFERENCES public.documents(id) ON DELETE CASCADE;

-- ============ 6. TENANT HELPERS ============
CREATE OR REPLACE FUNCTION public.current_company_id()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT p.company_id FROM public.profiles p WHERE p.id = auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT public.has_role(auth.uid(), 'super_admin'::app_role);
$$;

CREATE OR REPLACE FUNCTION public.is_company_admin()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT public.has_role(auth.uid(), 'company_admin'::app_role)
      OR public.has_role(auth.uid(), 'admin'::app_role)
      OR public.has_role(auth.uid(), 'super_admin'::app_role);
$$;

CREATE OR REPLACE FUNCTION public.same_company(_user_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = _user_id AND p.company_id = public.current_company_id()
  );
$$;

-- ============ 7. company_id ENFORCEMENT TRIGGER ============
CREATE OR REPLACE FUNCTION public.enforce_company_id()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _cid uuid; _rec jsonb; _owner uuid;
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW.company_id IS DISTINCT FROM OLD.company_id AND NOT public.is_super_admin() THEN
      NEW.company_id := OLD.company_id;
    END IF;
    RETURN NEW;
  END IF;

  IF public.is_super_admin() AND NEW.company_id IS NOT NULL THEN
    RETURN NEW;
  END IF;

  _rec := to_jsonb(NEW);
  _cid := public.current_company_id();

  IF _cid IS NULL THEN
    _owner := COALESCE(NULLIF(_rec->>'user_id','')::uuid, NULLIF(_rec->>'owner_id','')::uuid);
    IF _owner IS NOT NULL THEN
      SELECT p.company_id INTO _cid FROM public.profiles p WHERE p.id = _owner;
    END IF;
  END IF;

  IF _cid IS NULL AND NULLIF(_rec->>'document_id','') IS NOT NULL THEN
    SELECT d.company_id INTO _cid FROM public.documents d WHERE d.id = (_rec->>'document_id')::uuid;
  END IF;

  IF _cid IS NULL AND NULLIF(_rec->>'space_id','') IS NOT NULL THEN
    SELECT s.company_id INTO _cid FROM public.knowledge_spaces s WHERE s.id = (_rec->>'space_id')::uuid;
  END IF;

  NEW.company_id := COALESCE(_cid, NEW.company_id);
  IF NEW.company_id IS NULL THEN
    RAISE EXCEPTION 'No company context for this record';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER enforce_company_documents        BEFORE INSERT OR UPDATE ON public.documents        FOR EACH ROW EXECUTE FUNCTION public.enforce_company_id();
CREATE TRIGGER enforce_company_chunks           BEFORE INSERT OR UPDATE ON public.document_chunks  FOR EACH ROW EXECUTE FUNCTION public.enforce_company_id();
CREATE TRIGGER enforce_company_spaces           BEFORE INSERT OR UPDATE ON public.knowledge_spaces FOR EACH ROW EXECUTE FUNCTION public.enforce_company_id();
CREATE TRIGGER enforce_company_space_members    BEFORE INSERT OR UPDATE ON public.space_members    FOR EACH ROW EXECUTE FUNCTION public.enforce_company_id();
CREATE TRIGGER enforce_company_chat_sessions    BEFORE INSERT OR UPDATE ON public.chat_sessions    FOR EACH ROW EXECUTE FUNCTION public.enforce_company_id();
CREATE TRIGGER enforce_company_chat_history     BEFORE INSERT OR UPDATE ON public.chat_history     FOR EACH ROW EXECUTE FUNCTION public.enforce_company_id();
CREATE TRIGGER enforce_company_search_logs      BEFORE INSERT OR UPDATE ON public.search_logs      FOR EACH ROW EXECUTE FUNCTION public.enforce_company_id();

-- profiles: nobody but super admin may move a user to another company
CREATE OR REPLACE FUNCTION public.guard_profile_company()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.company_id IS DISTINCT FROM OLD.company_id AND NOT public.is_super_admin() THEN
    NEW.company_id := OLD.company_id;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER guard_profiles_company BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.guard_profile_company();

-- ============ 8. RLS POLICIES ============
CREATE POLICY "Read own company" ON public.companies FOR SELECT TO authenticated
  USING (id = public.current_company_id() OR public.is_super_admin());
CREATE POLICY "Super admin creates companies" ON public.companies FOR INSERT TO authenticated
  WITH CHECK (public.is_super_admin());
CREATE POLICY "Super admin updates companies" ON public.companies FOR UPDATE TO authenticated
  USING (public.is_super_admin()) WITH CHECK (public.is_super_admin());
CREATE POLICY "Super admin deletes companies" ON public.companies FOR DELETE TO authenticated
  USING (public.is_super_admin());

CREATE POLICY "Read profiles in company" ON public.profiles FOR SELECT TO authenticated
  USING (id = auth.uid()
         OR (company_id = public.current_company_id() AND public.is_company_admin())
         OR public.is_super_admin());
CREATE POLICY "Update own profile" ON public.profiles FOR UPDATE TO authenticated
  USING (id = auth.uid() OR (company_id = public.current_company_id() AND public.is_company_admin()) OR public.is_super_admin())
  WITH CHECK (id = auth.uid() OR (company_id = public.current_company_id() AND public.is_company_admin()) OR public.is_super_admin());
CREATE POLICY "Super admin inserts profiles" ON public.profiles FOR INSERT TO authenticated
  WITH CHECK (public.is_super_admin());
CREATE POLICY "Super admin deletes profiles" ON public.profiles FOR DELETE TO authenticated
  USING (public.is_super_admin());

-- user_roles
DROP POLICY IF EXISTS "Users read own roles" ON public.user_roles;
CREATE POLICY "Read roles in company" ON public.user_roles FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR (public.is_company_admin() AND public.same_company(user_id)) OR public.is_super_admin());
CREATE POLICY "Admins grant roles in company" ON public.user_roles FOR INSERT TO authenticated
  WITH CHECK (public.is_super_admin()
    OR (public.is_company_admin() AND public.same_company(user_id) AND role IN ('company_user'::app_role,'company_admin'::app_role)));
CREATE POLICY "Admins revoke roles in company" ON public.user_roles FOR DELETE TO authenticated
  USING (public.is_super_admin()
    OR (public.is_company_admin() AND public.same_company(user_id) AND role IN ('company_user'::app_role,'company_admin'::app_role)));

-- documents
DROP POLICY IF EXISTS "Users select own or space documents" ON public.documents;
DROP POLICY IF EXISTS "Users insert own documents" ON public.documents;
DROP POLICY IF EXISTS "Users update own documents" ON public.documents;
DROP POLICY IF EXISTS "Users delete own documents" ON public.documents;
CREATE POLICY "Company reads documents" ON public.documents FOR SELECT TO authenticated
  USING (company_id = public.current_company_id() OR public.is_super_admin());
CREATE POLICY "Company admins insert documents" ON public.documents FOR INSERT TO authenticated
  WITH CHECK (company_id = public.current_company_id() AND public.is_company_admin());
CREATE POLICY "Company admins update documents" ON public.documents FOR UPDATE TO authenticated
  USING ((company_id = public.current_company_id() AND (public.is_company_admin() OR user_id = auth.uid())) OR public.is_super_admin())
  WITH CHECK ((company_id = public.current_company_id() AND (public.is_company_admin() OR user_id = auth.uid())) OR public.is_super_admin());
CREATE POLICY "Company admins delete documents" ON public.documents FOR DELETE TO authenticated
  USING ((company_id = public.current_company_id() AND (public.is_company_admin() OR user_id = auth.uid())) OR public.is_super_admin());

-- document_chunks
DROP POLICY IF EXISTS "Users select own or space chunks" ON public.document_chunks;
DROP POLICY IF EXISTS "Users insert own chunks" ON public.document_chunks;
DROP POLICY IF EXISTS "Users delete own chunks" ON public.document_chunks;
CREATE POLICY "Company reads chunks" ON public.document_chunks FOR SELECT TO authenticated
  USING (company_id = public.current_company_id() OR public.is_super_admin());
CREATE POLICY "Company admins insert chunks" ON public.document_chunks FOR INSERT TO authenticated
  WITH CHECK (company_id = public.current_company_id() AND public.is_company_admin());
CREATE POLICY "Company admins delete chunks" ON public.document_chunks FOR DELETE TO authenticated
  USING ((company_id = public.current_company_id() AND (public.is_company_admin() OR user_id = auth.uid())) OR public.is_super_admin());

-- knowledge_spaces
DROP POLICY IF EXISTS "Read accessible spaces" ON public.knowledge_spaces;
DROP POLICY IF EXISTS "Create own spaces" ON public.knowledge_spaces;
DROP POLICY IF EXISTS "Owner updates space" ON public.knowledge_spaces;
DROP POLICY IF EXISTS "Owner deletes space" ON public.knowledge_spaces;
CREATE POLICY "Company reads spaces" ON public.knowledge_spaces FOR SELECT TO authenticated
  USING (company_id = public.current_company_id() OR public.is_super_admin());
CREATE POLICY "Company admins create spaces" ON public.knowledge_spaces FOR INSERT TO authenticated
  WITH CHECK (company_id = public.current_company_id() AND public.is_company_admin() AND owner_id = auth.uid());
CREATE POLICY "Company admins update spaces" ON public.knowledge_spaces FOR UPDATE TO authenticated
  USING ((company_id = public.current_company_id() AND public.is_company_admin()) OR public.is_super_admin())
  WITH CHECK ((company_id = public.current_company_id() AND public.is_company_admin()) OR public.is_super_admin());
CREATE POLICY "Company admins delete spaces" ON public.knowledge_spaces FOR DELETE TO authenticated
  USING ((company_id = public.current_company_id() AND public.is_company_admin()) OR public.is_super_admin());

-- space_members
DROP POLICY IF EXISTS "Read space members" ON public.space_members;
DROP POLICY IF EXISTS "Owner adds members" ON public.space_members;
DROP POLICY IF EXISTS "Owner updates members" ON public.space_members;
DROP POLICY IF EXISTS "Owner or self removes member" ON public.space_members;
CREATE POLICY "Company reads space members" ON public.space_members FOR SELECT TO authenticated
  USING ((company_id = public.current_company_id() AND (user_id = auth.uid() OR public.is_company_admin())) OR public.is_super_admin());
CREATE POLICY "Company admins add members" ON public.space_members FOR INSERT TO authenticated
  WITH CHECK (company_id = public.current_company_id() AND public.is_company_admin() AND public.same_company(user_id));
CREATE POLICY "Company admins update members" ON public.space_members FOR UPDATE TO authenticated
  USING ((company_id = public.current_company_id() AND public.is_company_admin()) OR public.is_super_admin())
  WITH CHECK ((company_id = public.current_company_id() AND public.is_company_admin()) OR public.is_super_admin());
CREATE POLICY "Company admins remove members" ON public.space_members FOR DELETE TO authenticated
  USING ((company_id = public.current_company_id() AND (public.is_company_admin() OR user_id = auth.uid())) OR public.is_super_admin());

-- chat_sessions
DROP POLICY IF EXISTS "Users select own chat sessions" ON public.chat_sessions;
DROP POLICY IF EXISTS "Users insert own chat sessions" ON public.chat_sessions;
DROP POLICY IF EXISTS "Users update own chat sessions" ON public.chat_sessions;
DROP POLICY IF EXISTS "Users delete own chat sessions" ON public.chat_sessions;
CREATE POLICY "Read chat sessions in company" ON public.chat_sessions FOR SELECT TO authenticated
  USING ((company_id = public.current_company_id() AND (user_id = auth.uid() OR public.is_company_admin())) OR public.is_super_admin());
CREATE POLICY "Insert own chat sessions" ON public.chat_sessions FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid() AND company_id = public.current_company_id());
CREATE POLICY "Update own chat sessions" ON public.chat_sessions FOR UPDATE TO authenticated
  USING (user_id = auth.uid() AND company_id = public.current_company_id())
  WITH CHECK (user_id = auth.uid() AND company_id = public.current_company_id());
CREATE POLICY "Delete own chat sessions" ON public.chat_sessions FOR DELETE TO authenticated
  USING ((user_id = auth.uid() AND company_id = public.current_company_id()) OR public.is_super_admin());

-- chat_history
DROP POLICY IF EXISTS "Users select own chat" ON public.chat_history;
DROP POLICY IF EXISTS "Users insert own chat" ON public.chat_history;
DROP POLICY IF EXISTS "Users delete own chat" ON public.chat_history;
CREATE POLICY "Read chat in company" ON public.chat_history FOR SELECT TO authenticated
  USING ((company_id = public.current_company_id() AND (user_id = auth.uid() OR public.is_company_admin())) OR public.is_super_admin());
CREATE POLICY "Insert own chat" ON public.chat_history FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid() AND company_id = public.current_company_id());
CREATE POLICY "Delete own chat" ON public.chat_history FOR DELETE TO authenticated
  USING ((user_id = auth.uid() AND company_id = public.current_company_id()) OR public.is_super_admin());

-- search_logs
DROP POLICY IF EXISTS "Users read own search logs" ON public.search_logs;
DROP POLICY IF EXISTS "Users insert own search logs" ON public.search_logs;
DROP POLICY IF EXISTS "Users delete own search logs" ON public.search_logs;
CREATE POLICY "Read search logs in company" ON public.search_logs FOR SELECT TO authenticated
  USING ((company_id = public.current_company_id() AND (user_id = auth.uid() OR public.is_company_admin())) OR public.is_super_admin());
CREATE POLICY "Insert own search logs" ON public.search_logs FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid() AND company_id = public.current_company_id());
CREATE POLICY "Delete search logs in company" ON public.search_logs FOR DELETE TO authenticated
  USING ((company_id = public.current_company_id() AND (user_id = auth.uid() OR public.is_company_admin())) OR public.is_super_admin());