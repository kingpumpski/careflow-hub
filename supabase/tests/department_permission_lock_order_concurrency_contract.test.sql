-- Lock-order and concurrency contract for department permission lifecycle writes.
DO $test$
DECLARE
  v_def text;
  v_cfg text[];
  v_secdef boolean;
  v_name text;
  v_signature text;
  v_wrapper regprocedure;
  v_unlocked regprocedure;
  v_wrappers text[] := ARRAY[
    'set_department_member(uuid,uuid,boolean,boolean,text)',
    'set_department_delegable_permission(text,boolean,text)',
    'set_department_permission_delegation_authority(uuid,uuid,text,timestamptz,text)',
    'revoke_department_permission_delegation_authority(uuid,text)',
    'grant_department_permission(uuid,uuid,text,timestamptz,text)',
    'revoke_department_permission_grant(uuid,text)',
    'set_facility_department_active(uuid,boolean,text)'
  ];
  v_unlocked_names text[] := ARRAY[
    'set_department_member_unlocked',
    'set_department_delegable_permission_unlocked',
    'set_department_permission_delegation_authority_unlocked',
    'revoke_department_permission_delegation_authority_unlocked',
    'grant_department_permission_unlocked',
    'revoke_department_permission_grant_unlocked',
    'set_facility_department_active_unlocked'
  ];
  i integer;
  v_trigger_count integer;
