-- Run with: supabase test db
-- This test is read-only and verifies the installed claim-case schema contract.
DO $test$
DECLARE
  v_create_signature text := 'public.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)';
  v_transition_signature text := 'public.transition_individual_claim_case(uuid,text,text,numeric,numeric,text)';
  v_from text;
  v_to text;
  v_expected text[];
  v_statuses text[] := ARRAY[
    'draft','verified','submitted','acknowledged','under_review','queried',
    'approved','partially_approved','rejected','appealed','partially_paid',
    'paid','reconciled','closed'
  ];
BEGIN
  IF to_regclass('public.claim_cases') IS NULL OR to_regclass('public.claim_case_events') IS NULL THEN
    RAISE EXCEPTION 'Individual claim case tables are missing';
  END IF;

  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.claim_cases'::regclass) THEN
    RAISE EXCEPTION 'RLS is not enabled on claim_cases';
  END IF;
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.claim_case_events'::regclass) THEN
    RAISE EXCEPTION 'RLS is not enabled on claim_case_events';
  END IF;

  IF NOT has_table_privilege('authenticated', 'public.claim_cases', 'SELECT')
     OR NOT has_table_privilege('authenticated', 'public.claim_case_events', 'SELECT') THEN
    RAISE EXCEPTION 'Authenticated read access is not granted';
  END IF;
  IF has_table_privilege('authenticated', 'public.claim_cases', 'INSERT')
     OR has_table_privilege('authenticated', 'public.claim_cases', 'UPDATE')
     OR has_table_privilege('authenticated', 'public.claim_cases', 'DELETE')
     OR has_table_privilege('authenticated', 'public.claim_case_events', 'INSERT')
     OR has_table_privilege('authenticated', 'public.claim_case_events', 'UPDATE')
     OR has_table_privilege('authenticated', 'public.claim_case_events', 'DELETE') THEN
    RAISE EXCEPTION 'Direct authenticated writes must remain revoked';
  END IF;

  IF has_function_privilege('anon', v_create_signature, 'EXECUTE')
     OR has_function_privilege('anon', v_transition_signature, 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous execution of claim-case RPCs must remain revoked';
  END IF;
  IF NOT has_function_privilege('authenticated', v_create_signature, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', v_transition_signature, 'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated claim-case RPC execution is not granted';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'claim_cases'
      AND policyname = 'claim_cases_select_facility_permission'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'claim_case_events'
      AND policyname = 'claim_case_events_select_facility_permission'
  ) THEN
    RAISE EXCEPTION 'Facility-scoped read policies are missing';
  END IF;

  IF has_function_privilege('anon', 'security_internal.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)', 'EXECUTE')
     OR has_function_privilege('anon', 'security_internal.transition_individual_claim_case(uuid,text,text,numeric,numeric,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous execution of private claim-case helpers must remain revoked';
  END IF;

  IF NOT has_function_privilege('authenticated', 'security_internal.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated', 'security_internal.transition_individual_claim_case(uuid,text,text,numeric,numeric,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated execution of private claim-case helpers is not granted';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid IN (
      'security_internal.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)'::regprocedure,
      'security_internal.transition_individual_claim_case(uuid,text,text,numeric,numeric,text)'::regprocedure
    )
    AND (NOT p.prosecdef OR NOT coalesce(array_to_string(p.proconfig, ','), '') LIKE '%search_path=%')
  ) THEN
    RAISE EXCEPTION 'Private claim-case helpers must be SECURITY DEFINER with a pinned search_path';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid IN (
      'public.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)'::regprocedure,
      'public.transition_individual_claim_case(uuid,text,text,numeric,numeric,text)'::regprocedure
    )
    AND p.prosecdef
  ) THEN
    RAISE EXCEPTION 'Exposed claim-case RPC wrappers must remain SECURITY INVOKER';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid = 'public.claim_case_events'::regclass
      AND tgname = 'claim_case_events_immutable'
      AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'Immutable claim-case event trigger is missing';
  END IF;

  IF position('v_currency !~ ''^[A-Z]{3}$''' IN pg_get_functiondef(
    'security_internal.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)'::regprocedure
  )) = 0 THEN
    RAISE EXCEPTION 'Claim-case RPC must validate currency as three uppercase ISO letters';
  END IF;

  IF NOT security_internal.claim_case_transition_allowed('draft', 'verified')
     OR NOT security_internal.claim_case_transition_allowed('paid', 'closed')
     OR security_internal.claim_case_transition_allowed('draft', 'paid')
     OR security_internal.claim_case_transition_allowed('closed', 'draft') THEN
    RAISE EXCEPTION 'Claim lifecycle transition matrix failed its contract checks';
  END IF;

  -- Compare every source/target pair against the canonical transition matrix.
  -- This protects the database RPC from drifting away from the Claims UI.
  FOR v_from, v_expected IN
      SELECT matrix.from_status, matrix.allowed_targets
      FROM (VALUES
        ('draft', ARRAY['verified']::text[]),
        ('verified', ARRAY['submitted','draft']::text[]),
        ('submitted', ARRAY['acknowledged','under_review','queried','rejected']::text[]),
        ('acknowledged', ARRAY['under_review','queried','rejected']::text[]),
        ('under_review', ARRAY['queried','approved','partially_approved','rejected']::text[]),
        ('queried', ARRAY['verified','submitted','under_review','rejected']::text[]),
        ('approved', ARRAY['partially_paid','paid','reconciled']::text[]),
        ('partially_approved', ARRAY['partially_paid','paid','appealed','reconciled']::text[]),
        ('rejected', ARRAY['appealed','closed','submitted']::text[]),
        ('appealed', ARRAY['approved','partially_approved','rejected','closed']::text[]),
        ('partially_paid', ARRAY['paid','reconciled']::text[]),
        ('paid', ARRAY['reconciled','closed']::text[]),
        ('reconciled', ARRAY['closed']::text[]),
        ('closed', ARRAY[]::text[])
      ) AS matrix(from_status, allowed_targets)
    LOOP
      FOREACH v_to IN ARRAY v_statuses LOOP
        IF security_internal.claim_case_transition_allowed(v_from, v_to)
           IS DISTINCT FROM (v_to = ANY(v_expected)) THEN
          RAISE EXCEPTION 'Database claim transition matrix mismatch: % -> %', v_from, v_to;
        END IF;
      END LOOP;
  END LOOP;

  -- Department-scoped case ownership and authorization contract.
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'claim_cases'
      AND column_name = 'department_id' AND is_nullable = 'YES'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'claim_case_events'
      AND column_name = 'department_id' AND is_nullable = 'YES'
  ) THEN
    RAISE EXCEPTION 'Legacy-safe nullable department ownership columns are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.claim_case_events'::regclass
      AND conname = 'claim_case_events_parent_department_fk'
  ) THEN
    RAISE EXCEPTION 'Claim-case events are not constrained to their parent department';
  END IF;

  IF position('current_user_has_permission_in_department' IN pg_get_functiondef(
    'security_internal.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)'::regprocedure
  )) = 0 OR position('p_department_id' IN pg_get_functiondef(
    'security_internal.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)'::regprocedure
  )) = 0 THEN
    RAISE EXCEPTION 'Claim-case creation must require a department and accept its scoped permission';
  END IF;

  IF position('current_user_has_permission_in_department' IN pg_get_functiondef(
    'security_internal.transition_individual_claim_case(uuid,text,text,numeric,numeric,text)'::regprocedure
  )) = 0 THEN
    RAISE EXCEPTION 'Claim-case transitions must enforce the case department permission';
  END IF;

  IF position('current_user_has_permission_in_department' IN (
    SELECT qual FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'claim_cases'
      AND policyname = 'claim_cases_select_facility_permission'
  )) = 0 OR position('current_user_has_permission_in_department' IN (
    SELECT qual FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'claim_case_events'
      AND policyname = 'claim_case_events_select_facility_permission'
  )) = 0 THEN
    RAISE EXCEPTION 'Claim-case and event read policies must accept matching department permission';
  END IF;

  IF has_function_privilege('anon',
    'public.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)',
    'EXECUTE'
  ) OR NOT has_function_privilege('authenticated',
    'public.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)',
    'EXECUTE'
  ) THEN
    RAISE EXCEPTION 'Department-aware create RPC grants are incorrect';
  END IF;

  IF to_regprocedure('public.create_individual_claim_case(uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)') IS NOT NULL THEN
    RAISE EXCEPTION 'The unscoped legacy create RPC overload must be removed';
  END IF;

  IF position('auth.uid()' IN pg_get_functiondef(
    'security_internal.has_department_permission(uuid,uuid,uuid,text)'::regprocedure
  )) = 0
     OR position('department_permission_grants' IN pg_get_functiondef(
       'security_internal.has_department_permission(uuid,uuid,uuid,text)'::regprocedure
     )) = 0
     OR position('revoked_at' IN pg_get_functiondef(
       'security_internal.has_department_permission(uuid,uuid,uuid,text)'::regprocedure
     )) = 0
     OR position('expires_at' IN pg_get_functiondef(
       'security_internal.has_department_permission(uuid,uuid,uuid,text)'::regprocedure
     )) = 0
     OR position('department_user_has_explicit_denial' IN pg_get_functiondef(
       'security_internal.has_department_permission(uuid,uuid,uuid,text)'::regprocedure
     )) = 0 THEN
    RAISE EXCEPTION 'Department permission predicate must enforce caller, explicit denial, expiry and revocation';
  END IF;
END;
$test$;
