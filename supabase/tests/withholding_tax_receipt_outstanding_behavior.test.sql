-- End-to-end WHT certificate posting and insurer-period outstanding balance test.
-- Runs only in the disposable PostgreSQL migration replay; all fixtures roll back.
BEGIN;

DO $setup$
DECLARE
  a uuid := '8a7b1c2d-3e4f-4051-8123-200000000001';
  b uuid := '8a7b1c2d-3e4f-4051-8123-200000000002';
  fa uuid; fb uuid; ia uuid; ib uuid; pa uuid; pa2 uuid; pb uuid;
BEGIN
  INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
  VALUES
    (a,'authenticated','authenticated','wht-a@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (b,'authenticated','authenticated','wht-b@example.invalid','test-hash',now(),'{}','{}',now(),now())
  ON CONFLICT(id) DO NOTHING;

  UPDATE public.user_roles SET role='superuser'::public.app_role WHERE user_id IN(a,b);
  PERFORM set_config('request.jwt.claim.sub',a::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
  SELECT x.facility_id INTO fa
    FROM public.create_facility_with_owner('WHT-CERT-A','WHT Certificate A','GH','Africa/Accra','GHS','DD/MM/YYYY') x;

  PERFORM set_config('request.jwt.claim.sub',b::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated')::text,true);
  SELECT x.facility_id INTO fb
    FROM public.create_facility_with_owner('WHT-CERT-B','WHT Certificate B','GH','Africa/Accra','GHS','DD/MM/YYYY') x;

  IF fa IS NULL OR fb IS NULL OR fa=fb THEN
    RAISE EXCEPTION 'Distinct facility fixtures are required';
  END IF;

  -- Disposable test configuration only; no production facility settings are changed.
  UPDATE public.facilities
     SET settings = jsonb_set(COALESCE(settings,'{}'::jsonb),'{withholding_tax_rate}','7.5'::jsonb,true)
   WHERE id IN(fa,fb);

  DELETE FROM public.user_roles WHERE user_id IN(a,b);
  INSERT INTO public.user_roles(user_id,role)
  VALUES (a,'accounts_officer'),(b,'accounts_officer');

  PERFORM set_config('request.jwt.claim.sub',a::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
  INSERT INTO public.insurance_companies(company_name,facility_id)
  VALUES ('WHT Certificate Insurer A',fa) RETURNING id INTO ia;
  INSERT INTO public.claims_settlement_periods(
    facility_id,insurance_company_id,period_start,period_end,period_type,
    total_claims_submitted,withholding_tax_rate,settlement_status,created_by
  ) VALUES (
    fa,ia,'2026-01-01','2026-01-31','month',1000,7.5,'awaiting_payment',a
  ) RETURNING id INTO pa;
  INSERT INTO public.claims_settlement_periods(
    facility_id,insurance_company_id,period_start,period_end,period_type,
    total_claims_submitted,withholding_tax_rate,settlement_status,created_by
  ) VALUES (
    fa,ia,'2026-02-01','2026-02-28','month',1000,7.5,'awaiting_payment',a
  ) RETURNING id INTO pa2;

  PERFORM set_config('request.jwt.claim.sub',b::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated')::text,true);
  INSERT INTO public.insurance_companies(company_name,facility_id)
  VALUES ('WHT Certificate Insurer B',fb) RETURNING id INTO ib;
  INSERT INTO public.claims_settlement_periods(
    facility_id,insurance_company_id,period_start,period_end,period_type,
    total_claims_submitted,withholding_tax_rate,settlement_status,created_by
  ) VALUES (
    fb,ib,'2026-01-01','2026-01-31','month',2000,7.5,'awaiting_payment',b
  ) RETURNING id INTO pb;

  PERFORM set_config('test.wht_user_a',a::text,true);
  PERFORM set_config('test.wht_user_b',b::text,true);
  PERFORM set_config('test.wht_facility_a',fa::text,true);
  PERFORM set_config('test.wht_facility_b',fb::text,true);
  PERFORM set_config('test.wht_insurer_a',ia::text,true);
  PERFORM set_config('test.wht_period_a',pa::text,true);
  PERFORM set_config('test.wht_period_a2',pa2::text,true);
  PERFORM set_config('test.wht_period_b',pb::text,true);
END
$setup$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.wht_user_a'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('test.wht_user_a'),'role','authenticated')::text,true);

-- The legacy estimate is posted before payment advice. It must be reversed once
-- when certificate evidence is first received, without touching cash accounts.
INSERT INTO public.ledger_entries(
  facility_id,account_debit,account_credit,amount,reference,description,
  insurance_company_id,claim_month,claim_year,entry_type,entry_date
) VALUES (
  current_setting('test.wht_facility_a')::uuid,
  'WHT Expense','WHT Payable',75.00,'WHT-PROVISIONAL:2026-01',
  'Provisional estimate for submitted claims',
  current_setting('test.wht_insurer_a')::uuid,1,2026,'withholding_tax','2026-01-31'
);

DO $advice$
DECLARE
  v_entry uuid;
  v_period public.claims_settlement_periods%ROWTYPE;
  v_balance numeric;
  v_net_claim numeric;
  v_approval_variance numeric;
  v_approved_unpaid numeric;
  v_certified numeric;
  v_actual numeric;
  v_provisional numeric;
BEGIN
  v_entry := public.record_claims_settlement_remittance(
    current_setting('test.wht_period_a')::uuid,
    'ADVICE-WHT-001','2026-02-05','2026-02-06',
    900.00,100.00,67.50,832.50
  );
  IF v_entry IS NULL THEN RAISE EXCEPTION 'Advice remittance did not return an entry'; END IF;
  PERFORM set_config('test.wht_remittance_id',v_entry::text,true);

  SELECT * INTO v_period FROM public.claims_settlement_periods
   WHERE id=current_setting('test.wht_period_a')::uuid;
  IF v_period.approved_gross_amount <> 900.00
     OR v_period.rejection_amount <> 100.00
     OR v_period.actual_withholding_tax <> 67.50
     OR v_period.payment_received <> 832.50
     OR v_period.settlement_status <> 'payment_advice_received' THEN
    RAISE EXCEPTION 'Advice figures were not correctly persisted to the settlement period';
  END IF;

  SELECT outstanding_amount,net_claim_amount,approval_variance,approved_unpaid_balance,
         withholding_tax_amount,actual_withholding_tax_amount,provisional_withholding_tax_amount
    INTO v_balance,v_net_claim,v_approval_variance,v_approved_unpaid,
         v_certified,v_actual,v_provisional
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.wht_insurer_a')::uuid
     AND period_year=2026 AND period_month=1;
  IF v_balance <> 67.50 OR v_net_claim <> 900.00
     OR v_approval_variance <> 0 OR v_approved_unpaid <> 67.50
     OR v_certified <> 0 OR v_actual <> 67.50 OR v_provisional <> 75.00 THEN
    RAISE EXCEPTION 'Advice-only WHT must not reduce receivables and the view must expose approved, actual, provisional and certified values; outstanding %, net %, approval variance %, approved unpaid %, certified %, actual %, provisional %',
      v_balance,v_net_claim,v_approval_variance,v_approved_unpaid,v_certified,v_actual,v_provisional;
  END IF;
END
$advice$;

DO $certificate$
DECLARE
  v_receipt uuid;
  v_balance numeric;
  v_certified numeric;
  v_provisional numeric;
  v_actual numeric;
  v_net_claim numeric;
  v_approval_variance numeric;
  v_approved_unpaid numeric;
  v_journal uuid;
  v_reversal_count integer;
  v_reversal_amount numeric;
  v_debit text;
  v_credit text;
  v_type text;
BEGIN
  v_receipt := public.record_withholding_tax_receipt(
    current_setting('test.wht_period_a')::uuid,
    'CERT-2026-001','2026-02-01','2026-02-10',30.00,'Partial certificate'
  );
  IF v_receipt IS NULL THEN RAISE EXCEPTION 'Partial certificate receipt was not created'; END IF;

  SELECT outstanding_amount,certified_withholding_tax_amount,
         provisional_withholding_tax_amount,actual_withholding_tax_amount,
         net_claim_amount,approval_variance,approved_unpaid_balance
    INTO v_balance,v_certified,v_provisional,v_actual,
         v_net_claim,v_approval_variance,v_approved_unpaid
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.wht_insurer_a')::uuid
     AND period_year=2026 AND period_month=1;
  IF v_balance <> 37.50 OR v_certified <> 30.00
     OR v_provisional <> 75.00 OR v_actual <> 67.50
     OR v_net_claim <> 900.00 OR v_approval_variance <> 0
     OR v_approved_unpaid <> 37.50 THEN
    RAISE EXCEPTION 'Partial certificate balance mismatch: outstanding %, certified %, provisional %, actual %, net claim %, approval variance %, approved unpaid %',
      v_balance,v_certified,v_provisional,v_actual,v_net_claim,v_approval_variance,v_approved_unpaid;
  END IF;

  SELECT journal_entry_id INTO v_journal
    FROM public.withholding_tax_receipts WHERE id=v_receipt;
  SELECT account_debit,account_credit,entry_type
    INTO v_debit,v_credit,v_type
    FROM public.ledger_entries WHERE id=v_journal;
  IF v_debit <> 'Withholding Tax Receivable'
     OR v_credit <> 'Accounts Receivable'
     OR v_type <> 'withholding_tax_receipt' THEN
    RAISE EXCEPTION 'Certificate journal must debit WHT Receivable and credit Accounts Receivable';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.ledger_entries
     WHERE id=v_journal
       AND (account_debit ILIKE '%cash%' OR account_credit ILIKE '%cash%'
         OR account_debit ILIKE '%bank%' OR account_credit ILIKE '%bank%')
  ) THEN
    RAISE EXCEPTION 'A tax certificate must not create a cash or bank posting';
  END IF;

  -- Once a certificate-backed tax credit exists, the supporting advice cannot
  -- be reversed independently. This protects the certified WHT / AR journal link.
  BEGIN
    PERFORM public.reverse_claims_settlement_remittance(
      current_setting('test.wht_remittance_id')::uuid,
      'Attempt to reverse advice after certificate posting'
    );
    RAISE EXCEPTION 'Advice reversal was accepted after certificate posting';
  EXCEPTION WHEN SQLSTATE '55000' THEN NULL;
  END;

  IF EXISTS (
    SELECT 1 FROM public.claims_settlement_remittances
     WHERE entry_source='reversal'
       AND reversal_of_id=current_setting('test.wht_remittance_id')::uuid
  ) THEN
    RAISE EXCEPTION 'Blocked post-certificate reversal appended a compensating event';
  END IF;

  IF (SELECT actual_withholding_tax FROM public.claims_settlement_periods
       WHERE id=current_setting('test.wht_period_a')::uuid) <> 67.50 THEN
    RAISE EXCEPTION 'Blocked reversal changed the certificate-supported actual WHT';
  END IF;

  -- The same normalized certificate reference must also be rejected when
  -- attempted against a different month for the same facility.
  PERFORM public.record_claims_settlement_remittance(
    current_setting('test.wht_period_a2')::uuid,
    'ADVICE-WHT-002','2026-03-05','2026-03-06',
    850.00,100.00,60.00,790.00
  );
  BEGIN
    PERFORM public.record_withholding_tax_receipt(
      current_setting('test.wht_period_a2')::uuid,
      ' cert-2026-001 ','2026-03-01','2026-03-10',10.00,
      'Same certificate reused against another claims month'
    );
    RAISE EXCEPTION 'A certificate reference was reused across settlement periods in one facility';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;

  -- A second claims month with an approval shortfall must preserve the
  -- submitted/approved/rejected reconciliation and must not credit advice WHT
  -- before a certificate is received.
  SELECT outstanding_amount,net_claim_amount,approval_variance,
         approved_unpaid_balance,withholding_tax_amount,
         actual_withholding_tax_amount,provisional_withholding_tax_amount
    INTO v_balance,v_net_claim,v_approval_variance,v_approved_unpaid,
         v_certified,v_actual,v_provisional
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.wht_insurer_a')::uuid
     AND period_year=2026 AND period_month=2;
  IF v_balance <> 60.00 OR v_net_claim <> 850.00
     OR v_approval_variance <> 50.00 OR v_approved_unpaid <> 60.00
     OR v_certified <> 0 OR v_actual <> 60.00 OR v_provisional <> 75.00 THEN
    RAISE EXCEPTION 'Approval shortfall or advice-only WHT was misreported: outstanding %, net %, approval variance %, approved unpaid %, certified %, actual %, provisional %',
      v_balance,v_net_claim,v_approval_variance,v_approved_unpaid,v_certified,v_actual,v_provisional;
  END IF;

  -- Normalized duplicate certificate references must fail.
  BEGIN
    PERFORM public.record_withholding_tax_receipt(
      current_setting('test.wht_period_a')::uuid,
      ' cert-2026-001 ','2026-02-01','2026-02-11',1.00,'Duplicate normalized reference'
    );
    RAISE EXCEPTION 'Duplicate normalized certificate reference was accepted';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;

  -- The cumulative certificate amount cannot exceed advice-confirmed actual WHT.
  BEGIN
    PERFORM public.record_withholding_tax_receipt(
      current_setting('test.wht_period_a')::uuid,
      'CERT-OVER-001','2026-02-01','2026-02-12',37.51,'Exceeds remaining confirmed WHT'
    );
    RAISE EXCEPTION 'Certificate exceeding the remaining confirmed WHT was accepted';
  EXCEPTION WHEN SQLSTATE '22023' THEN NULL;
  END;

  PERFORM public.record_withholding_tax_receipt(
    current_setting('test.wht_period_a')::uuid,
    'CERT-2026-002','2026-02-02','2026-02-13',37.50,'Final certificate'
  );

  SELECT outstanding_amount,certified_withholding_tax_amount
    INTO v_balance,v_certified
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.wht_insurer_a')::uuid
     AND period_year=2026 AND period_month=1;
  IF v_balance <> 0 OR v_certified <> 67.50 THEN
    RAISE EXCEPTION 'Fully certified WHT should settle the WHT portion; outstanding %, certified %',v_balance,v_certified;
  END IF;

  SELECT count(*),COALESCE(sum(amount),0)
    INTO v_reversal_count,v_reversal_amount
    FROM public.ledger_entries
   WHERE facility_id=current_setting('test.wht_facility_a')::uuid
     AND entry_type='withholding_tax_provisional_reversal'
     AND reference='WHT-PROVISIONAL-REVERSAL:'||current_setting('test.wht_period_a');
  IF v_reversal_count <> 1 OR v_reversal_amount <> 75.00 THEN
    RAISE EXCEPTION 'Provisional WHT must be reversed exactly once for 75.00; found count %, amount %',
      v_reversal_count,v_reversal_amount;
  END IF;
END
$certificate$;

-- Full certificate correction is append-only, restores AR and permits a replacement
-- certificate under a new reference. The original receipt/journal remain immutable.
DO $correction$
DECLARE
  v_period uuid := current_setting('test.wht_period_a2')::uuid;
  v_receipt uuid;
  v_correction uuid;
  v_original_journal uuid;
  v_correction_journal uuid;
  v_remittance uuid;
  v_outstanding numeric;
  v_certified numeric;
  v_debit text;
  v_credit text;
  v_entry_type text;
  v_rejected boolean;
BEGIN
  v_receipt := public.record_withholding_tax_receipt(
    v_period,'CERT-CORRECT-001','2026-03-01','2026-03-12',10.00,'Certificate submitted in error'
  );
  SELECT journal_entry_id INTO v_original_journal
    FROM public.withholding_tax_receipts WHERE id=v_receipt;

  SELECT outstanding_amount,certified_withholding_tax_amount
    INTO v_outstanding,v_certified
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.wht_insurer_a')::uuid
     AND period_year=2026 AND period_month=2;
  IF v_outstanding <> 50.00 OR v_certified <> 10.00 THEN
    RAISE EXCEPTION 'Original certificate should reduce the receivable by 10; found outstanding %, certified %',v_outstanding,v_certified;
  END IF;

  v_correction := public.correct_withholding_tax_receipt(v_receipt,'The insurer confirmed this certificate was issued against the wrong tax period.');
  SELECT journal_entry_id INTO v_correction_journal
    FROM public.withholding_tax_receipt_corrections WHERE id=v_correction;
  SELECT account_debit,account_credit,entry_type
    INTO v_debit,v_credit,v_entry_type
    FROM public.ledger_entries WHERE id=v_correction_journal;
  IF v_debit <> 'Accounts Receivable'
     OR v_credit <> 'Withholding Tax Receivable'
     OR v_entry_type <> 'withholding_tax_receipt_correction' THEN
    RAISE EXCEPTION 'Correction must restore AR with Dr Accounts Receivable / Cr Withholding Tax Receivable';
  END IF;

  SELECT outstanding_amount,certified_withholding_tax_amount
    INTO v_outstanding,v_certified
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.wht_insurer_a')::uuid
     AND period_year=2026 AND period_month=2;
  IF v_outstanding <> 60.00 OR v_certified <> 0 THEN
    RAISE EXCEPTION 'Full correction must restore the receivable; found outstanding %, certified %',v_outstanding,v_certified;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.withholding_tax_receipts
     WHERE id=v_receipt AND journal_entry_id=v_original_journal AND tax_amount=10.00
       AND certificate_reference='CERT-CORRECT-001'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.ledger_entries
     WHERE id=v_original_journal AND entry_type='withholding_tax_receipt' AND amount=10.00
  ) THEN
    RAISE EXCEPTION 'Original certificate evidence or its journal was modified or removed';
  END IF;

  v_rejected := false;
  BEGIN
    PERFORM public.correct_withholding_tax_receipt(v_receipt,'Attempt duplicate correction');
  EXCEPTION WHEN unique_violation THEN
    v_rejected := true;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'A certificate must not be corrected more than once';
  END IF;

  SELECT id INTO v_remittance
    FROM public.claims_settlement_remittances
   WHERE settlement_period_id=v_period AND entry_source='remittance'
   ORDER BY created_at DESC LIMIT 1;
  v_rejected := false;
  BEGIN
    PERFORM public.reverse_claims_settlement_remittance(v_remittance,'Attempt advice reversal after certificate correction');
  EXCEPTION WHEN SQLSTATE '55000' THEN
    v_rejected := true;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Advice reversal must remain blocked after a certificate correction';
  END IF;

  PERFORM public.record_withholding_tax_receipt(
    v_period,'CERT-CORRECT-REPLACEMENT-001','2026-03-02','2026-03-13',10.00,'Replacement certificate'
  );
  SELECT outstanding_amount,certified_withholding_tax_amount
    INTO v_outstanding,v_certified
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.wht_insurer_a')::uuid
     AND period_year=2026 AND period_month=2;
  IF v_outstanding <> 50.00 OR v_certified <> 10.00 THEN
    RAISE EXCEPTION 'Replacement certificate under a new reference must reduce AR once; found outstanding %, certified %',v_outstanding,v_certified;
  END IF;
END
$correction$;

-- Facility B cannot read Facility A's receipt or record a receipt against its period.
SELECT set_config('request.jwt.claim.sub',current_setting('test.wht_user_b'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('test.wht_user_b'),'role','authenticated')::text,true);

DO $isolation$
DECLARE
  v_count integer;
BEGIN
  SELECT count(*) INTO v_count
    FROM public.withholding_tax_receipts
   WHERE facility_id=current_setting('test.wht_facility_a')::uuid;
  IF v_count <> 0 THEN RAISE EXCEPTION 'Facility B can read Facility A certificate receipts'; END IF;

  SELECT count(*) INTO v_count
    FROM public.claims_outstanding_periods
   WHERE insurance_company_id=current_setting('test.wht_insurer_a')::uuid;
  IF v_count <> 0 THEN RAISE EXCEPTION 'Facility B can read Facility A outstanding claims'; END IF;

  BEGIN
    PERFORM public.record_withholding_tax_receipt(
      current_setting('test.wht_period_a')::uuid,
      'CROSS-FACILITY-001','2026-02-01','2026-02-14',1.00,'Must be denied'
    );
    RAISE EXCEPTION 'Facility B recorded a certificate against Facility A period';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END
$isolation$;

ROLLBACK;
