-- Behavioral test for department-scoped claim-case permissions.
-- Exercises global-denial precedence, department isolation, grant expiry and
-- authority revocation against actual RLS-protected rows in disposable PostgreSQL.
BEGIN;

DO $fixtures$
DECLARE
  v_admin uuid := '7a8b9c0d-1e2f-4a30-9234-300000000001';
  v_subject uuid := '7a8b9c0d-1e2f-4a30-9234-300000000002';
  v_supervisor_a uuid := '7a8b9c0d-1e2f-4a30-9234-300000000003';
  v_supervisor_b uuid := '7a8b9c0d-1e2f-4a30-9234-300000000004';
  v_supervisor_c uuid := '7a8b9c0d-1e2f-4a30-9234-300000000005';
  v_facility_a uuid;
  v_facility_b uuid;
  v_department_a uuid;
  v_department_b uuid;
  v_department_c uuid;
  v_insurer_a uuid;
  v_insurer_b uuid;
  v_authority_id uuid;
  v_grant_id uuid;
  v_case_a uuid;
  v_case_b uuid;
  v_case_c uuid;
BEGIN
  INSERT INTO auth.users (
    id,aud,role,email,encrypted_password,email_confirmed_at,
    raw_app_meta_data,raw_user_meta_data,created_at,updated_at
  ) VALUES
    (v_admin,'authenticated','authenticated','dept-case-admin@example.invalid','test-only-hash',now(),'{}','{"full_name":"Dept Case Admin"}',now(),now()),
    (v_subject,'authenticated','authenticated','dept-case-subject@example.invalid','test-only-hash',now(),'{}','{"full_name":"Dept Case Subject"}',now(),now()),
    (v_supervisor_a,'authenticated','authenticated','dept-case-supervisor-a@example.invalid','test-only-hash',now(),'{}','{"full_name":"Dept Case Supervisor A"}',now(),now()),
    (v_supervisor_b,'authenticated','authenticated','dept-case-supervisor-b@example.invalid','test-only-hash',now(),'{}','{"full_name":"Dept Case Supervisor B"}',now(),now()),
    (v_supervisor_c,'authenticated','authenticated','dept-case-supervisor-c@example.invalid','test-only-hash',now(),'{}','{"full_name":"Dept Case Supervisor C"}',now(),now())
  ON CONFLICT (id) DO NOTHING;

  UPDATE public.user_roles SET role='superuser'::public.app_role WHERE user_id=v_admin;
  UPDATE public.user_roles SET role='viewer'::public.app_role
   WHERE user_id IN (v_subject,v_supervisor_a,v_supervisor_b,v_supervisor_c);

  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id=v_admin AND role='superuser'::public.app_role) THEN
    RAISE EXCEPTION 'System superuser fixture was not created';
  END IF;

  PERFORM set_config('request.jwt.claim.sub',v_admin::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_admin,'role','authenticated')::text,true);

  SELECT created.facility_id INTO v_facility_a
    FROM public.create_facility_with_owner('DCASE-A','Department Case A','GH','Africa/Accra','GHS','DD/MM/YYYY') created;
  SELECT created.facility_id INTO v_facility_b
    FROM public.create_facility_with_owner('DCASE-B','Department Case B','GH','Africa/Accra','GHS','DD/MM/YYYY') created;

  PERFORM * FROM public.add_facility_member_by_email(v_facility_a,'dept-case-subject@example.invalid','viewer');
  PERFORM * FROM public.add_facility_member_by_email(v_facility_a,'dept-case-supervisor-a@example.invalid','viewer');
  PERFORM * FROM public.add_facility_member_by_email(v_facility_a,'dept-case-supervisor-b@example.invalid','viewer');
  PERFORM * FROM public.add_facility_member_by_email(v_facility_b,'dept-case-supervisor-c@example.invalid','viewer');

  v_department_a := public.create_facility_department(v_facility_a,'claims-a','Claims A','Department claim-case behavior fixture');
  v_department_b := public.create_facility_department(v_facility_a,'accounts-b','Accounts B','Department claim-case behavior fixture');
  v_department_c := public.create_facility_department(v_facility_b,'claims-c','Claims C','Department claim-case behavior fixture');

  PERFORM public.set_department_member(v_department_a,v_subject,true,false,'Department claim-case behavior fixture');
  PERFORM public.set_department_member(v_department_a,v_supervisor_a,true,true,'Department claim-case behavior fixture');
  PERFORM public.set_department_member(v_department_b,v_supervisor_b,true,true,'Department claim-case behavior fixture');
  PERFORM public.set_department_member(v_department_c,v_supervisor_c,true,true,'Department claim-case behavior fixture');

  -- The supervisor receives the global permission through a schema-adaptive
  -- explicit allow; the recipient remains a viewer with no global claims.read.
  DECLARE
    v_override_column text;
  BEGIN
    SELECT CASE
      WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='allowed') THEN 'allowed'
      WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='granted') THEN 'granted'
      ELSE NULL
    END INTO v_override_column;
    IF v_override_column IS NULL THEN
      RAISE EXCEPTION 'Unsupported user_permission_overrides schema in behavior test';
    END IF;
    EXECUTE format(
      'INSERT INTO public.user_permission_overrides(user_id,permission_key,%I) VALUES ($1,$2,$3) ON CONFLICT(user_id,permission_key) DO UPDATE SET %I=EXCLUDED.%I',
      v_override_column,v_override_column,v_override_column
    ) USING v_supervisor_a,'claims.read',true;
  END;

  PERFORM public.set_department_delegable_permission('claims.read',true,'Enable scoped claim-case read for behavior test');
  v_authority_id := public.set_department_permission_delegation_authority(
    v_department_a,v_supervisor_a,'claims.read',now()+interval '30 days',
    'Authorize Claims A supervisor to delegate claim-case read'
  );

  INSERT INTO public.insurance_companies(company_name,facility_id)
  VALUES('Department Case Insurer A',v_facility_a) RETURNING id INTO v_insurer_a;
  INSERT INTO public.insurance_companies(company_name,facility_id)
  VALUES('Department Case Insurer B',v_facility_b) RETURNING id INTO v_insurer_b;

  SELECT c.case_id INTO v_case_a
    FROM public.create_individual_claim_case(v_facility_a,v_department_a,v_insurer_a,'Department A Patient',DATE '2026-12-01',100);
  SELECT c.case_id INTO v_case_b
    FROM public.create_individual_claim_case(v_facility_a,v_department_b,v_insurer_a,'Department B Patient',DATE '2026-12-02',200);
  SELECT c.case_id INTO v_case_c
    FROM public.create_individual_claim_case(v_facility_b,v_department_c,v_insurer_b,'Facility B Patient',DATE '2026-12-03',300);

  PERFORM set_config('request.jwt.claim.sub',v_supervisor_a::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_supervisor_a,'role','authenticated')::text,true);
  v_grant_id := public.grant_department_permission(
    v_department_a,v_subject,'claims.read',now()+interval '7 days',
    'Grant scoped claim-case read to Claims A member'
  );

  IF v_facility_a IS NULL OR v_facility_b IS NULL OR v_department_a IS NULL
     OR v_department_b IS NULL OR v_department_c IS NULL OR v_case_a IS NULL
     OR v_case_b IS NULL OR v_case_c IS NULL OR v_authority_id IS NULL OR v_grant_id IS NULL THEN
    RAISE EXCEPTION 'Department claim-case behavior fixtures were incomplete';
  END IF;

  PERFORM set_config('test.department_case_admin',v_admin::text,true);
  PERFORM set_config('test.department_case_facility_a',v_facility_a::text,true);
  PERFORM set_config('test.department_case_department_a',v_department_a::text,true);
  PERFORM set_config('test.department_case_subject',v_subject::text,true);
  PERFORM set_config('test.department_case_authority',v_authority_id::text,true);
  PERFORM set_config('test.department_case_grant',v_grant_id::text,true);
  PERFORM set_config('test.department_case_a',v_case_a::text,true);
  PERFORM set_config('test.department_case_b',v_case_b::text,true);
  PERFORM set_config('test.department_case_c',v_case_c::text,true);
