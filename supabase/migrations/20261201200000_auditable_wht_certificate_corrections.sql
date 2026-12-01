-- Append-only, full-value corrections for erroneous insurer WHT certificates.
-- Original receipt evidence and its journal are never edited or deleted. A correction
-- posts the exact opposite journal and restores the insurer receivable; a replacement
-- certificate must be captured under a new facility-wide unique reference.

CREATE TABLE IF NOT EXISTS public.withholding_tax_receipt_corrections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  receipt_id uuid NOT NULL UNIQUE REFERENCES public.withholding_tax_receipts(id) ON DELETE RESTRICT,
  facility_id uuid NOT NULL REFERENCES public.facilities(id) ON DELETE RESTRICT,
  insurance_company_id uuid NOT NULL REFERENCES public.insurance_companies(id) ON DELETE RESTRICT,
  settlement_period_id uuid NOT NULL REFERENCES public.claims_settlement_periods(id) ON DELETE RESTRICT,
  correction_amount numeric(14,2) NOT NULL CHECK (correction_amount > 0 AND correction_amount = round(correction_amount, 2)),
  correction_reason text NOT NULL CHECK (length(btrim(correction_reason)) BETWEEN 1 AND 1000),
  journal_entry_id uuid NOT NULL UNIQUE REFERENCES public.ledger_entries(id) ON DELETE RESTRICT,
  corrected_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT DEFAULT auth.uid(),
  corrected_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS withholding_tax_receipt_corrections_facility_period_idx
  ON public.withholding_tax_receipt_corrections (facility_id, settlement_period_id, corrected_at DESC);

ALTER TABLE public.withholding_tax_receipt_corrections ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS withholding_tax_receipt_corrections_read ON public.withholding_tax_receipt_corrections;
CREATE POLICY withholding_tax_receipt_corrections_read
  ON public.withholding_tax_receipt_corrections
  FOR SELECT TO authenticated
  USING (
    security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('payments.read')
      OR security_internal.current_user_has_permission('ledger.read')
    )
  );

REVOKE ALL ON TABLE public.withholding_tax_receipt_corrections FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.withholding_tax_receipt_corrections TO authenticated;

CREATE OR REPLACE FUNCTION public.prevent_withholding_tax_receipt_correction_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION 'WHT certificate corrections are append-only and cannot be changed or deleted.';
END;
$$;

DROP TRIGGER IF EXISTS withholding_tax_receipt_corrections_immutable ON public.withholding_tax_receipt_corrections;
CREATE TRIGGER withholding_tax_receipt_corrections_immutable
  BEFORE UPDATE OR DELETE ON public.withholding_tax_receipt_corrections
  FOR EACH ROW EXECUTE FUNCTION public.prevent_withholding_tax_receipt_correction_mutation();
