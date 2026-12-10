-- Behavioral test for department-scoped claim-case write permissions.
-- Exercises global-denial precedence, department isolation, grant expiry and
-- authority revocation against actual RPC-protected rows in disposable PostgreSQL.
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
  v_override_column text;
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

  -- The supervisor receives global claims.write; the recipient remains a
  -- viewer with global claims.read but no global claims.write.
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
  ) USING v_supervisor_a,'claims.write',true;

  PERFORM public.set_department_delegable_permission('claims.write',true,'Enable scoped claim-case write for behavior test');
  v_authority_id := public.set_department_permission_delegation_authority(
    v_department_a,v_supervisor_a,'claims.write',now()+interval '30 days',
    'Authorize Claims A supervisor to delegate claim-case write'
  );

  INSERT INTO public.insurance_companies(company_name,facility_id)
  VALUES('Department Case Insurer A',v_facility_a) RETURNING id INTO v_insurer_a;
  INSERT INTO public.insurance_companies(company_name,facility_id)
  VALUES('Department Case Insurer B',v_facility_b) RETURNING id INTO v_insurer_b;

  SELECT case_id INTO v_case_a
    FROM public.create_individual_claim_case(v_facility_a,v_department_a,v_insurer_a,'Department A Patient',DATE '2026-12-01',100);
  SELECT case_id INTO v_case_b
    FROM public.create_individual_claim_case(v_facility_a,v_department_b,v_insurer_a,'Department B Patient',DATE '2026-12-02',200);
  SELECT case_id INTO v_case_c
    FROM public.create_individual_claim_case(v_facility_b,v_department_c,v_insurer_b,'Facility B Patient',DATE '2026-12-03',300);

  PERFORM set_config('request.jwt.claim.sub',v_supervisor_a::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_supervisor_a,'role','authenticated')::text,true);
  v_grant_id := public.grant_department_permission(
    v_department_a,v_subject,'claims.write',now()+interval '7 days',
    'Grant scoped claim-case write to Claims A member'
  );

  IF v_facility_a IS NULL OR v_facility_b IS NULL OR v_department_a IS NULL
     OR v_department_b IS NULL OR v_department_c IS NULL OR v_case_a IS NULL
     OR v_case_b IS NULL OR v_case_c IS NULL OR v_authority_id IS NULL OR v_grant_id IS NULL THEN
    RAISE EXCEPTION 'Department claim-case behavior fixtures were incomplete';
  END IF;

  PERFORM set_config('test.department_case_admin',v_admin::text,true);
  PERFORM set_config('test.department_case_subject',v_subject::text,true);
  PERFORM set_config('test.department_case_authority',v_authority_id::text,true);
  PERFORM set_config('test.department_case_grant',v_grant_id::text,true);
  PERFORM set_config('test.department_case_a',v_case_a::text,true);
  PERFORM set_config('test.department_case_b',v_case_b::text,true);
  PERFORM set_config('test.department_case_c',v_case_c::text,true);
  PERFORM set_config('test.department_case_facility_a',v_facility_a::text,true);
  PERFORM set_config('test.department_case_facility_b',v_facility_b::text,true);
  PERFORM set_config('test.department_case_department_a',v_department_a::text,true);
  PERFORM set_config('test.department_case_department_b',v_department_b::text,true);
  PERFORM set_config('test.department_case_department_c',v_department_c::text,true);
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
  ) USING v_subject,'claims.write',false;
END;
$deny$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_subject'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_subject'),'role','authenticated')::text,true);

DO $explicit_denial$
DECLARE
  v_rejected boolean := false;
BEGIN
  IF security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_a')::uuid,
    current_setting('test.department_case_department_a')::uuid,
    'claims.write'
  ) THEN
    RAISE EXCEPTION 'Context resolver allowed a department grant despite an explicit global denial';
  END IF;
  IF security_internal.has_department_permission(
    (SELECT auth.uid()),
    current_setting('test.department_case_facility_a')::uuid,
    current_setting('test.department_case_department_a')::uuid,
    'claims.write'
  ) THEN
    RAISE EXCEPTION 'A department grant must not override an explicit global permission denial';
  END IF;
  IF EXISTS (SELECT 1 FROM public.get_my_department_permissions() WHERE permission_key='claims.write') THEN
    RAISE EXCEPTION 'Department permission RPC exposed a grant despite explicit global denial';
  END IF;
  BEGIN
    PERFORM * FROM public.transition_individual_claim_case(
      current_setting('test.department_case_a')::uuid,'verified','Explicit global denial test'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%Global or matching department-scoped claims.write permission is required%' THEN
      v_rejected := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Explicit global denial did not block a department-scoped write';
  END IF;
END;
$explicit_denial$;

RESET ROLE;

-- Remove the explicit denial and verify writes are allowed only in the granted department.
DELETE FROM public.user_permission_overrides
 WHERE user_id=current_setting('test.department_case_subject')::uuid
   AND permission_key='claims.write';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_subject'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_subject'),'role','authenticated')::text,true);

