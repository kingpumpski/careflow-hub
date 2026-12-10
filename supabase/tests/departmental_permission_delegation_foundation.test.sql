-- Department delegation database contract.
-- This test is intentionally schema/ACL-focused; behavioral negative cases are
-- exercised by the RPC guards and the disposable migration replay workflow.

DO $test$
DECLARE
  v_table text;
  v_function regprocedure;
  v_definition text;
  v_config text[];
  v_security_definer boolean;
  v_count integer;
  v_expected_tables text[] := ARRAY[
    'facility_departments',
    'department_memberships',
    'department_delegable_permissions',
    'department_permission_delegation_authorities',
    'department_permission_grants'
  ];
  v_internal_entrypoints regprocedure[] := ARRAY[
    'security_internal.set_facility_department_active_unlocked(uuid,boolean,text)'::regprocedure,
    'security_internal.get_facility_departments(uuid)'::regprocedure,
    'security_internal.get_department_delegable_permissions()'::regprocedure,
    'security_internal.get_department_permission_delegation_authorities(uuid)'::regprocedure,
    'security_internal.get_department_permission_delegation_authority_history(uuid)'::regprocedure,
    'security_internal.create_facility_department(uuid,text,text,text)'::regprocedure,
    'security_internal.set_department_member_unlocked(uuid,uuid,boolean,boolean,text)'::regprocedure,
    'security_internal.set_department_delegable_permission_unlocked(text,boolean,text)'::regprocedure,
    'security_internal.set_department_permission_delegation_authority_unlocked(uuid,uuid,text,timestamptz,text)'::regprocedure,
    'security_internal.revoke_department_permission_delegation_authority_unlocked(uuid,text)'::regprocedure,
    'security_internal.grant_department_permission_unlocked(uuid,uuid,text,timestamptz,text)'::regprocedure,
    'security_internal.revoke_department_permission_grant_unlocked(uuid,text)'::regprocedure,
    'security_internal.get_my_department_memberships()'::regprocedure,
    'security_internal.get_my_department_permissions()'::regprocedure,
    'security_internal.get_department_members(uuid)'::regprocedure,
    'security_internal.get_department_permission_grants(uuid)'::regprocedure
  ];
  v_public_wrappers regprocedure[] := ARRAY[
    'public.set_facility_department_active(uuid,boolean,text)'::regprocedure,
    'public.get_facility_departments(uuid)'::regprocedure,
    'public.get_department_delegable_permissions()'::regprocedure,
    'public.get_department_permission_delegation_authorities(uuid)'::regprocedure,
    'public.get_department_permission_delegation_authority_history(uuid)'::regprocedure,
    'public.create_facility_department(uuid,text,text,text)'::regprocedure,
    'public.set_department_member(uuid,uuid,boolean,boolean,text)'::regprocedure,
    'public.set_department_delegable_permission(text,boolean,text)'::regprocedure,
    'public.set_department_permission_delegation_authority(uuid,uuid,text,timestamptz,text)'::regprocedure,
    'public.revoke_department_permission_delegation_authority(uuid,text)'::regprocedure,
    'public.grant_department_permission(uuid,uuid,text,timestamptz,text)'::regprocedure,
    'public.revoke_department_permission_grant(uuid,text)'::regprocedure,
    'public.get_my_department_memberships()'::regprocedure,
    'public.get_my_department_permissions()'::regprocedure,
    'public.get_department_members(uuid)'::regprocedure,
    'public.get_department_permission_grants(uuid)'::regprocedure
  ];
  v_wrapper regprocedure;
  v_actor_id uuid := gen_random_uuid();
  v_original_claim text := current_setting('request.jwt.claim.sub', true);
  v_denied boolean;
