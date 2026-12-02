-- SECURITY DEFINER functions must not rely on a mutable public search_path.
-- Run with: supabase test db

DO $search_path_contract$
DECLARE
  v_name text;
  v_oid oid;
  v_names text[] := ARRAY[
    'public.audit_trigger_fn()',
    'public.handle_new_user()',
    'public.has_role(uuid,public.app_role)',
    'security_internal.set_preauth_request_number()'
  ];
BEGIN
  FOREACH v_name IN ARRAY v_names LOOP
    v_oid := to_regprocedure(v_name);
    IF v_oid IS NULL THEN
      RAISE EXCEPTION 'Expected SECURITY DEFINER function is missing: %', v_name;
    END IF;

    IF NOT (SELECT prosecdef FROM pg_proc WHERE oid=v_oid) THEN
      RAISE EXCEPTION 'Expected SECURITY DEFINER function changed mode: %', v_name;
    END IF;

    IF NOT (SELECT coalesce(proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']
            FROM pg_proc WHERE oid=v_oid) THEN
      RAISE EXCEPTION 'SECURITY DEFINER function must pin an empty search_path: %', v_name;
    END IF;
  END LOOP;
END;
$search_path_contract$;
