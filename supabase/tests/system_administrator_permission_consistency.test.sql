-- Contract tests for system-administrator permission consistency.
-- Runtime identity permutations are exercised in the disposable Supabase
-- migration replay environment; this test verifies deployed function contracts.

DO $test$
DECLARE
  v_function regprocedure;
  v_definition text;
  v_config text[];
  v_security_definer boolean;
  v_public_execute boolean;
  v_count integer;
  v_expected regprocedure[] := ARRAY[
    'security_internal.current_user_has_permission(text)'::regprocedure,
    'security_internal.user_has_facility_access(uuid)'::regprocedure,
    'public.user_has_facility_access(uuid)'::regprocedure,
    'public.get_my_permissions()'::regprocedure
  ];
BEGIN
  FOREACH v_function IN ARRAY v_expected LOOP
    SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
      INTO v_security_definer, v_config, v_definition
    FROM pg_catalog.pg_proc p
    WHERE p.oid = v_function;

    IF v_security_definer IS DISTINCT FROM true THEN
      RAISE EXCEPTION 'Function % must remain SECURITY DEFINER', v_function;
    END IF;
    IF NOT coalesce(v_config @> ARRAY['search_path=""'], false) THEN
      RAISE EXCEPTION 'Function % must pin an empty search_path', v_function;
    END IF;

    SELECT EXISTS (
      SELECT 1
      FROM aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) acl
      WHERE acl.grantee = 0 AND acl.privilege_type = 'EXECUTE'
    )
    INTO v_public_execute
    FROM pg_catalog.pg_proc p
    WHERE p.oid = v_function;

    IF v_public_execute THEN
      RAISE EXCEPTION 'Function % must not grant EXECUTE to PUBLIC', v_function;
    END IF;
    IF has_function_privilege('anon', v_function, 'EXECUTE') THEN
      RAISE EXCEPTION 'Function % must not be executable by anon', v_function;
    END IF;
    IF NOT has_function_privilege('authenticated', v_function, 'EXECUTE') THEN
      RAISE EXCEPTION 'Function % must remain executable by authenticated', v_function;
    END IF;
  END LOOP;

  SELECT pg_get_functiondef(
    'security_internal.current_user_has_permission(text)'::regprocedure
  ) INTO v_definition;
  IF position('superuser' IN v_definition) = 0
     OR position('admin' IN v_definition) = 0
     OR position('current_user_has_any_role' IN v_definition) = 0
     OR position('user_permission_overrides' IN v_definition) = 0
     OR position('role_permissions' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Permission helper is missing administrator bypass or ordinary RBAC/override evaluation';
  END IF;

  SELECT pg_get_functiondef(
    'security_internal.user_has_facility_access(uuid)'::regprocedure
  ) INTO v_definition;
  IF position('superuser' IN v_definition) = 0
     OR position('admin' IN v_definition) = 0
     OR position('facility_memberships' IN v_definition) = 0
     OR position('status' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Private facility helper is missing administrator bypass or active-membership evaluation';
  END IF;

  SELECT pg_get_functiondef(
    'public.user_has_facility_access(uuid)'::regprocedure
  ) INTO v_definition;
  IF position('security_internal.user_has_facility_access' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Public facility helper must delegate to the private authoritative helper';
  END IF;

  SELECT pg_get_functiondef(
    'public.get_my_permissions()'::regprocedure
  ) INTO v_definition;
  IF position('app_permissions' IN v_definition) = 0
     OR position('superuser' IN v_definition) = 0
     OR position('admin' IN v_definition) = 0
     OR position('role_permissions' IN v_definition) = 0
     OR position('user_permission_overrides' IN v_definition) = 0
     OR position('NOT EXISTS' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Permission catalogue RPC is missing full administrator catalogue or ordinary override-denial precedence';
  END IF;

  -- Department-scoped grants must remain isolated from unscoped global access.
  SELECT pg_get_functiondef(
    'security_internal.current_user_has_permission(text)'::regprocedure
  ) INTO v_definition;
  IF position('department_permission_grants' IN v_definition) > 0 THEN
    RAISE EXCEPTION 'Department grants must not enter the global permission helper';
  END IF;

  SELECT pg_get_functiondef(
    'public.get_my_permissions()'::regprocedure
  ) INTO v_definition;
  IF position('department_permission_grants' IN v_definition) > 0 THEN
    RAISE EXCEPTION 'Department grants must not enter the global permission catalogue';
  END IF;

  -- Verify that the helper boundary remains authenticated-only.
  SELECT count(*) INTO v_count
  FROM unnest(v_expected) AS u(fn)
  WHERE has_function_privilege('authenticated', u.fn, 'EXECUTE')
    AND NOT has_function_privilege('anon', u.fn, 'EXECUTE');
  IF v_count <> cardinality(v_expected) THEN
    RAISE EXCEPTION 'Expected authenticated-only execution on all four permission helpers; found %', v_count;
  END IF;
END;
$test$;
