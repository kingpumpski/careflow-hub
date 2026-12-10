-- Static security and consumer contract for the context-aware permission resolver.
-- Behavioral coverage is provided by department_claim_case_permission_behavior.test.sql.

DO $test$
DECLARE
  v_oid oid;
  v_definer boolean;
  v_config text[];
  v_definition text;
  v_policy_count integer;
  v_acl_has_public boolean;
BEGIN
  SELECT p.oid, p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
    INTO v_oid, v_definer, v_config, v_definition
  FROM pg_catalog.pg_proc p
  JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'security_internal'
    AND p.proname = 'current_user_has_permission_in_department'
    AND pg_get_function_identity_arguments(p.oid) = 'p_facility_id uuid, p_department_id uuid, p_permission_key text';

  IF v_oid IS NULL THEN
    RAISE EXCEPTION 'Context-aware department permission resolver is missing';
  END IF;
  IF v_definer IS DISTINCT FROM true OR NOT coalesce(v_config @> ARRAY['search_path=""'], false) THEN
    RAISE EXCEPTION 'Context resolver must be SECURITY DEFINER with an empty search_path';
  END IF;
  IF position('(SELECT auth.uid())' IN v_definition) = 0
     OR position('user_has_facility_access' IN v_definition) = 0
     OR position('current_user_has_permission' IN v_definition) = 0
     OR position('has_department_permission' IN v_definition) = 0
     OR position('f.active = true' IN v_definition) = 0
     OR position('d.facility_id = p_facility_id' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Context resolver is missing an authentication, facility, department or global/scoped permission guard';
  END IF;

  IF has_function_privilege('anon', v_oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous users must not execute the context resolver';
  END IF;
  IF NOT has_function_privilege('authenticated', v_oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated RLS and RPC callers require context resolver execution';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM pg_catalog.aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
    WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'
  ) INTO v_acl_has_public
  FROM pg_catalog.pg_proc p
  WHERE p.oid = v_oid;
  IF v_acl_has_public THEN
    RAISE EXCEPTION 'PUBLIC must not retain EXECUTE on the context resolver';
  END IF;

  -- The unscoped global resolver remains separate and must not read department grants.
  SELECT pg_get_functiondef('security_internal.current_user_has_permission(text)'::regprocedure)
    INTO v_definition;
  IF position('department_permission_grants' IN v_definition) > 0 THEN
    RAISE EXCEPTION 'Department grants leaked into the unscoped global permission resolver';
  END IF;

  SELECT count(*) INTO v_policy_count
  FROM pg_catalog.pg_policies
  WHERE schemaname = 'public'
    AND tablename IN ('claim_cases', 'claim_case_events')
    AND policyname IN ('claim_cases_select_facility_permission', 'claim_case_events_select_facility_permission')
    AND qual LIKE '%current_user_has_permission_in_department%';
  IF v_policy_count <> 2 THEN
    RAISE EXCEPTION 'Both claim-case read policies must use the context-aware resolver; found %', v_policy_count;
  END IF;

  SELECT pg_get_functiondef('security_internal.create_individual_claim_case(uuid, uuid, uuid, text, date, numeric, text, text, text, text, uuid, date, date, text)'::regprocedure)
    INTO v_definition;
  IF position('current_user_has_permission_in_department' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Claim-case creation RPC is not using the context-aware resolver';
  END IF;

  SELECT pg_get_functiondef('security_internal.transition_individual_claim_case(uuid, text, text, numeric, numeric, text)'::regprocedure)
    INTO v_definition;
  IF position('current_user_has_permission_in_department' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Claim-case transition RPC is not using the context-aware resolver';
  END IF;
END;
$test$;
