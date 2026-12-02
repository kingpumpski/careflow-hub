-- Keep settlement-period totals aligned with the active remittance ledger.
-- The previous RPC replacement aggregated every row, including compensating
-- reversal events. Reuse the canonical refresh helper, which signs reversals
-- and excludes reversed advice from latest receipt/reference fields.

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
  v_actual_entry NUMERIC(14,2);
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

  -- Preserve insurer-confirmed actual WHT as an external fact. The saved
  -- facility rate remains the provisional estimate, not a forced recalculation.
  v_approved := p_approved_gross_amount::NUMERIC(14,2);
  v_actual_entry := p_actual_withholding_tax::NUMERIC(14,2);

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
    v_approved, p_rejected_amount, v_actual_entry,
    p_net_cash_received, 'remittance', auth.uid()
  )
  RETURNING id INTO v_entry_id;

  -- The helper aggregates only active advice, applies signed compensating
  -- reversals, and refreshes the period's latest active receipt/advice fields.
  PERFORM public.refresh_claims_settlement_period_totals(p_settlement_period_id);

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
  'Appends insurer payment advice, preserves insurer-confirmed actual WHT, and recomputes period totals from active remittance events with compensating reversals excluded.';