REVOKE ALL ON FUNCTION public.prevent_withholding_tax_receipt_correction_mutation() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.correct_withholding_tax_receipt(
  p_receipt_id uuid,
  p_correction_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor uuid := (SELECT auth.uid());
  v_receipt public.withholding_tax_receipts%ROWTYPE;
  v_period public.claims_settlement_periods%ROWTYPE;
  v_reason text := NULLIF(pg_catalog.btrim(p_correction_reason), '');
  v_journal_id uuid;
  v_correction_id uuid;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required to correct a WHT certificate.' USING ERRCODE = '42501';
  END IF;
  IF NOT security_internal.current_user_has_permission('payments.write')
     AND NOT security_internal.current_user_has_permission('ledger.write') THEN
    RAISE EXCEPTION 'Payment write or ledger write permission is required.' USING ERRCODE = '42501';
  END IF;
  IF p_receipt_id IS NULL OR v_reason IS NULL OR length(v_reason) > 1000 THEN
    RAISE EXCEPTION 'A receipt and a correction reason of 1 to 1000 characters are required.' USING ERRCODE = '22023';
  END IF;

  -- Read the immutable receipt key first, then lock period before receipt.
  -- This matches record_withholding_tax_receipt's lock order and avoids deadlocks.
  SELECT * INTO v_receipt
    FROM public.withholding_tax_receipts
   WHERE id = p_receipt_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The WHT certificate receipt was not found.' USING ERRCODE = 'P0002';
  END IF;

  SELECT * INTO v_period
    FROM public.claims_settlement_periods
   WHERE id = v_receipt.settlement_period_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The related claims settlement period was not found.' USING ERRCODE = 'P0002';
  END IF;

  SELECT * INTO v_receipt
    FROM public.withholding_tax_receipts
   WHERE id = p_receipt_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The WHT certificate receipt was not found.' USING ERRCODE = 'P0002';
  END IF;
  IF v_period.facility_id <> v_receipt.facility_id
     OR v_period.insurance_company_id <> v_receipt.insurance_company_id THEN
    RAISE EXCEPTION 'The certificate facility and insurer do not match its settlement period.' USING ERRCODE = '23514';
  END IF;
  IF NOT security_internal.user_has_facility_access(v_receipt.facility_id) THEN
    RAISE EXCEPTION 'Active membership in the certificate facility is required.' USING ERRCODE = '42501';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.withholding_tax_receipt_corrections c
     WHERE c.receipt_id = v_receipt.id
  ) THEN
    RAISE EXCEPTION 'This WHT certificate has already been corrected.' USING ERRCODE = '23505';
  END IF;

  -- Full correction only: partial correction would leave ambiguous certificate
  -- evidence and is intentionally not supported in this first controlled release.
  INSERT INTO public.ledger_entries (
    facility_id, account_debit, account_credit, amount, reference,
    description, insurance_company_id, claim_month, claim_year, entry_type, entry_date
  ) VALUES (
    v_receipt.facility_id,
    'Accounts Receivable',
    'Withholding Tax Receivable',
    v_receipt.tax_amount,
    'WHT-CERT-CORRECTION:' || v_receipt.id::text,
    'Reverse certificate-backed WHT credit: ' || v_receipt.certificate_reference || '. Reason: ' || v_reason,
    v_receipt.insurance_company_id,
    EXTRACT(MONTH FROM v_period.period_start)::integer,
    EXTRACT(YEAR FROM v_period.period_start)::integer,
    'withholding_tax_receipt_correction',
    CURRENT_DATE
  )
  RETURNING id INTO v_journal_id;

  INSERT INTO public.withholding_tax_receipt_corrections (
    receipt_id, facility_id, insurance_company_id, settlement_period_id,
    correction_amount, correction_reason, journal_entry_id, corrected_by
  ) VALUES (
    v_receipt.id, v_receipt.facility_id, v_receipt.insurance_company_id,
    v_receipt.settlement_period_id, v_receipt.tax_amount, v_reason, v_journal_id, v_actor
  )
  RETURNING id INTO v_correction_id;

  RETURN v_correction_id;
END;
$$;

