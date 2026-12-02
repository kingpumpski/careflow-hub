-- Direct writes to prepared handoff records must not bypass the finalizer.
DO $test$
DECLARE
  v_table regclass := 'public.preauthorization_submissions'::regclass;
  v_public regprocedure := 'public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)'::regprocedure;
  v_internal regprocedure := 'security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)'::regprocedure;
  v_public_proc pg_proc%ROWTYPE;
  v_internal_proc pg_proc%ROWTYPE;
  v_definition text;
BEGIN
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid=v_table) THEN
    RAISE EXCEPTION 'Prepared handoff relation must retain RLS';
  END IF;

  IF has_table_privilege('anon',v_table,'SELECT')
     OR has_table_privilege('anon',v_table,'INSERT')
     OR has_table_privilege('anon',v_table,'UPDATE')
     OR has_table_privilege('anon',v_table,'DELETE') THEN
    RAISE EXCEPTION 'Anonymous role must have no prepared-handoff table access';
  END IF;

  IF NOT has_table_privilege('authenticated',v_table,'SELECT')
     OR has_table_privilege('authenticated',v_table,'INSERT')
     OR has_table_privilege('authenticated',v_table,'UPDATE')
     OR has_table_privilege('authenticated',v_table,'DELETE') THEN
    RAISE EXCEPTION 'Authenticated users may read prepared handoffs but must not write them directly';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public'
      AND tablename='preauthorization_submissions'
      AND cmd IN ('INSERT','ALL')
  ) THEN
    RAISE EXCEPTION 'Prepared-handoff table must not expose a direct INSERT policy';
  END IF;

  SELECT * INTO v_public_proc FROM pg_proc WHERE oid=v_public;
  SELECT * INTO v_internal_proc FROM pg_proc WHERE oid=v_internal;
  IF v_public_proc.prosecdef
     OR NOT coalesce(v_public_proc.proconfig @> ARRAY['search_path=""'],false) THEN
    RAISE EXCEPTION 'Public finalizer must remain SECURITY INVOKER with empty search_path';
  END IF;
  IF NOT v_internal_proc.prosecdef
     OR NOT coalesce(v_internal_proc.proconfig @> ARRAY['search_path=""'],false) THEN
    RAISE EXCEPTION 'Private finalizer must remain SECURITY DEFINER with empty search_path';
  END IF;

  IF NOT has_function_privilege('authenticated',v_public,'EXECUTE')
     OR has_function_privilege('anon',v_public,'EXECUTE')
     OR has_function_privilege('anon',v_internal,'EXECUTE')
     OR NOT has_function_privilege('authenticated',v_internal,'EXECUTE') THEN
    RAISE EXCEPTION 'Only authenticated callers may execute the finalizer path';
  END IF;

  SELECT pg_get_functiondef(v_internal) INTO v_definition;
  IF position('insert into public.preauthorization_submissions' IN lower(v_definition))=0
     OR position('current_user_has_permission' IN lower(v_definition))=0
     OR position('register_preauth_document' IN lower(v_definition))=0
     OR position('prepare_preauth_handoff' IN lower(v_definition))=0 THEN
    RAISE EXCEPTION 'Private finalizer must retain permission checks and atomically create prepared handoff evidence';
  END IF;
END;
$test$;
