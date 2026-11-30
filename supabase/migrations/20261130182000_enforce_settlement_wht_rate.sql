-- Enforce the facility-approved WHT rate at the database boundary.
-- The UI reads the same rate, but direct REST clients must not be able to
-- submit a different rate or alter the period's historical rate snapshot.

CREATE OR REPLACE FUNCTION security_internal.enforce_claims_settlement_wht_rate()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_expected_rate NUMERIC;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_expected_rate := security_internal.configured_withholding_tax_rate(NEW.facility_id);

    IF NEW.withholding_tax_rate IS DISTINCT FROM v_expected_rate THEN
      RAISE EXCEPTION
        'Settlement WHT rate must match the approved facility rate (%). Refresh the rate and retry.',
        v_expected_rate
        USING ERRCODE = '22023';
    END IF;

    RETURN NEW;
  END IF;

  IF NEW.facility_id IS DISTINCT FROM OLD.facility_id THEN
    RAISE EXCEPTION 'A settlement period cannot be moved to another facility.'
      USING ERRCODE = '22023';
  END IF;

  IF NEW.withholding_tax_rate IS DISTINCT FROM OLD.withholding_tax_rate THEN
    RAISE EXCEPTION 'The approved WHT rate snapshot cannot be changed after a settlement period is created.'
      USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION security_internal.enforce_claims_settlement_wht_rate() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.enforce_claims_settlement_wht_rate() TO authenticated;

DROP TRIGGER IF EXISTS claims_settlement_wht_rate_guard ON public.claims_settlement_periods;
CREATE TRIGGER claims_settlement_wht_rate_guard
  BEFORE INSERT OR UPDATE OF facility_id, withholding_tax_rate
  ON public.claims_settlement_periods
  FOR EACH ROW
  EXECUTE FUNCTION security_internal.enforce_claims_settlement_wht_rate();

