-- Security and contract checks for complete department permission grant history.

DO $test$
DECLARE
  v_definition text;
  v_result text;
  v_config text[];
  v_security_definer boolean;
  v_denied boolean := false;
  v_original_claim text := current_setting('request.jwt.claim.sub', true);
BEGIN
  SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid),
         pg_get_function_result(p.oid)
    INTO v_security_definer, v_config, v_definition, v_result
  FROM pg_catalog.pg_proc p
  WHERE p.oid = 'security_internal.get_department_permission_grant_history(uuid)'::regprocedure;

  IF v_security_definer IS DISTINCT FROM true
     OR NOT coalesce(v_config @> ARRAY['search_path=""'], false) THEN
    RAISE EXCEPTION 'Private grant history reader must be SECURITY DEFINER with an empty search_path';
  END IF;

  FOREACH v_definition IN ARRAY ARRAY[
    'auth.uid()',
    'superuser',
    'department_memberships',
    'dm.department_id = p_department_id',
    'dm.user_id = v_actor',
    'dm.active = true',
    'dm.is_supervisor = true',
    'fm.status = ''active''',
    'd.active = true',
    'f.active = true',
    'g.department_id = p_department_id',
    'g.authority_id',
    'g.granted_by',
    'g.reason',
    'g.revoked_by',
    'g.revoke_reason',
    'g.created_at',
    'g.expires_at',
    'g.revoked_at'
  ] LOOP
    IF position(v_definition IN (
      SELECT pg_get_functiondef(
        'security_internal.get_department_permission_grant_history(uuid)'::regprocedure
      )
    )) = 0 THEN
      RAISE EXCEPTION 'Grant history security/detail contract is missing: %', v_definition;
    END IF;
  END LOOP;

  IF position('authority_id' IN v_result) = 0
     OR position('granted_by' IN v_result) = 0
     OR position('reason' IN v_result) = 0
     OR position('revoked_by' IN v_result) = 0
     OR position('revoke_reason' IN v_result) = 0
     OR position('status' IN v_result) = 0 THEN
    RAISE EXCEPTION 'Grant history result omits required audit details';
  END IF;

  IF has_function_privilege(
       'anon',
       'security_internal.get_department_permission_grant_history(uuid)'::regprocedure,
       'EXECUTE'
     )
     OR NOT has_function_privilege(
       'authenticated',
       'security_internal.get_department_permission_grant_history(uuid)'::regprocedure,
       'EXECUTE'
     ) THEN
    RAISE EXCEPTION 'Private grant history helper ACL must be authenticated-only';
  END IF;

  SELECT p.prosecdef, p.proconfig
    INTO v_security_definer, v_config
  FROM pg_catalog.pg_proc p
  WHERE p.oid = 'public.get_department_permission_grant_history(uuid)'::regprocedure;

  IF v_security_definer IS DISTINCT FROM false
     OR NOT coalesce(v_config @> ARRAY['search_path=""'], false)
     OR has_function_privilege(
       'anon',
       'public.get_department_permission_grant_history(uuid)'::regprocedure,
       'EXECUTE'
     )
     OR NOT has_function_privilege(
       'authenticated',
       'public.get_department_permission_grant_history(uuid)'::regprocedure,
       'EXECUTE'
     ) THEN
    RAISE EXCEPTION 'Public grant history wrapper must be SECURITY INVOKER, fixed-path and authenticated-only';
  END IF;

  -- Unauthenticated calls must fail before any grant rows can be disclosed.
  PERFORM set_config('request.jwt.claim.sub', '', true);
  BEGIN
    PERFORM * FROM public.get_department_permission_grant_history(gen_random_uuid());
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  IF NOT v_denied THEN
    RAISE EXCEPTION 'Unauthenticated grant history request was not rejected';
  END IF;

  -- A random authenticated identity without department membership must fail.
  v_denied := false;
  PERFORM set_config('request.jwt.claim.sub', gen_random_uuid()::text, true);
  BEGIN
    PERFORM * FROM public.get_department_permission_grant_history(gen_random_uuid());
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  IF NOT v_denied THEN
    RAISE EXCEPTION 'Non-member grant history request was not rejected';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', coalesce(v_original_claim, ''), true);
END;
$test$;
