-- Department-scoped member directory contract.
DO $test$
DECLARE
  v_function regprocedure;
  v_config text[];
  v_definer boolean;
  v_definition text;
BEGIN
  FOREACH v_function IN ARRAY ARRAY[
    'security_internal.get_facility_member_directory(uuid)'::regprocedure,
    'security_internal.get_department_member_directory(uuid)'::regprocedure
  ] LOOP
    SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
      INTO v_definer, v_config, v_definition
    FROM pg_catalog.pg_proc p WHERE p.oid = v_function;
    IF v_definer IS DISTINCT FROM true
       OR NOT coalesce(v_config @> ARRAY['search_path=""'], false)
       OR position('auth.uid()' IN v_definition) = 0
       OR position('public.profiles' IN v_definition) = 0 THEN
      RAISE EXCEPTION 'Internal directory function % lacks fixed-search-path or caller authorization safeguards', v_function;
    END IF;
    IF has_function_privilege('anon', v_function, 'EXECUTE')
       OR NOT has_function_privilege('authenticated', v_function, 'EXECUTE') THEN
      RAISE EXCEPTION 'Internal directory function % must be authenticated-only for SECURITY INVOKER wrappers', v_function;
    END IF;
  END LOOP;

  FOREACH v_function IN ARRAY ARRAY[
    'public.get_facility_member_directory(uuid)'::regprocedure,
    'public.get_department_member_directory(uuid)'::regprocedure
  ] LOOP
    SELECT p.prosecdef, p.proconfig INTO v_definer, v_config
    FROM pg_catalog.pg_proc p WHERE p.oid = v_function;
    IF v_definer IS DISTINCT FROM false
       OR NOT coalesce(v_config @> ARRAY['search_path=""'], false)
       OR NOT has_function_privilege('authenticated', v_function, 'EXECUTE')
       OR has_function_privilege('anon', v_function, 'EXECUTE') THEN
      RAISE EXCEPTION 'Public directory wrapper % must be SECURITY INVOKER, fixed-search-path and authenticated-only', v_function;
    END IF;
  END LOOP;

  SELECT pg_get_functiondef('security_internal.get_facility_member_directory(uuid)'::regprocedure)
    INTO v_definition;
  IF position('current_user_has_any_role' IN v_definition) = 0
     OR position('superuser' IN v_definition) = 0
     OR position('fm.status = ''active''' IN v_definition) = 0
     OR position('p_facility_id' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Facility directory must be restricted to active members and system superusers';
  END IF;

  SELECT pg_get_functiondef('security_internal.get_department_member_directory(uuid)'::regprocedure)
    INTO v_definition;
  IF position('is_supervisor = true' IN v_definition) = 0
     OR position('actor_dm.department_id = p_department_id' IN v_definition) = 0
     OR position('actor_fm.status = ''active''' IN v_definition) = 0
     OR position('dm.department_id = p_department_id' IN v_definition) = 0
     OR position('public.facilities' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Department directory must enforce active supervisor and exact department/facility scope';
  END IF;
END;
$test$;