REVOKE ALL ON FUNCTION public.correct_withholding_tax_receipt(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.correct_withholding_tax_receipt(uuid, text) TO authenticated;

COMMENT ON FUNCTION public.correct_withholding_tax_receipt(uuid, text) IS
  'Fully reverses an erroneous immutable WHT certificate receipt with a compensating Dr Accounts Receivable / Cr Withholding Tax Receivable journal and append-only correction evidence.';

-- Recreate the original receipt RPC with correction-aware remaining capacity.
CREATE OR REPLACE FUNCTION public.record_withholding_tax_receipt(
  p_settlement_period_id UUID,
  p_certificate_reference TEXT,
  p_certificate_date DATE,
  p_received_date DATE,
  p_tax_amount NUMERIC,
  p_notes TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor UUID := (SELECT auth.uid());
  v_period public.claims_settlement_periods%ROWTYPE;
  v_recorded NUMERIC(14,2);
  v_corrected NUMERIC(14,2);
  v_provisional NUMERIC(14,2);
  v_journal_id UUID;
  v_receipt_id UUID;
  v_reversal_reference TEXT;
  v_reference TEXT := NULLIF(pg_catalog.btrim(p_certificate_reference), '');
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required to record a withholding-tax certificate.'
      USING ERRCODE = '42501';
  END IF;
  IF NOT security_internal.current_user_has_permission('payments.write')
     AND NOT security_internal.current_user_has_permission('ledger.write') THEN
    RAISE EXCEPTION 'Payment write or ledger write permission is required.'
      USING ERRCODE = '42501';
  END IF;
  IF p_settlement_period_id IS NULL
     OR v_reference IS NULL
     OR length(v_reference) > 160
     OR p_certificate_date IS NULL
     OR p_received_date IS NULL
     OR p_certificate_date > p_received_date
     OR p_tax_amount IS NULL
     OR p_tax_amount <= 0
     OR p_tax_amount <> round(p_tax_amount, 2)
     OR p_tax_amount::TEXT IN ('NaN', 'Infinity', '-Infinity') THEN
    RAISE EXCEPTION 'Enter a certificate reference, certificate date, receipt date and a positive tax amount to two decimal places.'
      USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_period
    FROM public.claims_settlement_periods
   WHERE id = p_settlement_period_id
   FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The selected claims settlement period does not exist.'
      USING ERRCODE = 'P0002';
  END IF;
  IF NOT security_internal.user_has_facility_access(v_period.facility_id) THEN
    RAISE EXCEPTION 'Active membership in the settlement facility is required.'
      USING ERRCODE = '42501';
  END IF;
  IF v_period.period_type <> 'month'
     OR v_period.period_start <> date_trunc('month', v_period.period_start)::DATE
     OR v_period.period_end <> (date_trunc('month', v_period.period_start) + INTERVAL '1 month - 1 day')::DATE
     OR v_period.settlement_status NOT IN ('payment_advice_received', 'reconciled')
     OR v_period.actual_withholding_tax IS NULL THEN
    RAISE EXCEPTION 'A certificate can only be recorded against a monthly period with confirmed insurer payment advice and actual WHT.'
      USING ERRCODE = '55000';
  END IF;

  SELECT COALESCE(sum(r.tax_amount), 0)
    INTO v_recorded
    FROM public.withholding_tax_receipts r
   WHERE r.settlement_period_id = v_period.id;

  SELECT COALESCE(sum(c.correction_amount), 0)
    INTO v_corrected
    FROM public.withholding_tax_receipt_corrections c
   WHERE c.settlement_period_id = v_period.id;

  IF v_recorded - v_corrected + p_tax_amount > v_period.actual_withholding_tax THEN
    RAISE EXCEPTION 'The certificate amount exceeds the unreceipted confirmed WHT for this claims period.'
      USING ERRCODE = '22023';
  END IF;

  -- The earlier monthly-claim workflow posted provisional WHT as
  -- Dr WHT Expense / Cr WHT Payable. On the first received certificate,
  -- reverse that estimate once; it is not a company tax expense.
  v_reversal_reference := 'WHT-PROVISIONAL-REVERSAL:' || v_period.id::TEXT;
  IF NOT EXISTS (
    SELECT 1 FROM public.ledger_entries
     WHERE reference = v_reversal_reference
       AND entry_type = 'withholding_tax_provisional_reversal'
  ) THEN
    SELECT COALESCE(sum(amount), 0)
      INTO v_provisional
      FROM public.ledger_entries
     WHERE facility_id = v_period.facility_id
       AND insurance_company_id = v_period.insurance_company_id
       AND claim_year = EXTRACT(YEAR FROM v_period.period_start)::INTEGER
       AND claim_month = EXTRACT(MONTH FROM v_period.period_start)::INTEGER
       AND account_debit = 'WHT Expense'
       AND account_credit = 'WHT Payable'
       AND entry_type = 'withholding_tax';

    IF v_provisional > 0 THEN
      INSERT INTO public.ledger_entries (
        facility_id, account_debit, account_credit, amount, reference,
        description, insurance_company_id, claim_month, claim_year, entry_type, entry_date
      ) VALUES (
        v_period.facility_id, 'WHT Payable', 'WHT Expense', v_provisional,
        v_reversal_reference,
        'Reverse provisional WHT estimate when insurer tax certificate is received',
        v_period.insurance_company_id,
        EXTRACT(MONTH FROM v_period.period_start)::INTEGER,
        EXTRACT(YEAR FROM v_period.period_start)::INTEGER,
        'withholding_tax_provisional_reversal',
        p_received_date
      );
    END IF;
  END IF;

  -- Insurer-paid WHT settles part of the insurer receivable and creates a
  -- recoverable tax-credit asset. No cash/bank account is affected.
  INSERT INTO public.ledger_entries (
    facility_id, account_debit, account_credit, amount, reference,
    description, insurance_company_id, claim_month, claim_year, entry_type, entry_date
  ) VALUES (
    v_period.facility_id, 'Withholding Tax Receivable', 'Accounts Receivable', p_tax_amount,
    'WHT-CERT:' || v_reference,
    'Insurer-paid withholding tax recognised from certificate ' || v_reference,
    v_period.insurance_company_id,
    EXTRACT(MONTH FROM v_period.period_start)::INTEGER,
    EXTRACT(YEAR FROM v_period.period_start)::INTEGER,
    'withholding_tax_receipt',
    p_received_date
  )
  RETURNING id INTO v_journal_id;

  INSERT INTO public.withholding_tax_receipts (
    facility_id, insurance_company_id, settlement_period_id,
    certificate_reference, certificate_date, received_date,
    tax_amount, notes, journal_entry_id, created_by
  ) VALUES (
    v_period.facility_id, v_period.insurance_company_id, v_period.id,
    v_reference, p_certificate_date, p_received_date,
    p_tax_amount, NULLIF(pg_catalog.btrim(p_notes), ''), v_journal_id, v_actor
  )
  RETURNING id INTO v_receipt_id;

  RETURN v_receipt_id;
END;
$$;


REVOKE ALL ON FUNCTION public.record_withholding_tax_receipt(UUID, TEXT, DATE, DATE, NUMERIC, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_withholding_tax_receipt(UUID, TEXT, DATE, DATE, NUMERIC, TEXT) TO authenticated;

-- Correction journals are protected from direct authenticated inserts and later
-- edits/deletes just like the original certificate and provisional reversal journals.
DROP POLICY IF EXISTS ledger_entries_facility_insert ON public.ledger_entries;
CREATE POLICY ledger_entries_facility_insert
  ON public.ledger_entries
  FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('ledger.write')
    AND COALESCE(entry_type, '') NOT IN (
      'withholding_tax_receipt',
      'withholding_tax_provisional_reversal',
      'withholding_tax_receipt_correction'
    )
  );

CREATE OR REPLACE FUNCTION public.prevent_certified_wht_ledger_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF OLD.entry_type IN ('withholding_tax_receipt', 'withholding_tax_provisional_reversal', 'withholding_tax_receipt_correction')
     OR (
       TG_OP = 'UPDATE'
       AND NEW.entry_type IN ('withholding_tax_receipt', 'withholding_tax_provisional_reversal', 'withholding_tax_receipt_correction')
     ) THEN
    RAISE EXCEPTION 'Certified WHT ledger postings and their corrections are immutable.';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.prevent_certified_wht_ledger_mutation() FROM PUBLIC, anon, authenticated;

-- Correct only the certificate-backed portion of the receivable. Advice-confirmed
-- and provisional WHT remain separately visible and never reduce AR by themselves.
CREATE OR REPLACE VIEW public.claims_outstanding_periods
WITH (security_invoker = true)
AS
WITH claim_transaction_periods AS (
  SELECT
    c.insurance_company_id,
    c.claim_year AS period_year,
    c.claim_month AS period_month,
    -- Submitted gross includes every claim that was submitted, including
    -- amounts later rejected. Rejections are reported separately, not removed
    -- from the original submission denominator.
    sum(COALESCE(c.claim_amount, 0::numeric)) AS submitted_amount,
    sum(
      CASE
        WHEN lower(COALESCE(c.status, ''::text)) = 'rejected'::text
          THEN COALESCE(c.claim_amount, 0::numeric)
        ELSE 0::numeric
      END
    ) AS rejected_amount
  FROM public.claims c
  WHERE c.claim_year IS NOT NULL
    AND c.claim_month BETWEEN 1 AND 12
  GROUP BY c.insurance_company_id, c.claim_year, c.claim_month
),
settlement_submission_periods AS (
  SELECT
    s.insurance_company_id,
    EXTRACT(YEAR FROM s.period_start)::integer AS period_year,
    EXTRACT(MONTH FROM s.period_start)::integer AS period_month,
    sum(s.total_claims_submitted) AS submitted_amount,
    sum(COALESCE(s.rejection_amount, 0::numeric)) AS rejected_amount,
    CASE WHEN bool_or(s.approved_gross_amount IS NULL) THEN NULL ELSE sum(s.approved_gross_amount) END AS approved_gross_amount,
    count(*) AS settlement_period_count
  FROM public.claims_settlement_periods s
  WHERE s.period_type = 'month'
    AND s.period_start = date_trunc('month', s.period_start)::date
    AND s.period_end = (date_trunc('month', s.period_start) + interval '1 month - 1 day')::date
  GROUP BY s.insurance_company_id, EXTRACT(YEAR FROM s.period_start), EXTRACT(MONTH FROM s.period_start)
),
claim_periods AS (
  SELECT
    COALESCE(sp.insurance_company_id, cp.insurance_company_id) AS insurance_company_id,
    COALESCE(sp.period_year, cp.period_year) AS period_year,
    COALESCE(sp.period_month, cp.period_month) AS period_month,
    CASE WHEN COALESCE(sp.settlement_period_count, 0) > 0
      THEN COALESCE(sp.submitted_amount, 0::numeric)
      ELSE COALESCE(cp.submitted_amount, 0::numeric)
    END AS submitted_amount,
    CASE WHEN COALESCE(sp.settlement_period_count, 0) > 0
      THEN COALESCE(sp.rejected_amount, 0::numeric)
      ELSE COALESCE(cp.rejected_amount, 0::numeric)
    END AS rejected_amount,
    CASE WHEN COALESCE(sp.settlement_period_count, 0) > 0
      THEN sp.approved_gross_amount
      ELSE NULL::numeric
    END AS approved_gross_amount
  FROM settlement_submission_periods sp
  FULL OUTER JOIN claim_transaction_periods cp
    USING (insurance_company_id, period_year, period_month)
),
payment_table_periods AS (
  SELECT
    COALESCE(c.insurance_company_id, p.insurance_company_id) AS insurance_company_id,
    COALESCE(c.claim_year, p.claim_year) AS period_year,
    COALESCE(c.claim_month, p.claim_month) AS period_month,
    sum(COALESCE(p.amount_paid, 0::numeric)) AS paid_amount,
    count(*) AS payment_entry_count
  FROM public.payments p
  LEFT JOIN public.claims c ON c.id = p.claim_id
  WHERE COALESCE(c.claim_year, p.claim_year) IS NOT NULL
    AND COALESCE(c.claim_month, p.claim_month) BETWEEN 1 AND 12
  GROUP BY
    COALESCE(c.insurance_company_id, p.insurance_company_id),
    COALESCE(c.claim_year, p.claim_year),
    COALESCE(c.claim_month, p.claim_month)
),
settlement_cash_periods AS (
  SELECT
    s.insurance_company_id,
    EXTRACT(YEAR FROM s.period_start)::integer AS period_year,
    EXTRACT(MONTH FROM s.period_start)::integer AS period_month,
    sum(COALESCE(s.payment_received, 0::numeric))
      FILTER (WHERE s.settlement_status IN ('payment_advice_received', 'reconciled') AND s.payment_received IS NOT NULL AND s.actual_withholding_tax IS NOT NULL) AS paid_amount,
    count(*) FILTER (
      WHERE s.settlement_status IN ('payment_advice_received', 'reconciled')
        AND s.payment_received IS NOT NULL
        AND s.actual_withholding_tax IS NOT NULL
    ) AS settlement_payment_entry_count
  FROM public.claims_settlement_periods s
  WHERE s.period_type = 'month'
    AND s.period_start = date_trunc('month', s.period_start)::date
    AND s.period_end = (date_trunc('month', s.period_start) + interval '1 month - 1 day')::date
  GROUP BY s.insurance_company_id, EXTRACT(YEAR FROM s.period_start), EXTRACT(MONTH FROM s.period_start)
),
payment_periods AS (
  SELECT
    COALESCE(sc.insurance_company_id, pt.insurance_company_id) AS insurance_company_id,
    COALESCE(sc.period_year, pt.period_year) AS period_year,
    COALESCE(sc.period_month, pt.period_month) AS period_month,
    CASE
      WHEN COALESCE(sc.settlement_payment_entry_count, 0) > 0
        THEN COALESCE(sc.paid_amount, 0::numeric)
      ELSE COALESCE(pt.paid_amount, 0::numeric)
    END AS paid_amount,
    CASE
      WHEN COALESCE(sc.settlement_payment_entry_count, 0) > 0
        THEN COALESCE(sc.settlement_payment_entry_count, 0)
      ELSE COALESCE(pt.payment_entry_count, 0)
    END AS payment_entry_count
  FROM settlement_cash_periods sc
  FULL OUTER JOIN payment_table_periods pt
    USING (insurance_company_id, period_year, period_month)
),
tax_table_periods AS (
  SELECT
    t.insurance_company_id,
    t.year AS period_year,
    t.month AS period_month,
    sum(COALESCE(t.tax_amount, 0::numeric))
      FILTER (WHERE t.is_actual = false) AS provisional_withholding_tax_amount,
    sum(COALESCE(t.tax_amount, 0::numeric))
      FILTER (WHERE t.is_actual = true) AS actual_withholding_tax_amount,
    count(*) FILTER (WHERE t.is_actual = true) AS actual_withholding_tax_entry_count,
    count(*) AS withholding_tax_entry_count
  FROM public.withholding_tax t
  WHERE t.year IS NOT NULL
    AND t.month BETWEEN 1 AND 12
  GROUP BY t.insurance_company_id, t.year, t.month
),
settlement_tax_periods AS (
  SELECT
    s.insurance_company_id,
    EXTRACT(YEAR FROM s.period_start)::integer AS period_year,
    EXTRACT(MONTH FROM s.period_start)::integer AS period_month,
    sum(COALESCE(s.provisional_withholding_tax, 0::numeric)) AS provisional_withholding_tax_amount,
    sum(COALESCE(s.actual_withholding_tax, 0::numeric))
      FILTER (WHERE s.settlement_status IN ('payment_advice_received', 'reconciled')) AS actual_withholding_tax_amount,
    count(*) FILTER (
      WHERE s.settlement_status IN ('payment_advice_received', 'reconciled')
        AND s.actual_withholding_tax IS NOT NULL
    ) AS actual_withholding_tax_entry_count,
    count(*) AS settlement_period_count
  FROM public.claims_settlement_periods s
  WHERE s.period_type = 'month'
    AND s.period_start = date_trunc('month', s.period_start)::date
    AND s.period_end = (date_trunc('month', s.period_start) + interval '1 month - 1 day')::date
  GROUP BY s.insurance_company_id, EXTRACT(YEAR FROM s.period_start), EXTRACT(MONTH FROM s.period_start)
),
tax_periods AS (
  SELECT
    COALESCE(st.insurance_company_id, tt.insurance_company_id) AS insurance_company_id,
    COALESCE(st.period_year, tt.period_year) AS period_year,
    COALESCE(st.period_month, tt.period_month) AS period_month,
    CASE
      WHEN COALESCE(st.settlement_period_count, 0) > 0
        THEN COALESCE(st.provisional_withholding_tax_amount, 0::numeric)
      ELSE COALESCE(tt.provisional_withholding_tax_amount, 0::numeric)
    END AS provisional_withholding_tax_amount,
    CASE
      WHEN COALESCE(st.actual_withholding_tax_entry_count, 0) > 0
        THEN COALESCE(st.actual_withholding_tax_amount, 0::numeric)
      ELSE COALESCE(tt.actual_withholding_tax_amount, 0::numeric)
    END AS actual_withholding_tax_amount,
    CASE
      WHEN COALESCE(st.actual_withholding_tax_entry_count, 0) > 0
        THEN st.actual_withholding_tax_entry_count
      ELSE COALESCE(tt.actual_withholding_tax_entry_count, 0)
    END AS actual_withholding_tax_entry_count,
    CASE
      WHEN COALESCE(st.settlement_period_count, 0) > 0
        THEN st.settlement_period_count
      ELSE COALESCE(tt.withholding_tax_entry_count, 0)
    END AS withholding_tax_entry_count
  FROM settlement_tax_periods st
  FULL OUTER JOIN tax_table_periods tt
    USING (insurance_company_id, period_year, period_month)
),
certified_tax_periods AS (
  SELECT
    p.insurance_company_id,
    EXTRACT(YEAR FROM p.period_start)::integer AS period_year,
    EXTRACT(MONTH FROM p.period_start)::integer AS period_month,
    sum(r.tax_amount - COALESCE(c.correction_amount, 0::numeric))::numeric AS certified_withholding_tax_amount,
    count(*) FILTER (WHERE c.id IS NULL)::integer AS certificate_entry_count
  FROM public.withholding_tax_receipts r
  JOIN public.claims_settlement_periods p
    ON p.id = r.settlement_period_id
  LEFT JOIN public.withholding_tax_receipt_corrections c
    ON c.receipt_id = r.id
  GROUP BY p.insurance_company_id, EXTRACT(YEAR FROM p.period_start), EXTRACT(MONTH FROM p.period_start)
),
periods AS (
  SELECT insurance_company_id, period_year, period_month FROM claim_periods
  UNION
  SELECT insurance_company_id, period_year, period_month FROM payment_periods
  UNION
  SELECT insurance_company_id, period_year, period_month FROM tax_periods
  UNION
  SELECT insurance_company_id, period_year, period_month FROM certified_tax_periods
),
period_values AS (
  SELECT
    p.insurance_company_id,
    p.period_year,
    p.period_month,
    COALESCE(cp.submitted_amount, 0::numeric) AS submitted_amount,
    COALESCE(cp.rejected_amount, 0::numeric) AS rejected_amount,
    cp.approved_gross_amount AS approved_gross_amount,
    COALESCE(pp.paid_amount, 0::numeric) AS paid_amount,
    COALESCE(tp.provisional_withholding_tax_amount, 0::numeric) AS provisional_withholding_tax_amount,
    COALESCE(tp.actual_withholding_tax_amount, 0::numeric) AS actual_withholding_tax_amount,
    COALESCE(tp.actual_withholding_tax_entry_count, 0)::integer AS actual_withholding_tax_entry_count,
    COALESCE(tp.withholding_tax_entry_count, 0)::integer AS withholding_tax_entry_count,
    COALESCE(pp.payment_entry_count, 0)::integer AS payment_entry_count,
    COALESCE(ct.certified_withholding_tax_amount, 0::numeric) AS certified_withholding_tax_amount,
    COALESCE(ct.certificate_entry_count, 0)::integer AS certificate_entry_count
  FROM periods p
  LEFT JOIN claim_periods cp USING (insurance_company_id, period_year, period_month)
  LEFT JOIN payment_periods pp USING (insurance_company_id, period_year, period_month)
  LEFT JOIN tax_periods tp USING (insurance_company_id, period_year, period_month)
  LEFT JOIN certified_tax_periods ct USING (insurance_company_id, period_year, period_month)
)
SELECT
  insurance_company_id,
  period_year,
  period_month,
  submitted_amount::numeric AS submitted_amount,
  rejected_amount::numeric AS rejected_amount,
  COALESCE(approved_gross_amount, GREATEST(submitted_amount - rejected_amount, 0::numeric))::numeric AS net_claim_amount,
  paid_amount::numeric AS paid_amount,
  certified_withholding_tax_amount::numeric AS withholding_tax_amount,
  GREATEST(
    COALESCE(approved_gross_amount, submitted_amount - rejected_amount) - paid_amount
      - certified_withholding_tax_amount,
    0::numeric
  )::numeric AS outstanding_amount,
  CASE
    WHEN payment_entry_count > 0
      AND actual_withholding_tax_entry_count > 0
      AND (actual_withholding_tax_amount = 0 OR certified_withholding_tax_amount >= actual_withholding_tax_amount)
      THEN 'actual'::text
    WHEN certified_withholding_tax_amount > 0 THEN 'partial'::text
    ELSE 'provisional'::text
  END AS outstanding_status,
  payment_entry_count,
  withholding_tax_entry_count,
  provisional_withholding_tax_amount::numeric AS provisional_withholding_tax_amount,
  actual_withholding_tax_amount::numeric AS actual_withholding_tax_amount,
  approved_gross_amount::numeric AS approved_gross_amount,
  CASE WHEN approved_gross_amount IS NULL THEN NULL::numeric
    ELSE round(submitted_amount - approved_gross_amount - rejected_amount, 2)
  END::numeric AS approval_variance,
  CASE WHEN approved_gross_amount IS NULL THEN NULL::numeric
    ELSE round(approved_gross_amount - paid_amount - certified_withholding_tax_amount, 2)
  END::numeric AS approved_unpaid_balance,
  certificate_entry_count::integer AS certificate_entry_count,
  certified_withholding_tax_amount::numeric AS certified_withholding_tax_amount
FROM period_values;


COMMENT ON VIEW public.claims_outstanding_periods IS
  'Insurer-period outstanding balances. Provisional and advice-confirmed actual WHT remain separate. Only net certificate-backed WHT receipts reduce Accounts Receivable; full append-only corrections restore the receivable without mutating original evidence.';
GRANT SELECT ON public.claims_outstanding_periods TO authenticated;

