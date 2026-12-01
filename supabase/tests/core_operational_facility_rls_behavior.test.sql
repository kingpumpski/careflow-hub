-- Two-facility behavioral regression test for the core operational RLS boundary.
-- Runs only in the disposable PostgreSQL migration test database.
-- All fixture changes are rolled back; this test must never target production.
BEGIN;

DO $fixtures$
DECLARE
  v_user_a uuid := '8c9a1b2c-3d4e-4f50-8123-100000000001';
  v_user_b uuid := '8c9a1b2c-3d4e-4f50-8123-100000000002';
  v_facility_a uuid;
  v_facility_b uuid;
  v_insurer_a uuid;
  v_insurer_b uuid;
  v_client_a uuid;
  v_client_b uuid;
  v_patient_a uuid;
  v_patient_b uuid;
  v_claim_a uuid;
  v_claim_b uuid;
BEGIN
  INSERT INTO auth.users (
    id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) VALUES
    (v_user_a, 'authenticated', 'authenticated', 'rls-facility-a@example.invalid',
     'test-only-password-hash', now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (v_user_b, 'authenticated', 'authenticated', 'rls-facility-b@example.invalid',
     'test-only-password-hash', now(), '{}'::jsonb, '{}'::jsonb, now(), now())
  ON CONFLICT (id) DO NOTHING;

  UPDATE public.user_roles SET role = 'superuser'::public.app_role
  WHERE user_id IN (v_user_a, v_user_b);

  IF (SELECT count(*) FROM public.user_roles
      WHERE user_id IN (v_user_a, v_user_b)
        AND role = 'superuser'::public.app_role) <> 2 THEN
    RAISE EXCEPTION 'Two test superuser role fixtures are required';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', v_user_a::text, true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub', v_user_a, 'role', 'authenticated')::text, true);
  SELECT created.facility_id INTO v_facility_a
  FROM public.create_facility_with_owner(
    'RLS-FAC-A', 'RLS Facility A', 'GH', 'Africa/Accra', 'GHS', 'DD/MM/YYYY'
  ) AS created;

  PERFORM set_config('request.jwt.claim.sub', v_user_b::text, true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub', v_user_b, 'role', 'authenticated')::text, true);
  SELECT created.facility_id INTO v_facility_b
  FROM public.create_facility_with_owner(
    'RLS-FAC-B', 'RLS Facility B', 'GH', 'Africa/Accra', 'GHS', 'DD/MM/YYYY'
  ) AS created;

  IF v_facility_a IS NULL OR v_facility_b IS NULL OR v_facility_a = v_facility_b THEN
    RAISE EXCEPTION 'Two distinct facility fixtures must be created';
  END IF;

  -- Facility bootstrap requires the global superuser role. Remove that
  -- bootstrap-only role before exercising ordinary facility-member RLS.
  -- The facility owner memberships remain intact.
  DELETE FROM public.user_roles WHERE user_id IN (v_user_a, v_user_b);
  INSERT INTO public.user_roles (user_id, role)
  VALUES (v_user_a, 'claims_officer'), (v_user_b, 'claims_officer');

  -- Trigger-level tenant checks use auth.uid(), even while fixture setup runs
  -- with the migration-test owner role. Switch the simulated identity to the
  -- owning facility member before each facility's master-data writes.
  PERFORM set_config('request.jwt.claim.sub', v_user_a::text, true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub', v_user_a, 'role', 'authenticated')::text, true);
  INSERT INTO public.insurance_companies (company_name, facility_id)
  VALUES ('RLS Insurer A', v_facility_a) RETURNING id INTO v_insurer_a;

  PERFORM set_config('request.jwt.claim.sub', v_user_b::text, true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub', v_user_b, 'role', 'authenticated')::text, true);
  INSERT INTO public.insurance_companies (company_name, facility_id)
  VALUES ('RLS Insurer B', v_facility_b) RETURNING id INTO v_insurer_b;

  PERFORM set_config('request.jwt.claim.sub', v_user_a::text, true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub', v_user_a, 'role', 'authenticated')::text, true);
  INSERT INTO public.client_companies (company_name, insurance_company_id, facility_id)
  VALUES ('RLS Client A', v_insurer_a, v_facility_a) RETURNING id INTO v_client_a;
  INSERT INTO public.doctors (doctor_name, facility_id)
  VALUES ('RLS Doctor A', v_facility_a);
  INSERT INTO public.procedures (procedure_name, facility_id)
  VALUES ('RLS Procedure A', v_facility_a);
  INSERT INTO public.patients (patient_name, insurance_company_id, client_company_id, facility_id)
  VALUES ('RLS Patient A', v_insurer_a, v_client_a, v_facility_a) RETURNING id INTO v_patient_a;

  PERFORM set_config('request.jwt.claim.sub', v_user_b::text, true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub', v_user_b, 'role', 'authenticated')::text, true);
  INSERT INTO public.client_companies (company_name, insurance_company_id, facility_id)
  VALUES ('RLS Client B', v_insurer_b, v_facility_b) RETURNING id INTO v_client_b;
  INSERT INTO public.doctors (doctor_name, facility_id)
  VALUES ('RLS Doctor B', v_facility_b);
  INSERT INTO public.procedures (procedure_name, facility_id)
  VALUES ('RLS Procedure B', v_facility_b);
  INSERT INTO public.patients (patient_name, insurance_company_id, client_company_id, facility_id)
  VALUES ('RLS Patient B', v_insurer_b, v_client_b, v_facility_b) RETURNING id INTO v_patient_b;

  INSERT INTO public.claims (insurance_company_id, patient_name, claim_amount, facility_id)
  VALUES (v_insurer_a, 'RLS Patient A', 100, v_facility_a) RETURNING id INTO v_claim_a;
  INSERT INTO public.claims (insurance_company_id, patient_name, claim_amount, facility_id)
  VALUES (v_insurer_b, 'RLS Patient B', 200, v_facility_b) RETURNING id INTO v_claim_b;

  INSERT INTO public.payments (claim_id, insurance_company_id, amount_paid, facility_id)
  VALUES (v_claim_a, v_insurer_a, 50, v_facility_a);
  INSERT INTO public.payments (claim_id, insurance_company_id, amount_paid, facility_id)
  VALUES (v_claim_b, v_insurer_b, 75, v_facility_b);

  INSERT INTO public.withholding_tax (insurance_company_id, month, year, claim_total, facility_id)
  VALUES (v_insurer_a, 1, 2026, 100, v_facility_a);
  INSERT INTO public.withholding_tax (insurance_company_id, month, year, claim_total, facility_id)
  VALUES (v_insurer_b, 1, 2026, 200, v_facility_b);

  PERFORM set_config('test.rls_user_a', v_user_a::text, true);
  PERFORM set_config('test.rls_facility_a', v_facility_a::text, true);
  PERFORM set_config('test.rls_facility_b', v_facility_b::text, true);
  PERFORM set_config('test.rls_insurer_a', v_insurer_a::text, true);
  PERFORM set_config('test.rls_insurer_b', v_insurer_b::text, true);
  PERFORM set_config('test.rls_client_a', v_client_a::text, true);
  PERFORM set_config('test.rls_client_b', v_client_b::text, true);
  PERFORM set_config('test.rls_patient_a', v_patient_a::text, true);
  PERFORM set_config('test.rls_patient_b', v_patient_b::text, true);
  PERFORM set_config('test.rls_claim_a', v_claim_a::text, true);
  PERFORM set_config('test.rls_claim_b', v_claim_b::text, true);
END;
$fixtures$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', current_setting('test.rls_user_a'), true);
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub', current_setting('test.rls_user_a'), 'role', 'authenticated')::text, true);

DO $isolation$
DECLARE
  v_facility_a uuid := current_setting('test.rls_facility_a')::uuid;
  v_facility_b uuid := current_setting('test.rls_facility_b')::uuid;
  v_insurer_a uuid := current_setting('test.rls_insurer_a')::uuid;
  v_insurer_b uuid := current_setting('test.rls_insurer_b')::uuid;
  v_client_a uuid := current_setting('test.rls_client_a')::uuid;
  v_client_b uuid := current_setting('test.rls_client_b')::uuid;
  v_patient_a uuid := current_setting('test.rls_patient_a')::uuid;
  v_patient_b uuid := current_setting('test.rls_patient_b')::uuid;
  v_claim_a uuid := current_setting('test.rls_claim_a')::uuid;
  v_claim_b uuid := current_setting('test.rls_claim_b')::uuid;
  v_count integer;
  v_rows integer;
  v_table text;
BEGIN
  FOREACH v_table IN ARRAY ARRAY[
    'insurance_companies','client_companies','doctors','procedures',
    'patients','claims','payments','withholding_tax'
  ] LOOP
    EXECUTE format('SELECT count(*) FROM public.%I', v_table) INTO v_count;
    IF v_count <> 1 THEN
      RAISE EXCEPTION 'Facility A must see exactly its own row in %, saw %', v_table, v_count;
    END IF;
  END LOOP;

  -- A user cannot update a row owned by Facility B: it is invisible to USING.
  UPDATE public.insurance_companies SET company_name = 'Cross-facility edit'
  WHERE id = v_insurer_b;
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN RAISE EXCEPTION 'Facility A updated Facility B insurer'; END IF;

  UPDATE public.client_companies SET company_name = 'Cross-facility edit'
  WHERE id = v_client_b;
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN RAISE EXCEPTION 'Facility A updated Facility B client'; END IF;

  UPDATE public.patients SET patient_name = 'Cross-facility edit'
  WHERE id = v_patient_b;
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN RAISE EXCEPTION 'Facility A updated Facility B patient'; END IF;

  UPDATE public.claims SET claim_amount = 999
  WHERE id = v_claim_b;
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN RAISE EXCEPTION 'Facility A updated Facility B claim'; END IF;

  -- WITH CHECK must reject moving an owned row into another facility.
  BEGIN
    UPDATE public.insurance_companies SET facility_id = v_facility_b WHERE id = v_insurer_a;
    RAISE EXCEPTION 'Insurer reassignment across facilities was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    UPDATE public.client_companies
    SET facility_id = v_facility_b, insurance_company_id = v_insurer_b
    WHERE id = v_client_a;
    RAISE EXCEPTION 'Client reassignment across facilities was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    UPDATE public.doctors SET facility_id = v_facility_b WHERE doctor_name = 'RLS Doctor A';
    RAISE EXCEPTION 'Doctor reassignment across facilities was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    UPDATE public.procedures SET facility_id = v_facility_b WHERE procedure_name = 'RLS Procedure A';
    RAISE EXCEPTION 'Procedure reassignment across facilities was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    UPDATE public.patients
    SET facility_id = v_facility_b, insurance_company_id = v_insurer_b, client_company_id = v_client_b
    WHERE id = v_patient_a;
    RAISE EXCEPTION 'Patient reassignment across facilities was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    UPDATE public.claims
    SET facility_id = v_facility_b, insurance_company_id = v_insurer_b
    WHERE id = v_claim_a;
    RAISE EXCEPTION 'Claim reassignment across facilities was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    UPDATE public.payments
    SET facility_id = v_facility_b, claim_id = v_claim_b, insurance_company_id = v_insurer_b
    WHERE claim_id = v_claim_a;
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    IF v_rows > 0 THEN
      RAISE EXCEPTION 'Payment reassignment across facilities was not rejected';
    END IF;
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    UPDATE public.withholding_tax
    SET facility_id = v_facility_b, insurance_company_id = v_insurer_b
    WHERE insurance_company_id = v_insurer_a;
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    IF v_rows > 0 THEN
      RAISE EXCEPTION 'WHT reassignment across facilities was not rejected';
    END IF;
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  -- INSERT WITH CHECK must reject an authenticated member writing into B.
  BEGIN
    INSERT INTO public.insurance_companies (company_name, facility_id)
    VALUES ('Denied insurer', v_facility_b);
    RAISE EXCEPTION 'Cross-facility insurer insert was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    INSERT INTO public.client_companies (company_name, facility_id)
    VALUES ('Denied client', v_facility_b);
    RAISE EXCEPTION 'Cross-facility client insert was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    INSERT INTO public.doctors (doctor_name, facility_id)
    VALUES ('Denied doctor', v_facility_b);
    RAISE EXCEPTION 'Cross-facility doctor insert was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    INSERT INTO public.procedures (procedure_name, facility_id)
    VALUES ('Denied procedure', v_facility_b);
    RAISE EXCEPTION 'Cross-facility procedure insert was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    INSERT INTO public.patients (patient_name, facility_id)
    VALUES ('Denied patient', v_facility_b);
    RAISE EXCEPTION 'Cross-facility patient insert was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    INSERT INTO public.claims (insurance_company_id, patient_name, claim_amount, facility_id)
    VALUES (v_insurer_b, 'Denied claim', 10, v_facility_b);
    RAISE EXCEPTION 'Cross-facility claim insert was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    INSERT INTO public.payments (claim_id, insurance_company_id, amount_paid, facility_id)
    VALUES (v_claim_b, v_insurer_b, 10, v_facility_b);
    RAISE EXCEPTION 'Cross-facility payment insert was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    INSERT INTO public.withholding_tax (insurance_company_id, month, year, claim_total, facility_id)
    VALUES (v_insurer_b, 2, 2026, 10, v_facility_b);
    RAISE EXCEPTION 'Cross-facility WHT insert was not rejected';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  -- Same-facility write remains available when the user's role has the required permission.
  INSERT INTO public.insurance_companies (company_name, facility_id)
  VALUES ('Allowed insurer', v_facility_a);
END;
$isolation$;

ROLLBACK;