END;
$fixtures$;

-- An explicit global denial must win over an otherwise valid department grant.
DO $deny$
DECLARE
  v_subject uuid := current_setting('test.department_case_subject')::uuid;
  v_override_column text;
BEGIN
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='allowed') THEN 'allowed'
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='granted') THEN 'granted'
    ELSE NULL
  END INTO v_override_column;
  IF v_override_column IS NULL THEN
    RAISE EXCEPTION 'Unsupported user_permission_overrides schema in explicit-denial test';
  END IF;
  EXECUTE format(
    'INSERT INTO public.user_permission_overrides(user_id,permission_key,%I) VALUES ($1,$2,$3) ON CONFLICT(user_id,permission_key) DO UPDATE SET %I=EXCLUDED.%I',
    v_override_column,v_override_column,v_override_column
  ) USING v_subject,'claims.read',false;
END;
$deny$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_subject'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_subject'),'role','authenticated')::text,true);

DO $explicit_denial$
DECLARE
  v_count integer;
BEGIN
  IF security_internal.has_department_permission(
    (SELECT auth.uid()),
    current_setting('test.department_case_facility_a')::uuid,
    current_setting('test.department_case_department_a')::uuid,
    'claims.read'
  ) THEN
    RAISE EXCEPTION 'A department grant must not override an explicit global permission denial';
  END IF;
  SELECT count(*) INTO v_count FROM public.claim_cases;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Explicit global denial leaked % claim cases through RLS',v_count;
  END IF;
  SELECT count(*) INTO v_count FROM public.get_my_department_permissions() WHERE permission_key='claims.read';
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Department permission RPC exposed a grant despite explicit global denial';
  END IF;
