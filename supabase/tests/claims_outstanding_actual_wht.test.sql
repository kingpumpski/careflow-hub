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

  IF NOT EXISTS (
    SELECT 1 FROM pg_class
     WHERE oid = 'public.claims_outstanding_periods'::regclass
       AND reloptions @> ARRAY['security_invoker=true']
  ) THEN
    RAISE EXCEPTION 'Certificate-backed outstanding view must remain SECURITY INVOKER';
  END IF;

  IF EXISTS (
    SELECT required.column_name
    FROM (VALUES
      ('approved_gross_amount'),
      ('approval_variance'),
      ('approved_unpaid_balance'),
      ('certificate_entry_count'),
      ('certified_withholding_tax_amount'),
      ('provisional_withholding_tax_amount'),
      ('actual_withholding_tax_amount')
    ) AS required(column_name)
    WHERE NOT EXISTS (
      SELECT 1 FROM information_schema.columns c
       WHERE c.table_schema = 'public'
         AND c.table_name = 'claims_outstanding_periods'
         AND c.column_name = required.column_name
    )
  ) THEN
    RAISE EXCEPTION 'Outstanding view must expose approved, variance, unpaid, provisional, actual and certificate-backed WHT fields';
  END IF;
END;
$test$;
