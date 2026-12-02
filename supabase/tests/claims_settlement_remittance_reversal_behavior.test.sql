-- Behavioral test for immutable claims-settlement remittance reversals.
-- Runs only in disposable PostgreSQL migration replay; all fixtures roll back.
BEGIN;

DO $setup$
DECLARE
  a uuid := '8a7b1c2d-3e4f-4051-8123-300000000001';
  fa uuid;
  ia uuid;
  pa uuid;
  legacy_period uuid;
  legacy_id uuid;
BEGIN
  INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
  VALUES (a,'authenticated','authenticated','remittance-reversal@example.invalid','test-hash',now(),'{}','{}',now(),now())
  ON CONFLICT(id) DO NOTHING;

  UPDATE public.user_roles SET role='superuser'::public.app_role WHERE user_id=a;
  PERFORM set_config('request.jwt.claim.sub',a::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
  SELECT x.facility_id INTO fa
    FROM public.create_facility_with_owner('REM-REV-A','Remittance Reversal Test','GH','Africa/Accra','GHS','DD/MM/YYYY') x;

  -- Configure the synthetic facility's approved WHT rate in disposable CI.
  UPDATE public.facilities
     SET settings = jsonb_set(COALESCE(settings,'{}'::jsonb),'{withholding_tax_rate}','7.5'::jsonb,true)
   WHERE id=fa;

  UPDATE public.user_roles SET role='accounts_officer'::public.app_role WHERE user_id=a;
  INSERT INTO public.insurance_companies(company_name,facility_id)
  VALUES ('Remittance Reversal Insurer',fa) RETURNING id INTO ia;

  INSERT INTO public.claims_settlement_periods(
    facility_id,insurance_company_id,period_start,period_end,period_type,
    total_claims_submitted,withholding_tax_rate,settlement_status,created_by
  ) VALUES (
    fa,ia,'2026-03-01','2026-03-31','month',1000,7.5,'awaiting_payment',a
  ) RETURNING id INTO pa;

  -- Keep the legacy snapshot in a separate period: an unknown legacy approved
  -- gross must not contaminate the active-remittance totals under test.
  INSERT INTO public.claims_settlement_periods(
    facility_id,insurance_company_id,period_start,period_end,period_type,
    total_claims_submitted,withholding_tax_rate,settlement_status,created_by
  ) VALUES (
    fa,ia,'2026-02-01','2026-02-28','month',500,7.5,'awaiting_payment',a
  ) RETURNING id INTO legacy_period;

  INSERT INTO public.claims_settlement_remittances(
    settlement_period_id,advice_reference,advice_date,receipt_date,
    approved_gross_amount,rejected_amount,actual_withholding_tax,
    net_cash_received,entry_source,created_by
  ) VALUES (
    legacy_period,'LEGACY-REVERSAL-GUARD','2026-02-01',NULL,
    NULL,0,0,0,'legacy_snapshot',a
  ) RETURNING id INTO legacy_id;

  PERFORM set_config('test.rem_user',a::text,true);
  PERFORM set_config('test.rem_facility',fa::text,true);
  PERFORM set_config('test.rem_insurer',ia::text,true);
  PERFORM set_config('test.rem_period',pa::text,true);
  PERFORM set_config('test.rem_legacy',legacy_id::text,true);
END
$setup$;

DO $second_facility_setup$
DECLARE
  b uuid := '8a7b1c2d-3e4f-4051-8123-300000000002';
  fb uuid;
BEGIN
  INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
  VALUES (b,'authenticated','authenticated','remittance-reversal-b@example.invalid','test-hash',now(),'{}','{}',now(),now())
  ON CONFLICT(id) DO NOTHING;

  UPDATE public.user_roles SET role='superuser'::public.app_role WHERE user_id=b;
  PERFORM set_config('request.jwt.claim.sub',b::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated')::text,true);
  SELECT x.facility_id INTO fb
    FROM public.create_facility_with_owner('REM-REV-B','Remittance Reversal Test B','GH','Africa/Accra','GHS','DD/MM/YYYY') x;
  UPDATE public.user_roles SET role='accounts_officer'::public.app_role WHERE user_id=b;
  PERFORM set_config('test.rem_user_b',b::text,true);
  PERFORM set_config('test.rem_facility_b',fb::text,true);
END
$second_facility_setup$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.rem_user'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('test.rem_user'),'role','authenticated')::text,true);

DO $record$
DECLARE
  v_first uuid;
  v_second uuid;
BEGIN
  v_first := public.record_claims_settlement_remittance(
    current_setting('test.rem_period')::uuid,
    'ADVICE-REV-001','2026-04-02','2026-04-03',
    900.00,100.00,67.50,832.50
  );
  v_second := public.record_claims_settlement_remittance(
    current_setting('test.rem_period')::uuid,
    'ADVICE-REV-002','2026-04-10','2026-04-11',
    100.00,0.00,7.50,92.50
  );
  PERFORM set_config('test.rem_first',v_first::text,true);
  PERFORM set_config('test.rem_second',v_second::text,true);
END
$record$;

DO $reverse$
DECLARE
  v_reversal uuid;
  v_period public.claims_settlement_periods%ROWTYPE;
  v_rejected boolean := false;
  v_reason text;
BEGIN
  v_reversal := public.reverse_claims_settlement_remittance(
    current_setting('test.rem_first')::uuid,
    'Correct advice entered against the wrong supporting statement'
  );

  IF NOT EXISTS (
    SELECT 1 FROM public.claims_settlement_remittances
     WHERE id=v_reversal
       AND entry_source='reversal'
       AND reversal_of_id=current_setting('test.rem_first')::uuid
       AND correction_reason='Correct advice entered against the wrong supporting statement'
  ) THEN
    RAISE EXCEPTION 'Reversal must append a linked compensating event with its audit reason';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.claims_settlement_remittances
     WHERE id=current_setting('test.rem_first')::uuid
       AND entry_source <> 'remittance'
  ) THEN
    RAISE EXCEPTION 'Original advice event must remain unchanged';
  END IF;

  SELECT * INTO v_period
    FROM public.claims_settlement_periods
   WHERE id=current_setting('test.rem_period')::uuid;
  IF v_period.approved_gross_amount <> 100.00
     OR v_period.rejection_amount <> 0.00
     OR v_period.actual_withholding_tax <> 7.50
     OR v_period.payment_received <> 92.50
     OR v_period.payment_advice_reference <> 'ADVICE-REV-002'
     OR v_period.actual_receipt_date <> '2026-04-11'::date
     OR v_period.settlement_status <> 'payment_advice_received' THEN
    RAISE EXCEPTION 'Period totals did not recompute from active remittances after reversal: approved %, rejected %, WHT %, cash %, ref %, receipt %',
      v_period.approved_gross_amount,v_period.rejection_amount,
      v_period.actual_withholding_tax,v_period.payment_received,
      v_period.payment_advice_reference,v_period.actual_receipt_date;
  END IF;

  -- A second reversal must fail and must not append another compensating row.
  BEGIN
    PERFORM public.reverse_claims_settlement_remittance(
      current_setting('test.rem_first')::uuid,'Duplicate reversal attempt'
    );
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_reason = MESSAGE_TEXT;
    v_rejected := v_reason = 'This remittance has already been reversed.';
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'A remittance was reversed more than once'; END IF;

  -- Legacy snapshots cannot be reversed because their original amounts may be incomplete.
  v_rejected := false;
  BEGIN
    PERFORM public.reverse_claims_settlement_remittance(
      current_setting('test.rem_legacy')::uuid,'Legacy snapshot correction attempt'
    );
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_reason = MESSAGE_TEXT;
    v_rejected := v_reason = 'Only newly recorded remittance events can be reversed.';
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'A legacy snapshot was accepted for reversal'; END IF;

  -- A correction reason is mandatory and whitespace-only input is rejected.
  v_rejected := false;
  BEGIN
    PERFORM public.reverse_claims_settlement_remittance(
      current_setting('test.rem_second')::uuid,'   '
    );
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_reason = MESSAGE_TEXT;
    v_rejected := v_reason = 'A correction reason of 1 to 1000 characters is required.';
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'A reversal without a meaningful audit reason was accepted'; END IF;

  IF (SELECT count(*) FROM public.claims_settlement_remittances
       WHERE entry_source='reversal'
         AND reversal_of_id=current_setting('test.rem_first')::uuid) <> 1 THEN
    RAISE EXCEPTION 'Exactly one compensating reversal must exist for the original advice';
  END IF;
END
$reverse$;

-- Recording a fresh advice after a reversal must continue to exclude the
-- original/reversal pair from all settlement-period totals.
DO $append_after_reversal$
DECLARE
  v_third uuid;
  v_period public.claims_settlement_periods%ROWTYPE;
BEGIN
  v_third := public.record_claims_settlement_remittance(
    current_setting('test.rem_period')::uuid,
    'ADVICE-REV-003','2026-04-14','2026-04-15',
    50.00,0.00,3.75,46.25
  );
  PERFORM set_config('test.rem_third',v_third::text,true);

  SELECT * INTO v_period
    FROM public.claims_settlement_periods
   WHERE id=current_setting('test.rem_period')::uuid;
  IF v_period.approved_gross_amount <> 150.00
     OR v_period.rejection_amount <> 0.00
     OR v_period.actual_withholding_tax <> 11.25
     OR v_period.payment_received <> 138.75
     OR v_period.payment_advice_reference <> 'ADVICE-REV-003'
     OR v_period.actual_receipt_date <> '2026-04-15'::date
     OR v_period.settlement_status <> 'payment_advice_received' THEN
    RAISE EXCEPTION 'Appending advice after a reversal must recompute totals from active events only: approved %, rejected %, WHT %, cash %, ref %, receipt %',
      v_period.approved_gross_amount,v_period.rejection_amount,
      v_period.actual_withholding_tax,v_period.payment_received,
      v_period.payment_advice_reference,v_period.actual_receipt_date;
  END IF;
END
$append_after_reversal$;

DO $receipt_month$
DECLARE
  v_cash numeric;
  v_wht numeric;
  v_count integer;
BEGIN
  SELECT net_cash_received,actual_withholding_tax,remittance_count
    INTO v_cash,v_wht,v_count
    FROM public.claims_settlement_receipt_months
   WHERE facility_id=current_setting('test.rem_facility')::uuid
     AND insurance_company_id=current_setting('test.rem_insurer')::uuid
     AND receipt_year=2026 AND receipt_month_number=4;
  IF v_cash <> 138.75 OR v_wht <> 11.25 OR v_count <> 2 THEN
    RAISE EXCEPTION 'Receipt-month report must exclude reversed advice and include the later active event; cash %, WHT %, count %',v_cash,v_wht,v_count;
  END IF;
END
$receipt_month$;


-- A separate facility officer must not reverse another facility's advice.
SELECT set_config('request.jwt.claim.sub',current_setting('test.rem_user_b'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('test.rem_user_b'),'role','authenticated')::text,true);

DO $cross_facility$
DECLARE
  v_rejected boolean := false;
  v_reason text;
BEGIN
  BEGIN
    PERFORM public.reverse_claims_settlement_remittance(
      current_setting('test.rem_second')::uuid,
      'Cross-facility reversal must be denied'
    );
  EXCEPTION WHEN raise_exception THEN
    GET STACKED DIAGNOSTICS v_reason = MESSAGE_TEXT;
    v_rejected := v_reason = 'You do not have permission to correct advice for this facility.';
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'A user from Facility B reversed a Facility A remittance';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.claims_settlement_remittances
     WHERE entry_source='reversal'
       AND reversal_of_id=current_setting('test.rem_second')::uuid
  ) THEN
    RAISE EXCEPTION 'Cross-facility attempt appended a reversal event';
  END IF;
END
$cross_facility$;

ROLLBACK;
