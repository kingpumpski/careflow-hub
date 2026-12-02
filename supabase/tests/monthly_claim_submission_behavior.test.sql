-- Behavioral test for atomic monthly claim submission after provisional WHT
-- was removed from the general ledger. Runs only in disposable PostgreSQL CI.
-- Synthetic user, facility, insurer and all resulting rows roll back.
BEGIN;

DO $setup$
DECLARE
  v_user uuid := '8a7b1c2d-3e4f-4051-8123-400000000001';
  v_facility uuid;
  v_insurer uuid;
BEGIN
  INSERT INTO auth.users(
    id,aud,role,email,encrypted_password,email_confirmed_at,
    raw_app_meta_data,raw_user_meta_data,created_at,updated_at
  ) VALUES (
    v_user,'authenticated','authenticated',
    'monthly-wht-behavior@example.invalid','test-hash',now(),
    '{}','{}',now(),now()
  ) ON CONFLICT(id) DO NOTHING;

  UPDATE public.user_roles
     SET role='superuser'::public.app_role
   WHERE user_id=v_user;

  PERFORM set_config('request.jwt.claim.sub',v_user::text,true);
  PERFORM set_config(
    'request.jwt.claims',
    jsonb_build_object('sub',v_user,'role','authenticated')::text,
    true
  );

  SELECT f.facility_id INTO v_facility
    FROM public.create_facility_with_owner(
      'MONTHLY-WHT-BEHAVIOR',
      'Monthly WHT Behavior Test',
      'GH','Africa/Accra','GHS','DD/MM/YYYY'
    ) f;

  UPDATE public.facilities
     SET settings=jsonb_set(
       COALESCE(settings,'{}'::jsonb),
       '{withholding_tax_rate}',
       '7.5'::jsonb,
       true
     )
   WHERE id=v_facility;

  UPDATE public.user_roles
     SET role='claims_officer'::public.app_role
   WHERE user_id=v_user;

  INSERT INTO public.insurance_companies(company_name,facility_id)
  VALUES ('Monthly WHT Behavior Insurer',v_facility)
  RETURNING id INTO v_insurer;

  PERFORM set_config('test.monthly_wht_user',v_user::text,true);
  PERFORM set_config('test.monthly_wht_facility',v_facility::text,true);
  PERFORM set_config('test.monthly_wht_insurer',v_insurer::text,true);
END
$setup$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.monthly_wht_user'),true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.monthly_wht_user'),'role','authenticated')::text,
  true
);

DO $submit$
DECLARE
  v_first jsonb;
  v_retry jsonb;
  v_claim uuid;
  v_retry_claim uuid;
  v_tax numeric;
  v_count integer;
  v_rejected boolean := false;
  v_period uuid;
  v_receipt uuid;
  v_balance numeric;
  v_actual_wht numeric;