DO $scoped_visibility$
DECLARE
  v_count integer;
  v_rejected boolean;
  v_created_case uuid;
BEGIN
  IF security_internal.current_user_has_permission('claims.write') THEN
    RAISE EXCEPTION 'Department-only recipient unexpectedly has global claims.write';
  END IF;
  IF NOT security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_a')::uuid,
    current_setting('test.department_case_department_a')::uuid,
    'claims.write'
  ) THEN
    RAISE EXCEPTION 'Context resolver did not honor a valid Claims A department grant';
  END IF;
  IF security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_a')::uuid,
    (SELECT d.id FROM public.facility_departments d WHERE d.facility_id=current_setting('test.department_case_facility_a')::uuid AND d.code='accounts-b'),
    'claims.write'
  ) THEN
    RAISE EXCEPTION 'Claims A grant leaked into another department in the same facility';
  END IF;
  IF security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_b')::uuid,
    current_setting('test.department_case_department_a')::uuid,
    'claims.write'
  ) THEN
    RAISE EXCEPTION 'Claims A grant leaked across facility scope';
  END IF;
  -- The viewer role has global claims.read. That permission remains facility-wide
  -- even when the user is not a member of the supplied department.
  IF NOT security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_a')::uuid,
    (SELECT d.id FROM public.facility_departments d WHERE d.facility_id=current_setting('test.department_case_facility_a')::uuid AND d.code='accounts-b'),
    'claims.read'
  ) THEN
    RAISE EXCEPTION 'Global claims.read did not retain its facility-wide scope';
  END IF;
  IF NOT security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_a')::uuid,
    NULL,
    'claims.read'
  ) THEN
    RAISE EXCEPTION 'Global permission must remain usable without a department context';
  END IF;
  IF EXISTS (SELECT 1 FROM public.get_my_permissions() WHERE permission_key='claims.write') THEN
    RAISE EXCEPTION 'Department-scoped claims.write must not be added to the global permission list';
  END IF;

  -- Viewer role grants global claims.read, so read visibility remains facility-wide.
  -- Department-scoped claims.write must still be restricted to the assigned department.
  SELECT count(*) INTO v_count FROM public.claim_cases;
  IF v_count <> 2 THEN
    RAISE EXCEPTION 'The facility reader should see two Facility A cases through global claims.read; saw %',v_count;
  END IF;
  IF EXISTS (SELECT 1 FROM public.claim_cases WHERE id=current_setting('test.department_case_c')::uuid) THEN
    RAISE EXCEPTION 'The user saw a claim case from a facility where they have no membership';
  END IF;
  SELECT count(*) INTO v_count FROM public.claim_case_events;
  IF v_count <> 2 THEN
    RAISE EXCEPTION 'The facility reader should see two Facility A case events; saw %',v_count;
  END IF;

  -- Creation uses the same context-aware resolver as lifecycle transitions.
  SELECT case_id INTO v_created_case
    FROM public.create_individual_claim_case(
      current_setting('test.department_case_facility_a')::uuid,
      current_setting('test.department_case_department_a')::uuid,
      (SELECT id FROM public.insurance_companies WHERE facility_id=current_setting('test.department_case_facility_a')::uuid AND company_name='Department Case Insurer A'),
      'Department A New Patient', DATE '2026-12-04', 50
    );
  IF v_created_case IS NULL THEN
    RAISE EXCEPTION 'A valid department grant did not authorize claim-case creation in its department';
  END IF;
  v_rejected := false;
  BEGIN
    PERFORM * FROM public.create_individual_claim_case(
      current_setting('test.department_case_facility_a')::uuid,
      (SELECT id FROM public.facility_departments WHERE facility_id=current_setting('test.department_case_facility_a')::uuid AND code='accounts-b'),
      (SELECT id FROM public.insurance_companies WHERE facility_id=current_setting('test.department_case_facility_a')::uuid AND company_name='Department Case Insurer A'),
      'Department B New Patient', DATE '2026-12-05', 60
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%Global or department-scoped claims.write permission is required%' THEN
      v_rejected := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'A Claims A grant authorized claim-case creation in Accounts B';
  END IF;

  SELECT count(*) INTO v_count
    FROM public.get_my_department_permissions()
   WHERE permission_key='claims.write'
     AND department_id=current_setting('test.department_case_department_a')::uuid;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'The scoped permission RPC must expose only the valid matching department grant';
  END IF;

  -- The scoped grant authorizes a transition in Claims A.
  PERFORM * FROM public.transition_individual_claim_case(
    current_setting('test.department_case_a')::uuid,'verified','Department A delegated write'
  );

  -- The same user must not write to another department in the same facility.
  v_rejected := false;
  BEGIN
    PERFORM * FROM public.transition_individual_claim_case(
      current_setting('test.department_case_b')::uuid,'verified','Cross-department write must fail'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%Global or matching department-scoped claims.write permission is required%' THEN
      v_rejected := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Department A grant authorized a write to Department B';
  END IF;

  -- A different facility is rejected by the facility boundary before department checks.
  v_rejected := false;
  BEGIN
    PERFORM * FROM public.transition_individual_claim_case(
      current_setting('test.department_case_c')::uuid,'verified','Cross-facility write must fail'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%You do not have access to this claim case%' THEN
      v_rejected := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Department A grant authorized a write in another facility';
  END IF;
END;
$scoped_visibility$;

RESET ROLE;

-- Grant expiry must immediately remove scoped permission results and write access.
UPDATE public.department_permission_grants
   SET created_at=now()-interval '2 days', expires_at=now()-interval '1 day'
 WHERE id=current_setting('test.department_case_grant')::uuid;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_subject'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_subject'),'role','authenticated')::text,true);