BEGIN
  FOREACH v_table IN ARRAY v_expected_tables LOOP
    IF to_regclass(format('public.%I', v_table)) IS NULL THEN
      RAISE EXCEPTION 'Department delegation table % is missing', v_table;
    END IF;
    IF NOT (
      SELECT c.relrowsecurity
      FROM pg_catalog.pg_class c
      WHERE c.oid = to_regclass(format('public.%I', v_table))
    ) THEN
      RAISE EXCEPTION 'RLS is not enabled on %', v_table;
    END IF;
    IF has_table_privilege('anon', format('public.%I', v_table), 'SELECT')
       OR has_table_privilege('authenticated', format('public.%I', v_table), 'SELECT')
       OR has_table_privilege('authenticated', format('public.%I', v_table), 'INSERT')
       OR has_table_privilege('authenticated', format('public.%I', v_table), 'UPDATE')
       OR has_table_privilege('authenticated', format('public.%I', v_table), 'DELETE') THEN
      RAISE EXCEPTION 'Direct client table access must remain revoked on %', v_table;
    END IF;
  END LOOP;

  IF EXISTS (SELECT 1 FROM public.department_delegable_permissions WHERE enabled = true) THEN
    RAISE EXCEPTION 'Department permissions must not be enabled for delegation by default';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.department_memberships'::regclass
      AND conname = 'department_memberships_facility_membership_fk'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.department_permission_grants'::regclass
      AND conname = 'department_grant_recipient_membership_fk'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.department_permission_grants'::regclass
      AND conname = 'department_grant_authority_scope_fk'
  ) THEN
    RAISE EXCEPTION 'Composite facility/department/user/authority foreign keys are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_index
    WHERE indexrelid = 'public.department_permission_grant_one_active_uq'::regclass
      AND indisunique
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_index
    WHERE indexrelid = 'public.department_authority_one_active_scope_uq'::regclass
      AND indisunique
  ) THEN
    RAISE EXCEPTION 'Active authority/grant uniqueness guards are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_trigger t
    WHERE t.tgrelid = 'public.facility_memberships'::regclass
      AND t.tgname = 'sync_department_membership_on_facility_suspension'
      AND NOT t.tgisinternal
  ) THEN
    RAISE EXCEPTION 'Facility suspension does not invalidate department memberships and delegated access';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_trigger t
    WHERE t.tgrelid = 'public.audit_logs'::regclass
      AND t.tgfoid = 'security_internal.notify_from_audit_log()'::regprocedure
      AND NOT t.tgisinternal
  ) THEN
    RAISE EXCEPTION 'Audit-driven notification fan-out is not installed';
  END IF;

  FOREACH v_wrapper IN ARRAY v_public_wrappers LOOP
    SELECT p.prosecdef, p.proconfig
      INTO v_security_definer, v_config
    FROM pg_catalog.pg_proc p
    WHERE p.oid = v_wrapper;
    IF v_security_definer IS DISTINCT FROM false THEN
      RAISE EXCEPTION 'Public RPC wrapper % must be SECURITY INVOKER', v_wrapper;
    END IF;
    IF NOT coalesce(v_config @> ARRAY['search_path=""'], false) THEN
      RAISE EXCEPTION 'Public RPC wrapper % must pin an empty search_path', v_wrapper;
    END IF;
    IF NOT has_function_privilege('authenticated', v_wrapper, 'EXECUTE')
       OR has_function_privilege('anon', v_wrapper, 'EXECUTE') THEN
      RAISE EXCEPTION 'Public RPC wrapper % must be authenticated-only', v_wrapper;
    END IF;
  END LOOP;

  SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
    INTO v_security_definer, v_config, v_definition
  FROM pg_catalog.pg_proc p
  WHERE p.oid = 'security_internal.has_department_permission(uuid,uuid,uuid,text)'::regprocedure;
  IF v_security_definer IS DISTINCT FROM true
     OR NOT coalesce(v_config @> ARRAY['search_path=""'], false)
     OR position('auth.uid()' IN v_definition) = 0
     OR position('department_permission_grants' IN v_definition) = 0
     OR position('revoked_at' IN v_definition) = 0
     OR position('expires_at' IN v_definition) = 0
     OR position('d.active = true' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Scoped permission predicate is missing caller, expiry, revocation or fixed-search-path safeguards';
  END IF;

  SELECT pg_get_functiondef('security_internal.set_department_delegable_permission_unlocked(text,boolean,text)'::regprocedure)
    INTO v_definition;
  IF position('users.manage' IN v_definition) = 0
     OR position('settings.manage' IN v_definition) = 0
     OR position('audit.read' IN v_definition) = 0
     OR position('payments.write' IN v_definition) = 0
     OR position('ledger.write' IN v_definition) = 0
     OR position('department|tenant|organization|auth|identity' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Protected permission denylist is missing from the delegation allowlist control';
  END IF;

  SELECT pg_get_functiondef('security_internal.set_facility_department_active_unlocked(uuid,boolean,text)'::regprocedure)
    INTO v_definition;
  IF position('department_permission_grants' IN v_definition) = 0
     OR position('department_permission_delegation_authorities' IN v_definition) = 0
     OR position('department_memberships' IN v_definition) = 0
     OR position('Department deactivated' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Department deactivation must revoke grants, authorities and memberships';
  END IF;

  SELECT pg_get_functiondef('security_internal.get_department_permission_delegation_authorities(uuid)'::regprocedure)
    INTO v_definition;
  IF position('v_is_superuser' IN v_definition) = 0
     OR position('a.supervisor_user_id = v_actor' IN v_definition) = 0
     OR position('is_supervisor = true' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Delegation authority history must be visible only to the system superuser or the supervisor who owns it';
  END IF;

  SELECT pg_get_functiondef('security_internal.set_department_member_unlocked(uuid,uuid,boolean,boolean,text)'::regprocedure)
    INTO v_definition;
  IF position('v_was_supervisor' IN v_definition) = 0
     OR position('supervisor designation removed' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Removing supervisor designation must revoke the supervisor authority and its grants';
  END IF;

  SELECT pg_get_functiondef('security_internal.grant_department_permission_unlocked(uuid,uuid,text,timestamptz,text)'::regprocedure)
    INTO v_definition;
  IF position('p_recipient_user_id = v_actor' IN v_definition) = 0
     OR position('90 days' IN v_definition) = 0
     OR position('v_authority.expires_at' IN v_definition) = 0
     OR position('department_user_has_explicit_denial' IN v_definition) = 0
     OR position('is_supervisor = true' IN v_definition) = 0
     OR position('department_user_has_permission' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Grant RPC is missing self-grant, bounded expiry, authority, global-denial or supervisor/permission checks';
  END IF;

  SELECT pg_get_functiondef('security_internal.current_user_has_permission(text)'::regprocedure)
    INTO v_definition;
  IF position('department_permission_grants' IN v_definition) > 0 THEN
    RAISE EXCEPTION 'Department grants must not leak into the unscoped global permission resolver';
  END IF;

  SELECT pg_get_functiondef('public.get_my_permissions()'::regprocedure)
    INTO v_definition;
  IF position('department_permission_grants' IN v_definition) > 0 THEN
    RAISE EXCEPTION 'Department grants must not leak into the global permission catalogue';
  END IF;

  SELECT count(*) INTO v_count
  FROM pg_catalog.pg_proc p
  JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'security_internal'
    AND p.proname IN (
      'department_permission_catalog_contains',
      'department_user_has_permission',
      'department_user_has_explicit_denial',
      'assert_department_superuser',
      'write_department_audit_event',
      'create_facility_department',
      'set_department_member',
      'set_department_delegable_permission',
      'set_department_permission_delegation_authority',
      'revoke_department_permission_delegation_authority',
      'grant_department_permission',
      'revoke_department_permission_grant',
      'has_department_permission',
      'get_my_department_memberships',
      'get_my_department_permissions',
      'get_department_members',
      'get_department_permission_grants',
      'set_facility_department_active',
      'get_facility_departments',
      'get_department_delegable_permissions',
      'get_department_permission_delegation_authorities',
      'get_department_permission_delegation_authority_history',
      'sync_department_membership_on_facility_suspension'
    )
    AND p.prosecdef = true
    AND p.proconfig @> ARRAY['search_path=""']
    AND NOT has_function_privilege('anon', p.oid, 'EXECUTE');
  IF v_count <> 23 THEN
    RAISE EXCEPTION 'Expected 23 private department functions with SECURITY DEFINER, empty search_path and no anon execution; found %', v_count;
  END IF;

  FOREACH v_wrapper IN ARRAY v_internal_entrypoints LOOP
    IF has_function_privilege('anon', v_wrapper, 'EXECUTE')
       OR NOT has_function_privilege('authenticated', v_wrapper, 'EXECUTE') THEN
      RAISE EXCEPTION 'Private entrypoint % must be executable by authenticated wrappers only', v_wrapper;
    END IF;
  END LOOP;

  -- Runtime negative check: unauthenticated callers cannot create a department.
  PERFORM set_config('request.jwt.claim.sub', '', true);
  v_denied := false;
  BEGIN
    PERFORM public.create_facility_department(
      gen_random_uuid(), 'test-dept', 'Test Department', 'Contract test reason'
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  IF NOT v_denied THEN
    RAISE EXCEPTION 'Unauthenticated department creation was not rejected';
  END IF;

  -- Runtime negative check: even a caller with no department membership cannot
  -- grant a permission to themselves. This guard runs before department lookup.
  PERFORM set_config('request.jwt.claim.sub', v_actor_id::text, true);
  v_denied := false;
  BEGIN
    PERFORM public.grant_department_permission(
      gen_random_uuid(), v_actor_id, 'claims.read',
      now() + interval '1 day', 'Self-grant contract test'
    );
  EXCEPTION WHEN OTHERS THEN
    v_denied := SQLERRM = 'A different recipient, valid permission, expiry (within 90 days) and reason are required';
  END;
  IF NOT v_denied THEN
    RAISE EXCEPTION 'Self-grant attempt was not rejected by the database';
  END IF;

  IF security_internal.has_department_permission(
    v_actor_id, gen_random_uuid(), gen_random_uuid(), 'claims.read'
  ) THEN
    RAISE EXCEPTION 'A user without an active scoped grant received a department permission';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', coalesce(v_original_claim, ''), true);
END;
$test$;
