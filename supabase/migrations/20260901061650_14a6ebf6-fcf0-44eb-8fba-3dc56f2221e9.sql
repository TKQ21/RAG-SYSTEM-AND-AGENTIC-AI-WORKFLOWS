-- ============ TENANT-SCOPED VECTOR SEARCH ============
DROP FUNCTION IF EXISTS public.match_document_chunks(extensions.vector, uuid, double precision, integer);
DROP FUNCTION IF EXISTS public.match_document_chunks(extensions.vector, uuid, double precision, integer, uuid);

CREATE OR REPLACE FUNCTION public.match_document_chunks(
  query_embedding extensions.vector,
  filter_user_id uuid,
  match_threshold double precision DEFAULT 0.0,
  match_count integer DEFAULT 30,
  filter_space_id uuid DEFAULT NULL,
  filter_company_id uuid DEFAULT NULL
)
RETURNS TABLE(id uuid, document_id uuid, document_name text, content text, chunk_index integer,
              page_num integer, start_char integer, end_char integer, similarity double precision)
LANGUAGE plpgsql STABLE SET search_path = public, extensions AS $$
DECLARE _cid uuid;
BEGIN
  -- signed-in callers ALWAYS get their own company; the argument is only honoured
  -- for trusted server-side (service role) calls that have no profile context.
  _cid := COALESCE(public.current_company_id(), filter_company_id);
  IF _cid IS NULL THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT dc.id, dc.document_id, dc.document_name, dc.content,
         dc.chunk_index, dc.page_num, dc.start_char, dc.end_char,
         1 - (dc.embedding <=> query_embedding) AS similarity
  FROM public.document_chunks dc
  WHERE dc.company_id = _cid
    AND dc.embedding IS NOT NULL
    AND (filter_space_id IS NULL OR dc.space_id = filter_space_id)
    AND 1 - (dc.embedding <=> query_embedding) > match_threshold
  ORDER BY dc.embedding <=> query_embedding
  LIMIT match_count;
END $$;

-- ============ COMPANY JOIN / CODE VERIFICATION ============
CREATE OR REPLACE FUNCTION public.verify_company_code(_code text)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _cid uuid;
BEGIN
  SELECT p.company_id INTO _cid FROM public.profiles p WHERE p.id = auth.uid();
  IF _cid IS NULL THEN RETURN false; END IF;
  RETURN EXISTS (
    SELECT 1 FROM public.companies c
    WHERE c.id = _cid AND c.status = 'active'
      AND upper(btrim(c.company_code)) = upper(btrim(_code))
  );
END $$;

