-- Run with: supabase test db
-- Internal pre-authorization functions must expose only the execution
-- privileges required by their wrapper/trigger contracts.

DO $transition_acl$
DECLARE
  v_internal oid := to_regprocedure('security_internal.transition_preauthorization_atomic(uuid,text,text)');
  v_public oid := to_regprocedure('public.transition_preauthorization_atomic(uuid,text,text)');
BEGIN
  IF v_internal IS NULL OR v_public IS NULL THEN
    RAISE EXCEPTION 'Pre-authorization transition RPC contract is incomplete';
  END IF;

  IF has_function_privilege('anon',v_internal,'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous role must not execute the internal transition helper';
  END IF;
  IF NOT has_function_privilege('authenticated',v_internal,'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated role must retain internal transition execution for the invoker wrapper';
  END IF;
  IF has_function_privilege('anon',v_public,'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous role must not execute the public transition RPC';
  END IF;
  IF NOT has_function_privilege('authenticated',v_public,'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated role must retain public transition RPC execution';
  END IF;
END;
$transition_acl$;

DO $trigger_guard_acl$
DECLARE
  v_guard oid := to_regprocedure('security_internal.guard_preauth_lifecycle_mutation()');
BEGIN
  IF v_guard IS NULL THEN
    RAISE EXCEPTION 'Pre-authorization lifecycle trigger guard is missing';
  END IF;

  IF has_function_privilege('anon',v_guard,'EXECUTE')
     OR has_function_privilege('authenticated',v_guard,'EXECUTE') THEN
    RAISE EXCEPTION 'Client roles must not have EXECUTE on the trigger-only lifecycle guard';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_trigger t
    JOIN pg_class c ON c.oid=t.tgrelid
    JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public'
      AND c.relname='pre_authorizations'
      AND t.tgname='trg_guard_preauth_lifecycle_mutation'
      AND NOT t.tgisinternal
      AND t.tgenabled <> 'D'
      AND t.tgfoid=v_guard
  ) THEN
    RAISE EXCEPTION 'Lifecycle guard trigger must remain installed and enabled';
  END IF;
END;
$trigger_guard_acl$;
