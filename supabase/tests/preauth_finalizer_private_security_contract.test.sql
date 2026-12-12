-- Run with: supabase test db
-- Pin the privileged implementation to the prepared-only, caller-authorized contract.
-- Catalog/source-contract checks complement restored-copy behavior and isolation tests.

DO $private_finalizer_contract$
DECLARE
  v_function oid;
  v_definition text;
  v_config text[];
  v_is_definer boolean;
BEGIN
  v_function := to_regprocedure(
    'security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)'
  );
  IF v_function IS NULL THEN
    RAISE EXCEPTION 'Private prepared-handoff finalizer is missing';
  END IF;

  SELECT prosecdef, proconfig, pg_get_functiondef(oid)
    INTO v_is_definer, v_config, v_definition
  FROM pg_proc WHERE oid = v_function;

  IF NOT v_is_definer THEN
    RAISE EXCEPTION 'Private finalizer must remain SECURITY DEFINER behind its invoker wrapper';
  END IF;
  IF NOT coalesce(v_config, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[] THEN
    RAISE EXCEPTION 'Private finalizer must pin an empty search_path';
  END IF;
  IF position('auth.uid()' in v_definition) = 0
     OR position('current_user_has_permission' in v_definition) = 0
     OR position('preauth.write' in v_definition) = 0 THEN
    RAISE EXCEPTION 'Private finalizer must require an authenticated caller with preauth.write';
  END IF;
  IF position('user_has_facility_access' in v_definition) = 0
     OR position('FACILITY_ACCESS_DENIED' in v_definition) = 0 THEN
    RAISE EXCEPTION 'Private finalizer must enforce facility membership/access';
  END IF;
  IF position('pg_advisory_xact_lock' in v_definition) = 0
     OR position('IDEMPOTENCY_PAYLOAD_MISMATCH' in v_definition) = 0 THEN
    RAISE EXCEPTION 'Private finalizer must retain serialized idempotency and payload mismatch protection';
  END IF;
  IF position('public.preauthorization_submissions' in v_definition) = 0
     OR position('public.preauth_submissions' in v_definition) > 0
     OR position('public.pre_auth_submissions' in v_definition) > 0 THEN
    RAISE EXCEPTION 'Private finalizer must write only to the canonical prepared-handoff relation';
  END IF;
  IF position('''prepared''' in v_definition) = 0
     OR position('queued' in lower(v_definition)) > 0
     OR position('delivered' in lower(v_definition)) > 0
     OR position('external_reference' in lower(v_definition)) > 0 THEN
    RAISE EXCEPTION 'Private finalizer must not expose insurer queue, delivery or approval states';
  END IF;

  IF has_function_privilege('anon', v_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous role must not execute the private finalizer';
  END IF;
  IF NOT has_function_privilege('authenticated', v_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated role must retain private execution for the invoker wrapper';
  END IF;
  IF EXISTS (
    SELECT 1
    FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
    WHERE p.oid = v_function
      AND a.grantee = 0
      AND a.privilege_type = 'EXECUTE'
  ) THEN
    RAISE EXCEPTION 'PUBLIC must not inherit EXECUTE on the private finalizer';
  END IF;
END;
$private_finalizer_contract$;

DO $prepared_register_contract$
DECLARE
  v_relation oid;
  v_policy_count integer;
BEGIN
  v_relation := to_regclass('public.preauthorization_submissions');
  IF v_relation IS NULL THEN
    RAISE EXCEPTION 'Canonical prepared-handoff register is missing';
  END IF;
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = v_relation) THEN
    RAISE EXCEPTION 'Prepared-handoff register must have row-level security enabled';
  END IF;
  IF has_table_privilege('anon', v_relation, 'SELECT')
     OR has_table_privilege('anon', v_relation, 'INSERT')
     OR has_table_privilege('anon', v_relation, 'UPDATE')
     OR has_table_privilege('anon', v_relation, 'DELETE') THEN
    RAISE EXCEPTION 'Anonymous role must have no prepared-handoff table privileges';
  END IF;
  IF has_table_privilege('authenticated', v_relation, 'UPDATE')
     OR has_table_privilege('authenticated', v_relation, 'DELETE') THEN
    RAISE EXCEPTION 'Authenticated clients must not mutate or delete prepared-handoff snapshots';
  END IF;

  SELECT count(*) INTO v_policy_count
  FROM pg_policies
  WHERE schemaname = 'public'
    AND tablename = 'preauthorization_submissions'
    AND policyname = 'preauthorization_submissions_select_facility'
    AND cmd = 'SELECT'
    AND coalesce(qual, '') ILIKE '%user_has_facility_access%';
  IF v_policy_count <> 1 THEN
    RAISE EXCEPTION 'Expected one facility-scoped SELECT policy on prepared-handoff register';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'preauthorization_submissions'
      AND cmd IN ('INSERT', 'ALL')
  ) THEN
    RAISE EXCEPTION 'Direct insert policies are forbidden; creation must pass through the permission-checked finalizer';
  END IF;
  IF has_table_privilege('authenticated', v_relation, 'INSERT') THEN
    RAISE EXCEPTION 'Authenticated clients must not insert prepared-handoff rows directly';
  END IF;
END;
$prepared_register_contract$;