DO $expiry$
DECLARE
  v_rejected boolean := false;
BEGIN
  IF EXISTS (SELECT 1 FROM public.get_my_department_permissions() WHERE permission_key='claims.write') THEN
    RAISE EXCEPTION 'Expired department grant remains in scoped permission results';
  END IF;
  IF security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_a')::uuid,
    current_setting('test.department_case_department_a')::uuid,
    'claims.write'
  ) THEN
    RAISE EXCEPTION 'Context resolver continued authorizing an expired department grant';
  END IF;
  BEGIN
    PERFORM * FROM public.transition_individual_claim_case(
      current_setting('test.department_case_a')::uuid,'submitted','Expired grant write must fail'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%Global or matching department-scoped claims.write permission is required%' THEN
      v_rejected := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Expired department grant still authorizes a claim-case transition';
  END IF;
END;
$expiry$;

RESET ROLE;

-- An otherwise active grant must stop working when its supervisor authority expires.
UPDATE public.department_permission_grants
   SET created_at=now()-interval '2 days', expires_at=now()+interval '7 days'
 WHERE id=current_setting('test.department_case_grant')::uuid;
UPDATE public.department_permission_delegation_authorities
   SET created_at=now()-interval '2 days', expires_at=now()-interval '1 day'
 WHERE id=current_setting('test.department_case_authority')::uuid;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.department_case_subject'),true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.department_case_subject'),'role','authenticated')::text,true);
DO $authority_expiry$
DECLARE
  v_rejected boolean := false;
BEGIN
  IF security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_a')::uuid,
    current_setting('test.department_case_department_a')::uuid,
    'claims.write'
  ) THEN
    RAISE EXCEPTION 'Context resolver continued authorizing a grant after supervisor authority expiry';
  END IF;
  BEGIN
    PERFORM * FROM public.transition_individual_claim_case(
      current_setting('test.department_case_a')::uuid,'submitted','Expired authority write must fail'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%Global or matching department-scoped claims.write permission is required%' THEN
      v_rejected := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Expired supervisor authority still authorizes a claim-case transition';
  END IF;
END;
$authority_expiry$;
RESET ROLE;

-- Restore the authority window, then revoke it. Dependent grants must become
-- unusable immediately even if their grant rows remain unexpired.
UPDATE public.department_permission_delegation_authorities
   SET created_at=now()-interval '2 days', expires_at=now()+interval '7 days'
 WHERE id=current_setting('test.department_case_authority')::uuid;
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
  v_rejected boolean := false;
BEGIN
  IF EXISTS (SELECT 1 FROM public.get_my_department_permissions() WHERE permission_key='claims.write') THEN
    RAISE EXCEPTION 'Grant remained in scoped permission results after supervisor authority revocation';
  END IF;
  IF security_internal.current_user_has_permission_in_department(
    current_setting('test.department_case_facility_a')::uuid,
    current_setting('test.department_case_department_a')::uuid,
    'claims.write'
  ) THEN
    RAISE EXCEPTION 'Context resolver continued authorizing a grant after authority revocation';
  END IF;
  BEGIN
    PERFORM * FROM public.transition_individual_claim_case(
      current_setting('test.department_case_a')::uuid,'submitted','Revoked authority write must fail'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%Global or matching department-scoped claims.write permission is required%' THEN
      v_rejected := true;
    ELSE
      RAISE;
    END IF;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Revoked supervisor authority still authorizes a claim-case transition';
  END IF;
END;
$revoked_authority$;

ROLLBACK;