BEGIN
  v_first := public.submit_monthly_claim_atomic(
    current_setting('test.monthly_wht_insurer')::uuid,
    1000.00,3,2026,
    current_setting('test.monthly_wht_facility')::uuid,
    'monthly-wht-test-key-2026-03'
  );

  v_claim := (v_first->>'claim_id')::uuid;
  v_tax := (v_first->>'tax_amount')::numeric;

  IF v_claim IS NULL OR v_first->>'idempotent' <> 'false' OR v_tax <> 75.00 THEN
    RAISE EXCEPTION 'Initial submission result is incorrect: %',v_first;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.withholding_tax
     WHERE facility_id=current_setting('test.monthly_wht_facility')::uuid
       AND insurance_company_id=current_setting('test.monthly_wht_insurer')::uuid
       AND month=3 AND year=2026
       AND claim_total=1000.00 AND tax_rate=7.5
       AND tax_amount=75.00 AND is_actual=false
  ) THEN
    RAISE EXCEPTION 'Provisional WHT estimate was not retained for reconciliation';
  END IF;

  v_retry := public.submit_monthly_claim_atomic(
    current_setting('test.monthly_wht_insurer')::uuid,
    1000.00,3,2026,
    current_setting('test.monthly_wht_facility')::uuid,
    'monthly-wht-test-key-2026-03'
  );
  v_retry_claim := (v_retry->>'claim_id')::uuid;

  IF v_retry->>'idempotent' <> 'true' OR v_retry_claim IS DISTINCT FROM v_claim THEN
    RAISE EXCEPTION 'Same-key retry did not return the original submission: %',v_retry;
  END IF;

  -- A new key cannot create a second submission for the same insurer/month.
  BEGIN
    PERFORM public.submit_monthly_claim_atomic(
      current_setting('test.monthly_wht_insurer')::uuid,
      1000.00,3,2026,
      current_setting('test.monthly_wht_facility')::uuid,
      'monthly-wht-test-key-duplicate'
    );
  EXCEPTION WHEN unique_violation THEN
    v_rejected := true;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'A second key was allowed to submit the same monthly period';
  END IF;

  SELECT count(*) INTO v_count
    FROM public.monthly_claim_submissions
   WHERE facility_id=current_setting('test.monthly_wht_facility')::uuid
     AND insurance_company_id=current_setting('test.monthly_wht_insurer')::uuid
     AND claim_year=2026 AND claim_month=3;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Expected exactly one monthly submission, found %',v_count;
  END IF;

  SELECT count(*) INTO v_count
    FROM public.claims
   WHERE id=v_claim;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Expected exactly one submitted claim row, found %',v_count;
  END IF;

  SELECT count(*) INTO v_count
    FROM public.ledger_entries
   WHERE facility_id=current_setting('test.monthly_wht_facility')::uuid
     AND insurance_company_id=current_setting('test.monthly_wht_insurer')::uuid
     AND claim_month=3 AND claim_year=2026
     AND entry_type='claim_submission'
     AND account_debit='Accounts Receivable'
     AND account_credit='Claims Revenue'
     AND amount=1000.00;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Expected one Accounts Receivable / Claims Revenue journal, found %',v_count;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.ledger_entries
     WHERE facility_id=current_setting('test.monthly_wht_facility')::uuid
       AND insurance_company_id=current_setting('test.monthly_wht_insurer')::uuid
       AND claim_month=3 AND claim_year=2026
       AND (
         account_debit IN ('WHT Expense','Withholding Tax Expense')
         OR account_credit IN ('WHT Payable','Withholding Tax Payable')
       )
  ) THEN
    RAISE EXCEPTION 'New monthly submission created a provisional WHT expense/payable journal';
  END IF;

  SELECT settlement_period_id INTO v_period
    FROM public.monthly_claim_submissions
   WHERE claim_id=v_claim;
  PERFORM set_config('test.monthly_wht_period',v_period::text,true);

  -- Claims officers submit claims and capture advice. Certificate receipt is
  -- a separate finance control requiring payment/ledger write permission.
  PERFORM public.record_claims_settlement_remittance(
    v_period,'MONTHLY-WHT-ADVICE-001','2026-04-02','2026-04-03',
    900.00,100.00,68.20,832.50
  );

  SELECT actual_withholding_tax INTO v_actual_wht
    FROM public.claims_settlement_periods
   WHERE id=v_period;
  IF v_actual_wht IS DISTINCT FROM 68.20 THEN
    RAISE EXCEPTION 'Insurer-confirmed actual WHT must be retained exactly; expected 68.20, got %',v_actual_wht;
  END IF;

  SELECT outstanding_amount INTO v_balance
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.monthly_wht_insurer')::uuid
     AND period_year=2026 AND period_month=3;
  IF v_balance <> 67.50 THEN
    RAISE EXCEPTION 'Advice-only WHT must not reduce receivables before certificate; expected cash-only balance 67.50, got %',v_balance;
  END IF;

END
$submit$;

-- Certificate recognition is performed by an accounts officer, not by
-- granting claims officers broad payments.write or ledger.write permissions.
RESET ROLE;
UPDATE public.user_roles
   SET role='accounts_officer'::public.app_role
 WHERE user_id=current_setting('test.monthly_wht_user')::uuid;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.monthly_wht_user'),true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub',current_setting('test.monthly_wht_user'),'role','authenticated')::text,
  true
);

DO $certificate$
DECLARE
  v_period uuid := current_setting('test.monthly_wht_period')::uuid;
  v_receipt uuid;
  v_balance numeric;
BEGIN
  v_receipt := public.record_withholding_tax_receipt(
    v_period,'MONTHLY-WHT-CERT-001','2026-04-02','2026-04-10',
    68.20,'Full certificate for newly submitted claim'
  );
  IF v_receipt IS NULL THEN
    RAISE EXCEPTION 'Certificate receipt was not recorded for the new monthly submission';
  END IF;

  SELECT outstanding_amount INTO v_balance
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.monthly_wht_insurer')::uuid
     AND period_year=2026 AND period_month=3;
  IF v_balance <> 0 THEN
    RAISE EXCEPTION 'Certificate-backed WHT should clear the remaining WHT balance; got %',v_balance;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.ledger_entries
     WHERE facility_id=current_setting('test.monthly_wht_facility')::uuid
       AND entry_type='withholding_tax_provisional_reversal'
       AND reference='WHT-PROVISIONAL-REVERSAL:'||v_period::text
  ) THEN
    RAISE EXCEPTION 'New estimate-only submission must not create a legacy provisional-journal reversal';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.ledger_entries
     WHERE facility_id=current_setting('test.monthly_wht_facility')::uuid
       AND insurance_company_id=current_setting('test.monthly_wht_insurer')::uuid
       AND entry_type='withholding_tax_receipt'
       AND account_debit='Withholding Tax Receivable'
       AND account_credit='Accounts Receivable'
       AND amount=68.20
  ) THEN
    RAISE EXCEPTION 'Received certificate did not create the recognized WHT tax-credit journal';
  END IF;
END
$certificate$;

ROLLBACK;
