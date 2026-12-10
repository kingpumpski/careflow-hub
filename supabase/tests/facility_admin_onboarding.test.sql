-- Run with: supabase test db
-- Read-only assertions for the facility onboarding security boundary.
DO $test$
DECLARE
  v_create_signature text := 'public.create_facility_with_owner(text,text,text,text,text,text)';
  v_add_signature text := 'public.add_facility_member_by_email(uuid,text,text)';
  v_suspend_signature text := 'public.deactivate_facility_member(uuid,text)';
  v_create_helper text := 'security_internal.create_facility_with_owner(text,text,text,text,text,text)';
  v_add_helper text := 'security_internal.add_facility_member_by_email(uuid,text,text)';
  v_suspend_helper text := 'security_internal.deactivate_facility_member_unlocked(uuid,text)';
  v_suspend_lock_wrapper text := 'security_internal.deactivate_facility_member(uuid,text)';
BEGIN
  IF has_table_privilege('authenticated', 'public.facilities', 'INSERT')
     OR has_table_privilege('authenticated', 'public.facilities', 'UPDATE')
     OR has_table_privilege('authenticated', 'public.facility_memberships', 'INSERT')
     OR has_table_privilege('authenticated', 'public.facility_memberships', 'UPDATE')
     OR has_table_privilege('authenticated', 'public.facility_memberships', 'DELETE') THEN
    RAISE EXCEPTION 'Authenticated users must not write facility tables directly';
  END IF;

  IF has_function_privilege('anon', v_create_signature, 'EXECUTE')
     OR has_function_privilege('anon', v_add_signature, 'EXECUTE')
     OR has_function_privilege('anon', v_suspend_signature, 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous execution of facility administration RPCs must be revoked';
  END IF;
  IF NOT has_function_privilege('authenticated', v_create_signature, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', v_add_signature, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', v_suspend_signature, 'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated facility administration RPC execution is not granted';
  END IF;

  IF has_function_privilege('anon', v_create_helper, 'EXECUTE')
     OR has_function_privilege('anon', v_add_helper, 'EXECUTE')
     OR has_function_privilege('anon', v_suspend_helper, 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous execution of private facility helpers must remain revoked';
  END IF;
  IF has_function_privilege('authenticated', v_create_helper, 'EXECUTE')
     OR has_function_privilege('authenticated', v_add_helper, 'EXECUTE')
     OR has_function_privilege('authenticated', v_suspend_helper, 'EXECUTE') THEN
    RAISE EXCEPTION 'Private facility mutation helpers must not be directly executable by authenticated users';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid IN (v_create_helper::regprocedure, v_add_helper::regprocedure, v_suspend_helper::regprocedure)
      AND (NOT p.prosecdef OR NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[])
  ) THEN
    RAISE EXCEPTION 'Private facility helpers must be SECURITY DEFINER with an empty search_path';
  END IF;
  IF EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid IN (v_create_signature::regprocedure, v_add_signature::regprocedure, v_suspend_signature::regprocedure)
      AND (NOT p.prosecdef OR NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[])
  ) THEN
    RAISE EXCEPTION 'Public facility wrappers must be SECURITY DEFINER with an empty search_path';
  END IF;

  IF position('current_user_has_any_role' in pg_get_functiondef(v_create_signature::regprocedure)) = 0
     OR position('superuser' in pg_get_functiondef(v_create_signature::regprocedure)) = 0
     OR position('current_user_has_any_role' in pg_get_functiondef(v_add_signature::regprocedure)) = 0
     OR position('superuser' in pg_get_functiondef(v_add_signature::regprocedure)) = 0
     OR position('current_user_has_any_role' in pg_get_functiondef(v_suspend_signature::regprocedure)) = 0
     OR position('superuser' in pg_get_functiondef(v_suspend_signature::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'Public facility administration wrappers must enforce the superuser-only control-plane boundary';
  END IF;

  IF position('security_internal.create_facility_with_owner' in pg_get_functiondef(v_create_signature::regprocedure)) = 0
     OR position('security_internal.add_facility_member_by_email' in pg_get_functiondef(v_add_signature::regprocedure)) = 0
     OR position('security_internal.deactivate_facility_member' in pg_get_functiondef(v_suspend_signature::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'Public facility wrappers must delegate to the guarded private mutation helpers';
  END IF;


  IF has_function_privilege('anon', v_suspend_lock_wrapper, 'EXECUTE')
     OR has_function_privilege('authenticated', v_suspend_lock_wrapper, 'EXECUTE') THEN
    RAISE EXCEPTION 'The locked private facility suspension entry point must remain non-client-executable';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = v_suspend_lock_wrapper::regprocedure
      AND p.prosecdef
      AND coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
      AND position('lock_department_permission_lifecycle' in pg_get_functiondef(p.oid)) > 0
      AND position('deactivate_facility_member_unlocked' in pg_get_functiondef(p.oid)) >
          position('lock_department_permission_lifecycle' in pg_get_functiondef(p.oid))
  ) THEN
    RAISE EXCEPTION 'Facility suspension wrapper must acquire the department lifecycle mutex before the preserved row-locking helper';
  END IF;

  IF position('current_user_has_any_role' in pg_get_functiondef(v_create_helper::regprocedure)) = 0
     OR position('settings.manage' in pg_get_functiondef(v_create_helper::regprocedure)) = 0
     OR position('current_user_has_any_role' in pg_get_functiondef(v_add_helper::regprocedure)) = 0
     OR position('settings.manage' in pg_get_functiondef(v_add_helper::regprocedure)) = 0
     OR position('users.manage' in pg_get_functiondef(v_add_helper::regprocedure)) = 0
     OR position('current_user_has_any_role' in pg_get_functiondef(v_suspend_helper::regprocedure)) = 0
     OR position('settings.manage' in pg_get_functiondef(v_suspend_helper::regprocedure)) = 0
     OR position('users.manage' in pg_get_functiondef(v_suspend_helper::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'Private facility helpers must retain their role and permission checks';
  END IF;

  IF position('audit_logs' in pg_get_functiondef(v_create_helper::regprocedure)) = 0
     OR position('audit_logs' in pg_get_functiondef(v_add_helper::regprocedure)) = 0
     OR position('audit_logs' in pg_get_functiondef(v_suspend_helper::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'Facility creation and membership mutations must emit audit events';
  END IF;

  IF position('A facility must retain at least one active owner' in pg_get_functiondef(v_add_helper::regprocedure)) = 0
     OR position('A facility must retain at least one active owner' in pg_get_functiondef(v_suspend_helper::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'Facility membership operations must prevent removal or demotion of the last active owner';
  END IF;

  IF position('FOR UPDATE' in pg_get_functiondef(v_add_helper::regprocedure)) = 0
     OR position('FOR UPDATE' in pg_get_functiondef(v_suspend_helper::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'Facility membership mutations must serialize per-facility owner checks';
  END IF;
END;
$test$;
