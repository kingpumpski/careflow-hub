DO $test$
DECLARE
  v_definition TEXT;
  v_outstanding_match TEXT[];
  v_outstanding_expression TEXT;
BEGIN
  SELECT pg_get_viewdef('public.claims_outstanding_periods'::regclass, true)
    INTO v_definition;

  v_outstanding_match := regexp_match(
    v_definition,
    '(GREATEST\\(([^()]|\\([^()]*\\))*\\)::numeric AS outstanding_amount)',
    'i'
  );

  IF v_outstanding_match IS NULL THEN
    RAISE EXCEPTION 'Claims outstanding view must expose an explicit outstanding_amount expression';
  END IF;

  v_outstanding_expression := v_outstanding_match[1];
  IF position('certified_withholding_tax_amount' IN v_outstanding_expression) = 0
     OR position('provisional_withholding_tax_amount' IN v_outstanding_expression) > 0
     OR position('actual_withholding_tax_amount' IN v_outstanding_expression) > 0
     OR position('withholding_tax_receipts' IN v_definition) = 0
     OR position('provisional_withholding_tax_amount' IN v_definition) = 0
     OR position('actual_withholding_tax_amount' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Only WHT certificates received may reduce outstanding; provisional and advice WHT must remain separately visible';
  END IF;
END;
$test$;
