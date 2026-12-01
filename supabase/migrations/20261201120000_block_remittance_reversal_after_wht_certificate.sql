-- Prevent settlement advice reversal after certificate-backed WHT has been posted.
-- A certificate journal credits Accounts Receivable independently of the advice event.
-- Reversing the advice after certification would detach that credit from its confirmed WHT basis.

CREATE OR REPLACE FUNCTION public.reverse_claims_settlement_remittance(
  p_remittance_id UUID,
  p_correction_reason TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_period public.claims_settlement_periods%ROWTYPE;
  v_original public.claims_settlement_remittances%ROWTYPE;
  v_reversal_id UUID;
  v_reason TEXT := NULLIF(btrim(p_correction_reason), '');
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication is required.'; END IF;
  IF v_reason IS NULL OR length(v_reason) > 1000 THEN
    RAISE EXCEPTION 'A correction reason of 1 to 1000 characters is required.';
  END IF;

  SELECT p.* INTO v_period
  FROM public.claims_settlement_periods p
  JOIN public.claims_settlement_remittances r ON r.settlement_period_id = p.id
  WHERE r.id = p_remittance_id
  FOR UPDATE OF p;
  IF NOT FOUND THEN RAISE EXCEPTION 'Settlement period or remittance was not found.'; END IF;
  IF NOT public.user_has_facility_access(v_period.facility_id)
    OR NOT (public.current_user_has_permission('payments.write')
      OR public.current_user_has_permission('claims.settlement.write')) THEN
    RAISE EXCEPTION 'You do not have permission to correct advice for this facility.';
  END IF;

  SELECT * INTO v_original
  FROM public.claims_settlement_remittances
  WHERE id = p_remittance_id
  FOR UPDATE;
  IF v_original.entry_source <> 'remittance' THEN
    RAISE EXCEPTION 'Only newly recorded remittance events can be reversed.';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.claims_settlement_remittances
    WHERE entry_source = 'reversal' AND reversal_of_id = p_remittance_id
  ) THEN
    RAISE EXCEPTION 'This remittance has already been reversed.';
  END IF;

  -- Once any certificate is recorded for the period, its tax-credit journal
  -- depends on the period's confirmed actual WHT. Freeze advice reversals until
  -- a dedicated certificate/journal correction workflow exists.
  IF EXISTS (
    SELECT 1
    FROM public.withholding_tax_receipts receipt
    WHERE receipt.settlement_period_id = v_original.settlement_period_id
  ) THEN
    RAISE EXCEPTION
      'Remittance advice cannot be reversed after a WHT certificate has been recorded for this claims period. Resolve the certificate through an approved accounting correction workflow.'
      USING ERRCODE = '55000';
  END IF;

  INSERT INTO public.claims_settlement_remittances (
    settlement_period_id, advice_reference, advice_date, receipt_date,
    approved_gross_amount, rejected_amount, actual_withholding_tax,
    net_cash_received, entry_source, reversal_of_id, correction_reason, created_by
  ) VALUES (
    v_original.settlement_period_id,
    'REVERSAL-' || v_original.id::text,
    v_original.advice_date,
    v_original.receipt_date,
    v_original.approved_gross_amount,
    v_original.rejected_amount,
    v_original.actual_withholding_tax,
    v_original.net_cash_received,
    'reversal',
    v_original.id,
    v_reason,
    auth.uid()
  )
  RETURNING id INTO v_reversal_id;

  PERFORM public.refresh_claims_settlement_period_totals(v_original.settlement_period_id);
  RETURN v_reversal_id;
END;
$$;

REVOKE ALL ON FUNCTION public.reverse_claims_settlement_remittance(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reverse_claims_settlement_remittance(UUID, TEXT) TO authenticated;

COMMENT ON FUNCTION public.reverse_claims_settlement_remittance(UUID, TEXT) IS
  'Appends an immutable compensating advice event. Reversal is blocked once a WHT certificate receipt exists for the period, until a coordinated certificate and journal correction workflow is available.';