END;
$explicit_denial$;

RESET ROLE;

-- Remove the explicit denial and verify only the granted department's rows are visible.
DELETE FROM public.user_permission_overrides
 WHERE user_id=current_setting('test.department_case_subject')::uuid
   AND permission_key='claims.read';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_subject'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_subject'),'role','authenticated')::text,true);

DO $scoped_visibility$
DECLARE
  v_count integer;
  v_case_id uuid;
  v_department_id uuid;
BEGIN
  SELECT count(*) INTO v_count FROM public.claim_cases;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'A department-only reader must see exactly its own department case; saw %',v_count;
  END IF;
  SELECT id,department_id INTO v_case_id,v_department_id FROM public.claim_cases;
  IF v_case_id <> current_setting('test.department_case_a')::uuid THEN
    RAISE EXCEPTION 'Department-only reader saw a case outside the delegated department';
  END IF;

  SELECT count(*) INTO v_count FROM public.claim_case_events;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'A department-only reader must see only the matching case event; saw %',v_count;
  END IF;

  IF EXISTS (SELECT 1 FROM public.get_my_permissions() WHERE permission_key='claims.read') THEN
    RAISE EXCEPTION 'Department-scoped grants must not be added to the global permission list';
  END IF;
  SELECT count(*) INTO v_count
    FROM public.get_my_department_permissions()
   WHERE permission_key='claims.read'
     AND department_id=v_department_id;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'The scoped permission RPC must expose only the valid matching department grant';
  END IF;
END;
$scoped_visibility$;

RESET ROLE;

-- Grant expiry must immediately remove both the scoped permission snapshot and RLS visibility.
UPDATE public.department_permission_grants
   SET expires_at=now()-interval '1 second'
 WHERE id=current_setting('test.department_case_grant')::uuid;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_subject'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_subject'),'role','authenticated')::text,true);

DO $expiry$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count FROM public.claim_cases;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Expired department grant still exposes % claim cases',v_count;
  END IF;
  SELECT count(*) INTO v_count FROM public.get_my_department_permissions() WHERE permission_key='claims.read';
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Expired department grant remains in scoped permission results';
  END IF;
END;
$expiry$;

RESET ROLE;

-- Restore the grant window, then revoke its authority. Dependent grants must
-- become unusable immediately, even if a grant row were otherwise unexpired.
UPDATE public.department_permission_grants
   SET expires_at=now()+interval '7 days'
 WHERE id=current_setting('test.department_case_grant')::uuid;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_admin'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_admin'),'role','authenticated')::text,true);
SELECT public.revoke_department_permission_delegation_authority(
  current_setting('test.department_case_authority')::uuid,
  'Revoke authority in department claim-case behavior test'
);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_subject'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_subject'),'role','authenticated')::text,true);

DO $revoked_authority$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count FROM public.claim_cases;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Revoked supervisor authority still exposes % claim cases',v_count;
  END IF;
  SELECT count(*) INTO v_count FROM public.get_my_department_permissions() WHERE permission_key='claims.read';
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Grant remained effective after its supervisor authority was revoked';
  END IF;
END;
$revoked_authority$;

ROLLBACK;
