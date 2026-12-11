-- Production least-privilege release for the existing public schema.
-- Remove unauthenticated access without changing authenticated or service-role grants.
-- Keep this migration additive/reversible: no application rows are read, changed or deleted.

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC, anon;

-- New public objects must not silently inherit anonymous access.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM PUBLIC, anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM PUBLIC, anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon;

ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE ALL ON TABLES FROM PUBLIC, anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM PUBLIC, anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon;

-- Pure pre-authorization helper RPCs are for signed-in application users only.
REVOKE ALL ON FUNCTION public.build_preauth_dedup_fingerprint(uuid,uuid,uuid,uuid,date,text,jsonb)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.build_preauth_dedup_fingerprint(uuid,uuid,uuid,uuid,date,text,jsonb)
  TO authenticated;

REVOKE ALL ON FUNCTION public.normalize_preauth_client_name(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.normalize_preauth_client_name(text)
  TO authenticated;

REVOKE ALL ON FUNCTION public.pre_auth_complete_fingerprint(uuid,text,date,text,text,uuid,text,text,text,text,uuid,uuid,date,text,numeric,jsonb)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pre_auth_complete_fingerprint(uuid,text,date,text,text,uuid,text,text,text,text,uuid,uuid,date,text,numeric,jsonb)
  TO authenticated;

REVOKE ALL ON FUNCTION public.preauth_complete_fingerprint(uuid,text,date,text,text,uuid,text,text,text,text,uuid,uuid,date,text,numeric,jsonb)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.preauth_complete_fingerprint(uuid,text,date,text,text,uuid,text,text,text,text,uuid,uuid,date,text,numeric,jsonb)
  TO authenticated;

-- The lifecycle transition helper is called by the SECURITY INVOKER public RPC.
REVOKE ALL ON FUNCTION security_internal.transition_preauthorization_atomic(uuid,text,text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.transition_preauthorization_atomic(uuid,text,text)
  TO authenticated;

-- The lifecycle guard is trigger-only and must not be directly callable by clients.
REVOKE ALL ON FUNCTION security_internal.guard_preauth_lifecycle_mutation()
  FROM PUBLIC, anon, authenticated;

-- The private finalizer is reachable only through its public invoker wrapper.
REVOKE ALL ON FUNCTION security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)
  TO authenticated;

ALTER FUNCTION public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)
  SECURITY INVOKER;
ALTER FUNCTION public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)
  SET search_path TO '';

REVOKE ALL ON FUNCTION public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)
  TO authenticated;

-- All references in these trigger/helper bodies are schema-qualified.
ALTER FUNCTION public.audit_trigger_fn() SET search_path TO '';
ALTER FUNCTION public.handle_new_user() SET search_path TO '';
ALTER FUNCTION public.has_role(uuid,public.app_role) SET search_path TO '';
ALTER FUNCTION security_internal.set_preauth_request_number() SET search_path TO '';
