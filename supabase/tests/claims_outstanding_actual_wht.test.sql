DO $test$
DECLARE
  v_definition TEXT;
  v_outstanding_expression TEXT;
BEGIN
  SELECT lower(pg_get_viewdef('public.claims_outstanding_periods'::regclass, true))
    INTO v_definition;

  -- Inspect only the final SELECT expression for outstanding_amount. The
  -- view intentionally still exposes provisional and advice WHT as columns.
  v_outstanding_expression := substring(
    v_definition FROM position('greatest(' IN v_definition)
  );

  IF position('- certified_withholding_tax_amount' IN v_outstanding_expression) = 0
     OR position('- actual_withholding_tax_amount' IN v_outstanding_expression) > 0
     OR position('- provisional_withholding_tax_amount' IN v_outstanding_expression) > 0
     OR position('withholding_tax_receipts' IN v_definition) = 0
     OR position('provisional_withholding_tax_amount' IN v_definition) = 0
     OR position('actual_withholding_tax_amount' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Only WHT certificates received may reduce outstanding; provisional and advice WHT must remain separately visible';
  END IF;
END;
$test$;
