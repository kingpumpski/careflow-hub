-- Verify public schema ACLs are least-privilege for anonymous requests.
DO $public_relations$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT c.oid, n.nspname, c.relname
    FROM pg_class c
    JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relkind IN ('r','p','v','m')
  LOOP
    IF has_table_privilege('anon',r.oid,'SELECT')
       OR has_table_privilege('anon',r.oid,'INSERT')
       OR has_table_privilege('anon',r.oid,'UPDATE')
       OR has_table_privilege('anon',r.oid,'DELETE')
       OR has_table_privilege('anon',r.oid,'TRUNCATE')
       OR has_table_privilege('anon',r.oid,'REFERENCES')
       OR has_table_privilege('anon',r.oid,'TRIGGER') THEN
      RAISE EXCEPTION 'anon retains privileges on public.%',r.relname;
    END IF;
  END LOOP;
END;
$public_relations$;

DO $defaults$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_default_acl d
    JOIN pg_namespace n ON n.oid=d.defaclnamespace
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE n.nspname='public'
      AND d.defaclrole = 'postgres'::regrole
      AND d.defaclobjtype IN ('r','S','f')
      AND (a.grantee=0 OR a.grantee=(SELECT oid FROM pg_roles WHERE rolname='anon'))
  ) THEN
    RAISE EXCEPTION 'PUBLIC or anon still has default privileges on new public objects';
  END IF;
END;
$defaults$;

DO $rpc_acl$
DECLARE
  v_internal oid;
  v_public oid;
  v_guard oid;
  v_transition oid;
BEGIN
  v_internal := to_regprocedure('security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)');
  v_public := to_regprocedure('public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)');
  v_guard := to_regprocedure('security_internal.guard_preauth_lifecycle_mutation()');
  v_transition := to_regprocedure('security_internal.transition_preauthorization_atomic(uuid,text,text)');

  IF v_internal IS NULL OR v_public IS NULL OR v_guard IS NULL OR v_transition IS NULL THEN
    RAISE EXCEPTION 'Pre-authorization RPC security contract is incomplete';
  END IF;
  IF has_function_privilege('anon',v_internal,'EXECUTE')
     OR NOT has_function_privilege('authenticated',v_internal,'EXECUTE') THEN
    RAISE EXCEPTION 'Private finalizer must be authenticated-only';
  END IF;
  IF has_function_privilege('anon',v_public,'EXECUTE')
     OR NOT has_function_privilege('authenticated',v_public,'EXECUTE') THEN
    RAISE EXCEPTION 'Public finalizer wrapper must be authenticated-only';
  END IF;
  IF (SELECT prosecdef FROM pg_proc WHERE oid=v_public) THEN
    RAISE EXCEPTION 'Public finalizer wrapper must be SECURITY INVOKER';
  END IF;
  IF has_function_privilege('anon',v_guard,'EXECUTE')
     OR has_function_privilege('authenticated',v_guard,'EXECUTE') THEN
    RAISE EXCEPTION 'Trigger-only guard must not be client-callable';
  END IF;
  IF has_function_privilege('anon',v_transition,'EXECUTE')
     OR NOT has_function_privilege('authenticated',v_transition,'EXECUTE') THEN
    RAISE EXCEPTION 'Transition helper must be authenticated-only';
  END IF;
END;
$rpc_acl$;

DO $auth_grants$
BEGIN
  IF NOT has_table_privilege('authenticated','public.claims','SELECT')
     OR NOT has_table_privilege('authenticated','public.claims_settlement_periods','SELECT')
     OR NOT has_table_privilege('authenticated','public.claims_outstanding_periods','SELECT')
     OR NOT has_table_privilege('authenticated','public.notifications','SELECT') THEN
    RAISE EXCEPTION 'Authenticated operational read grants were unexpectedly removed';
  END IF;
END;
$auth_grants$;