-- first sign-in: attach the new account to a company using its code
CREATE OR REPLACE FUNCTION public.join_company_with_code(_code text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _uid uuid := auth.uid(); _cid uuid; _email text; _existing uuid;
BEGIN
  IF _uid IS NULL THEN RETURN jsonb_build_object('ok', false, 'error', 'not signed in'); END IF;

  SELECT p.company_id INTO _existing FROM public.profiles p WHERE p.id = _uid;
  IF _existing IS NOT NULL THEN
    IF public.verify_company_code(_code) THEN
      RETURN jsonb_build_object('ok', true, 'company_id', _existing);
    END IF;
    RETURN jsonb_build_object('ok', false, 'error', 'This account belongs to a different company');
  END IF;

  SELECT c.id INTO _cid FROM public.companies c
  WHERE upper(btrim(c.company_code)) = upper(btrim(COALESCE(_code, ''))) AND c.status = 'active';
  IF _cid IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Invalid or inactive company code');
  END IF;

  SELECT lower(u.email) INTO _email FROM auth.users u WHERE u.id = _uid;
  INSERT INTO public.profiles (id, company_id, email, name)
  VALUES (_uid, _cid, _email, split_part(COALESCE(_email, ''), '@', 1))
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.user_roles (user_id, role) VALUES (_uid, 'company_user'::app_role)
  ON CONFLICT (user_id, role) DO NOTHING;

  RETURN jsonb_build_object('ok', true, 'company_id', _cid);
END $$;

CREATE OR REPLACE FUNCTION public.my_company()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _r jsonb;
BEGIN
  SELECT jsonb_build_object('id', c.id, 'company_name', c.company_name,
                            'company_code', c.company_code, 'status', c.status)
  INTO _r
  FROM public.companies c JOIN public.profiles p ON p.company_id = c.id
  WHERE p.id = auth.uid();
  RETURN _r;
END $$;

-- ============ SAFE DOCUMENT DELETE ============
CREATE OR REPLACE FUNCTION public.delete_document(_document_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _cid uuid; _doc_company uuid; _owner uuid;
BEGIN
  _cid := public.current_company_id();
  SELECT d.company_id, d.user_id INTO _doc_company, _owner FROM public.documents d WHERE d.id = _document_id;
  IF _doc_company IS NULL THEN RETURN false; END IF;

  IF NOT (public.is_super_admin()
          OR (_doc_company = _cid AND (public.is_company_admin() OR _owner = auth.uid()))) THEN
    RAISE EXCEPTION 'Not allowed to delete this document';
  END IF;

  UPDATE public.chat_history SET document_id = NULL WHERE document_id = _document_id;
  DELETE FROM public.document_chunks WHERE document_id = _document_id;
  DELETE FROM public.documents WHERE id = _document_id;
  RETURN true;
END $$;

-- ============ COMPANY-SCOPED ADMIN REPORTS ============
CREATE OR REPLACE FUNCTION public.admin_user_overview()
RETURNS TABLE(user_id uuid, email text, doc_count bigint, chunk_count bigint, query_count bigint, last_active timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _cid uuid;
BEGIN
  IF NOT public.is_company_admin() THEN RAISE EXCEPTION 'admin role required'; END IF;
  _cid := public.current_company_id();
  RETURN QUERY
  SELECT p.id, p.email,
         COALESCE(d.cnt, 0), COALESCE(d.chunks, 0), COALESCE(l.cnt, 0),
         GREATEST(COALESCE(l.last_at, p.created_at), COALESCE(d.last_at, p.created_at))
  FROM public.profiles p
  LEFT JOIN (SELECT documents.user_id uid, count(*) cnt, COALESCE(sum(documents.chunk_count),0)::bigint chunks, max(documents.created_at) last_at
             FROM public.documents GROUP BY documents.user_id) d ON d.uid = p.id
  LEFT JOIN (SELECT search_logs.user_id uid, count(*) cnt, max(search_logs.created_at) last_at
             FROM public.search_logs GROUP BY search_logs.user_id) l ON l.uid = p.id
  WHERE public.is_super_admin() OR p.company_id = _cid
  ORDER BY 6 DESC;
END $$;

CREATE OR REPLACE FUNCTION public.admin_recent_queries(_limit integer DEFAULT 100)
RETURNS TABLE(id uuid, email text, query text, mode text, results_count integer, latency_ms integer, success boolean, created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _cid uuid;
BEGIN
  IF NOT public.is_company_admin() THEN RAISE EXCEPTION 'admin role required'; END IF;
  _cid := public.current_company_id();
  RETURN QUERY
  SELECT s.id, p.email, s.query, s.mode, s.results_count, s.latency_ms, s.success, s.created_at
  FROM public.search_logs s
  LEFT JOIN public.profiles p ON p.id = s.user_id
  WHERE public.is_super_admin() OR s.company_id = _cid
  ORDER BY s.created_at DESC
  LIMIT COALESCE(_limit, 100);
END $$;

CREATE OR REPLACE FUNCTION public.admin_recent_documents(_limit integer DEFAULT 100)
RETURNS TABLE(id uuid, email text, name text, status text, chunk_count integer, size integer, created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _cid uuid;
BEGIN
  IF NOT public.is_company_admin() THEN RAISE EXCEPTION 'admin role required'; END IF;
  _cid := public.current_company_id();
  RETURN QUERY
  SELECT d.id, p.email, d.name, d.status, d.chunk_count, d.size, d.created_at
  FROM public.documents d
  LEFT JOIN public.profiles p ON p.id = d.user_id
  WHERE public.is_super_admin() OR d.company_id = _cid
  ORDER BY d.created_at DESC
  LIMIT COALESCE(_limit, 100);
END $$;

CREATE OR REPLACE FUNCTION public.admin_all_spaces()
RETURNS TABLE(id uuid, name text, domain text, description text, is_private boolean, owner_id uuid, created_at timestamptz, doc_count bigint, chunk_count bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _cid uuid;
BEGIN
  IF NOT public.is_company_admin() THEN RAISE EXCEPTION 'admin role required'; END IF;
  _cid := public.current_company_id();
  RETURN QUERY
  SELECT s.id, s.name, s.domain, s.description, s.is_private, s.owner_id, s.created_at,
         COALESCE(d.cnt, 0), COALESCE(d.chunks, 0)
  FROM public.knowledge_spaces s
  LEFT JOIN (SELECT documents.space_id sid, count(*) cnt, COALESCE(sum(documents.chunk_count),0)::bigint chunks
             FROM public.documents GROUP BY documents.space_id) d ON d.sid = s.id
  WHERE public.is_super_admin() OR s.company_id = _cid
  ORDER BY s.created_at ASC;
END $$;

-- ============ SUPER ADMIN ============
CREATE OR REPLACE FUNCTION public.super_admin_companies()
RETURNS TABLE(id uuid, company_name text, company_code text, status text, created_at timestamptz,
              user_count bigint, doc_count bigint, chunk_count bigint, query_count bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  RETURN QUERY
  SELECT c.id, c.company_name, c.company_code, c.status, c.created_at,
         (SELECT count(*) FROM public.profiles p WHERE p.company_id = c.id),
         (SELECT count(*) FROM public.documents d WHERE d.company_id = c.id),
         (SELECT COALESCE(sum(d.chunk_count),0)::bigint FROM public.documents d WHERE d.company_id = c.id),
         (SELECT count(*) FROM public.search_logs s WHERE s.company_id = c.id)
  FROM public.companies c
  ORDER BY c.created_at ASC;
END $$;

CREATE OR REPLACE FUNCTION public.super_admin_create_company(_name text, _code text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _id uuid;
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  IF btrim(COALESCE(_name,'')) = '' OR btrim(COALESCE(_code,'')) = '' THEN
    RAISE EXCEPTION 'Company name and code are required';
  END IF;
  INSERT INTO public.companies (company_name, company_code)
  VALUES (btrim(_name), upper(btrim(_code)))
  RETURNING id INTO _id;
  RETURN _id;
END $$;

CREATE OR REPLACE FUNCTION public.super_admin_set_company_status(_company_id uuid, _status text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  IF _status NOT IN ('active','inactive') THEN RAISE EXCEPTION 'invalid status'; END IF;
  UPDATE public.companies SET status = _status WHERE id = _company_id;
END $$;

CREATE OR REPLACE FUNCTION public.super_admin_company_users(_company_id uuid)
RETURNS TABLE(user_id uuid, email text, name text, roles text[], created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_super_admin() THEN RAISE EXCEPTION 'super admin role required'; END IF;
  RETURN QUERY
  SELECT p.id, p.email, p.name,
         COALESCE(ARRAY(SELECT r.role::text FROM public.user_roles r WHERE r.user_id = p.id), '{}'::text[]),
         p.created_at
  FROM public.profiles p WHERE p.company_id = _company_id
  ORDER BY p.created_at ASC;
END $$;

-- grant/revoke company admin (super admin anywhere, company admin inside own company)
CREATE OR REPLACE FUNCTION public.set_user_role(_user_id uuid, _role text, _enabled boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF _role NOT IN ('company_admin','company_user') THEN RAISE EXCEPTION 'invalid role'; END IF;
  IF NOT (public.is_super_admin() OR (public.is_company_admin() AND public.same_company(_user_id))) THEN
    RAISE EXCEPTION 'not allowed';
  END IF;
  IF _enabled THEN
    INSERT INTO public.user_roles (user_id, role) VALUES (_user_id, _role::app_role)
    ON CONFLICT (user_id, role) DO NOTHING;
  ELSE
    DELETE FROM public.user_roles WHERE user_id = _user_id AND role = _role::app_role;
  END IF;
END $$;

-- keep the legacy admin-email sync working, now also granting company_admin
CREATE OR REPLACE FUNCTION public.sync_my_admin_role()
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _email text; _confirmed timestamptz; _allowed boolean;
BEGIN
  SELECT lower(u.email), u.email_confirmed_at INTO _email, _confirmed FROM auth.users u WHERE u.id = auth.uid();
  IF _email IS NULL THEN RETURN false; END IF;
  SELECT EXISTS (SELECT 1 FROM public.admin_emails a WHERE a.email = _email) INTO _allowed;

  IF _allowed AND _confirmed IS NOT NULL THEN
    INSERT INTO public.user_roles (user_id, role) VALUES (auth.uid(), 'admin'::app_role)
    ON CONFLICT (user_id, role) DO NOTHING;
    INSERT INTO public.user_roles (user_id, role) VALUES (auth.uid(), 'company_admin'::app_role)
    ON CONFLICT (user_id, role) DO NOTHING;
    RETURN true;
  END IF;

  IF NOT _allowed THEN
    DELETE FROM public.user_roles WHERE user_id = auth.uid() AND role IN ('admin'::app_role,'company_admin'::app_role);
  END IF;
  RETURN false;
END $$;

-- ============ LOCK DOWN INTERNAL FUNCTIONS ============
REVOKE ALL ON FUNCTION public.enforce_company_id() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_profile_company() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.update_updated_at_column() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.current_company_id() FROM anon;
REVOKE ALL ON FUNCTION public.is_super_admin() FROM anon;
REVOKE ALL ON FUNCTION public.is_company_admin() FROM anon;
REVOKE ALL ON FUNCTION public.same_company(uuid) FROM anon;
REVOKE ALL ON FUNCTION public.has_role(uuid, app_role) FROM anon;
REVOKE ALL ON FUNCTION public.can_read_space(uuid, uuid) FROM anon;
REVOKE ALL ON FUNCTION public.can_write_space(uuid, uuid) FROM anon;
REVOKE ALL ON FUNCTION public.is_space_owner(uuid, uuid) FROM anon;
REVOKE ALL ON FUNCTION public.space_access_level(uuid, uuid) FROM anon;
REVOKE ALL ON FUNCTION public.sync_my_admin_role() FROM anon;
REVOKE ALL ON FUNCTION public.verify_company_code(text) FROM anon;
REVOKE ALL ON FUNCTION public.join_company_with_code(text) FROM anon;
REVOKE ALL ON FUNCTION public.my_company() FROM anon;
REVOKE ALL ON FUNCTION public.delete_document(uuid) FROM anon;
REVOKE ALL ON FUNCTION public.set_user_role(uuid, text, boolean) FROM anon;
REVOKE ALL ON FUNCTION public.admin_user_overview() FROM anon;
REVOKE ALL ON FUNCTION public.admin_recent_queries(integer) FROM anon;
REVOKE ALL ON FUNCTION public.admin_recent_documents(integer) FROM anon;
REVOKE ALL ON FUNCTION public.admin_all_spaces() FROM anon;
REVOKE ALL ON FUNCTION public.admin_add_admin_email(text) FROM anon;
REVOKE ALL ON FUNCTION public.admin_remove_admin_email(text) FROM anon;
REVOKE ALL ON FUNCTION public.admin_list_admin_emails() FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_companies() FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_create_company(text, text) FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_set_company_status(uuid, text) FROM anon;
REVOKE ALL ON FUNCTION public.super_admin_company_users(uuid) FROM anon;
REVOKE ALL ON FUNCTION public.match_document_chunks(extensions.vector, uuid, double precision, integer, uuid, uuid) FROM anon;