-- The client calculates the same value for preview, but the RPC must enforce it
-- independently so direct RPC callers cannot submit arbitrary actual WHT.
CREATE OR REPLACE FUNCTION public.record_claims_settlement_remittance(
  p_settlement_period_id UUID,
  p_advice_reference TEXT,
  p_advice_date DATE,
  p_receipt_date DATE,
  p_approved_gross_amount NUMERIC,
  p_rejected_amount NUMERIC,
  p_actual_withholding_tax NUMERIC,
  p_net_cash_received NUMERIC
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_period public.claims_settlement_periods%ROWTYPE;
  v_entry_id UUID;
  v_reference TEXT := NULLIF(btrim(p_advice_reference), '');
  v_approved NUMERIC(14,2);
  v_rejected NUMERIC(14,2);
  v_actual_wht NUMERIC(14,2);
  v_net_cash NUMERIC(14,2);
  v_expected_actual_wht NUMERIC(14,2);
  v_latest_receipt DATE;
  v_latest_reference TEXT;
  v_latest_advice_date DATE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required.';
  END IF;
  IF v_reference IS NULL OR p_advice_date IS NULL
    OR p_approved_gross_amount IS NULL OR p_rejected_amount IS NULL
    OR p_actual_withholding_tax IS NULL OR p_net_cash_received IS NULL THEN
    RAISE EXCEPTION 'Advice reference, advice date and all four advice amounts are required.';
  END IF;
  IF p_approved_gross_amount < 0 OR p_rejected_amount < 0
    OR p_actual_withholding_tax < 0 OR p_net_cash_received < 0 THEN
    RAISE EXCEPTION 'Remittance amounts must be non-negative.';
  END IF;
  IF (p_net_cash_received > 0 OR p_actual_withholding_tax > 0) AND p_receipt_date IS NULL THEN
    RAISE EXCEPTION 'Actual receipt date is required when net cash was received.';
  END IF;

  SELECT * INTO v_period
  FROM public.claims_settlement_periods
  WHERE id = p_settlement_period_id
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Settlement period was not found.'; END IF;
  IF NOT public.user_has_facility_access(v_period.facility_id)
    OR NOT (
      public.current_user_has_permission('payments.write')
      OR public.current_user_has_permission('claims.settlement.write')
    ) THEN
    RAISE EXCEPTION 'You do not have permission to record advice for this facility.';
  END IF;

  IF v_period.withholding_tax_rate IS NULL
    OR v_period.withholding_tax_rate < 0
    OR v_period.withholding_tax_rate > 100 THEN
    RAISE EXCEPTION 'The settlement period does not contain a valid approved WHT rate.';
  END IF;

  -- Calculate from the exact two-decimal amount that the remittance table stores.
  v_approved := p_approved_gross_amount::NUMERIC(14,2);
  v_expected_actual_wht := round(
    v_approved * v_period.withholding_tax_rate / 100,
    2
  );

  IF p_actual_withholding_tax IS DISTINCT FROM v_expected_actual_wht THEN
    RAISE EXCEPTION
      'Actual WHT must equal the approved gross multiplied by the saved facility rate (%). Expected %, received %.',
      v_period.withholding_tax_rate,
      v_expected_actual_wht,
      p_actual_withholding_tax
      USING ERRCODE = '22023';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.claims_settlement_remittances r
    WHERE r.settlement_period_id = p_settlement_period_id
      AND lower(btrim(r.advice_reference)) = lower(v_reference)
  ) THEN
    RAISE EXCEPTION 'This advice reference has already been recorded for the claims period.';
  END IF;

  INSERT INTO public.claims_settlement_remittances (
    settlement_period_id, advice_reference, advice_date, receipt_date,
    approved_gross_amount, rejected_amount, actual_withholding_tax,
    net_cash_received, entry_source, created_by
  ) VALUES (
    p_settlement_period_id, v_reference, p_advice_date, p_receipt_date,
    v_approved, p_rejected_amount, p_actual_withholding_tax,
    p_net_cash_received, 'remittance', auth.uid()
  )
  RETURNING id INTO v_entry_id;

  SELECT
    CASE WHEN bool_or(approved_gross_amount IS NULL) THEN NULL ELSE sum(approved_gross_amount) END,
    CASE WHEN bool_or(rejected_amount IS NULL) THEN NULL ELSE sum(rejected_amount) END,
    CASE WHEN bool_or(actual_withholding_tax IS NULL) THEN NULL ELSE sum(actual_withholding_tax) END,
    CASE WHEN bool_or(net_cash_received IS NULL) THEN NULL ELSE sum(net_cash_received) END,
    max(receipt_date)
  INTO v_approved, v_rejected, v_actual_wht, v_net_cash, v_latest_receipt
  FROM public.claims_settlement_remittances
  WHERE settlement_period_id = p_settlement_period_id;

  SELECT advice_reference, advice_date
  INTO v_latest_reference, v_latest_advice_date
  FROM public.claims_settlement_remittances
  WHERE settlement_period_id = p_settlement_period_id
  ORDER BY created_at DESC, id DESC
  LIMIT 1;

  UPDATE public.claims_settlement_periods
  SET approved_gross_amount = v_approved,
      rejection_amount = v_rejected,
      actual_withholding_tax = v_actual_wht,
      payment_received = v_net_cash,
      actual_receipt_date = v_latest_receipt,
      payment_advice_reference = v_latest_reference,
      payment_advice_date = v_latest_advice_date,
      settlement_status = CASE WHEN v_approved IS NULL OR v_rejected IS NULL OR v_actual_wht IS NULL OR v_net_cash IS NULL THEN 'awaiting_payment' ELSE 'payment_advice_received' END,
      confirmed_by = NULL,
      confirmed_at = NULL,
      updated_at = now()
  WHERE id = p_settlement_period_id;

  RETURN v_entry_id;
END;
$$;

REVOKE ALL ON FUNCTION public.record_claims_settlement_remittance(
  UUID, TEXT, DATE, DATE, NUMERIC, NUMERIC, NUMERIC, NUMERIC
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_claims_settlement_remittance(
  UUID, TEXT, DATE, DATE, NUMERIC, NUMERIC, NUMERIC, NUMERIC
) TO authenticated;

COMMENT ON FUNCTION public.record_claims_settlement_remittance(
  UUID, TEXT, DATE, DATE, NUMERIC, NUMERIC, NUMERIC, NUMERIC
) IS
  'Appends insurer payment advice after validating actual WHT against approved gross and the immutable facility-approved rate snapshot on the originating settlement period.';