BEGIN
  SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
    INTO v_secdef, v_cfg, v_def
  FROM pg_catalog.pg_proc p
  WHERE p.oid = 'security_internal.lock_department_permission_lifecycle()'::regprocedure;

  IF v_secdef IS DISTINCT FROM true
     OR NOT coalesce(v_cfg @> ARRAY['search_path=""'], false)
     OR position('pg_advisory_xact_lock(1413696847, 1)' IN v_def) = 0
     OR has_function_privilege('anon','security_internal.lock_department_permission_lifecycle()','EXECUTE')
     OR has_function_privilege('authenticated','security_internal.lock_department_permission_lifecycle()','EXECUTE')
     OR EXISTS (
       SELECT 1
       FROM pg_catalog.pg_proc p
       CROSS JOIN LATERAL pg_catalog.aclexplode(
         coalesce(p.proacl, pg_catalog.acldefault('f', p.proowner))
       ) acl
       WHERE p.oid='security_internal.lock_department_permission_lifecycle()'::regprocedure
         AND acl.grantee=0 AND acl.privilege_type='EXECUTE'
     ) THEN
    RAISE EXCEPTION 'Lifecycle mutex must be SECURITY DEFINER, pinned, transaction-scoped and non-client-executable';
  END IF;

  FOR i IN 1..array_length(v_wrappers,1) LOOP
    v_signature := v_wrappers[i];
    v_wrapper := to_regprocedure('security_internal.' || v_signature);
    IF v_wrapper IS NULL THEN
      RAISE EXCEPTION 'Lifecycle wrapper % is missing', v_signature;
    END IF;
    SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
      INTO v_secdef, v_cfg, v_def
    FROM pg_catalog.pg_proc p WHERE p.oid = v_wrapper;
    IF v_secdef IS DISTINCT FROM true
       OR NOT coalesce(v_cfg @> ARRAY['search_path=""'], false)
       OR position('lock_department_permission_lifecycle' IN v_def) = 0
       OR position('unlocked' IN v_def) = 0
       OR has_function_privilege('anon',v_wrapper,'EXECUTE')
       OR NOT has_function_privilege('authenticated',v_wrapper,'EXECUTE') THEN
      RAISE EXCEPTION 'Lifecycle wrapper % must acquire mutex before invoking protected implementation and remain authenticated-only', v_signature;
    END IF;

    IF position('lock_department_permission_lifecycle' IN v_def)
       > position('unlocked' IN v_def) THEN
      RAISE EXCEPTION 'Lifecycle wrapper % invokes implementation before acquiring mutex', v_signature;
    END IF;
  END LOOP;

  FOREACH v_name IN ARRAY v_unlocked_names LOOP
    SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
      INTO v_secdef, v_cfg, v_def
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname='security_internal' AND p.proname=v_name;
    IF v_secdef IS DISTINCT FROM true
       OR NOT coalesce(v_cfg @> ARRAY['search_path=""'], false)
       OR has_function_privilege('anon',to_regprocedure('security_internal.' || v_name || CASE v_name
          WHEN 'set_department_member_unlocked' THEN '(uuid,uuid,boolean,boolean,text)'
          WHEN 'set_department_delegable_permission_unlocked' THEN '(text,boolean,text)'
          WHEN 'set_department_permission_delegation_authority_unlocked' THEN '(uuid,uuid,text,timestamptz,text)'
          WHEN 'revoke_department_permission_delegation_authority_unlocked' THEN '(uuid,text)'
          WHEN 'grant_department_permission_unlocked' THEN '(uuid,uuid,text,timestamptz,text)'
          WHEN 'revoke_department_permission_grant_unlocked' THEN '(uuid,text)'
          ELSE '(uuid,boolean,text)' END),'EXECUTE')
       OR has_function_privilege('authenticated',to_regprocedure('security_internal.' || v_name || CASE v_name
          WHEN 'set_department_member_unlocked' THEN '(uuid,uuid,boolean,boolean,text)'
          WHEN 'set_department_delegable_permission_unlocked' THEN '(text,boolean,text)'
          WHEN 'set_department_permission_delegation_authority_unlocked' THEN '(uuid,uuid,text,timestamptz,text)'
          WHEN 'revoke_department_permission_delegation_authority_unlocked' THEN '(uuid,text)'
          WHEN 'grant_department_permission_unlocked' THEN '(uuid,uuid,text,timestamptz,text)'
          WHEN 'revoke_department_permission_grant_unlocked' THEN '(uuid,text)'
          ELSE '(uuid,boolean,text)' END),'EXECUTE') THEN
      RAISE EXCEPTION 'Renamed implementation % must remain private, SECURITY DEFINER and pinned', v_name;
    END IF;
  END LOOP;


  -- The facility-admin suspension helper is not an authenticated internal
  -- entry point; its public superuser-only wrapper is SECURITY DEFINER. It must
  -- still acquire the lifecycle mutex before the preserved row-locking body.
  v_wrapper := 'security_internal.deactivate_facility_member(uuid,text)'::regprocedure;
  SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
    INTO v_secdef, v_cfg, v_def
  FROM pg_catalog.pg_proc p WHERE p.oid=v_wrapper;
  IF v_secdef IS DISTINCT FROM true
     OR NOT coalesce(v_cfg @> ARRAY['search_path=""'], false)
     OR position('lock_department_permission_lifecycle' IN v_def)=0
     OR position('deactivate_facility_member_unlocked' IN v_def)=0
     OR position('lock_department_permission_lifecycle' IN v_def)
        > position('deactivate_facility_member_unlocked' IN v_def)
     OR has_function_privilege('anon',v_wrapper,'EXECUTE')
     OR has_function_privilege('authenticated',v_wrapper,'EXECUTE') THEN
    RAISE EXCEPTION 'Facility suspension helper must acquire lifecycle mutex first and remain private to the superuser-only public wrapper';
  END IF;


  SELECT p.prosecdef, p.proconfig
    INTO v_secdef, v_cfg
  FROM pg_catalog.pg_proc p
  WHERE p.oid='security_internal.deactivate_facility_member_unlocked(uuid,text)'::regprocedure;
  IF v_secdef IS DISTINCT FROM true
     OR NOT coalesce(v_cfg @> ARRAY['search_path=""'], false)
     OR has_function_privilege('anon','security_internal.deactivate_facility_member_unlocked(uuid,text)','EXECUTE')
     OR has_function_privilege('authenticated','security_internal.deactivate_facility_member_unlocked(uuid,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Original facility suspension implementation must remain pinned and non-client-executable';
  END IF;

  SELECT count(*) INTO v_trigger_count
  FROM pg_catalog.pg_trigger t
  WHERE t.tgrelid='public.facility_memberships'::regclass
    AND t.tgname='lock_department_lifecycle_before_facility_membership_status'
    AND NOT t.tgisinternal
    AND t.tgtype & 2 = 2 -- BEFORE
    AND t.tgtype & 1 = 0 -- STATEMENT
    AND t.tgfoid='security_internal.lock_department_lifecycle_before_facility_membership_status()'::regprocedure;
  IF v_trigger_count <> 1 THEN
    RAISE EXCEPTION 'Facility-membership status writes must acquire the lifecycle mutex in a BEFORE STATEMENT trigger';
  END IF;

  SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
    INTO v_secdef, v_cfg, v_def
  FROM pg_catalog.pg_proc p
  WHERE p.oid='security_internal.lock_department_lifecycle_before_facility_membership_status()'::regprocedure;
  IF v_secdef IS DISTINCT FROM true
     OR NOT coalesce(v_cfg @> ARRAY['search_path=""'], false)
     OR position('lock_department_permission_lifecycle' IN v_def)=0 THEN
    RAISE EXCEPTION 'Facility-membership pre-lock trigger must use the same pinned security-definer mutex';
  END IF;
END;
$test$;
