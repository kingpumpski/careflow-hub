-- Contract test: provisional WHT remains a reconciliation estimate and is
-- never posted as WHT Expense / WHT Payable by new monthly claim submissions.
DO $test$
DECLARE
  v_rpc regprocedure := 'security_internal.submit_monthly_claim_atomic(uuid,numeric,integer,integer,uuid,text)'::regprocedure;
  v_definition TEXT;
  v_normalized TEXT;
BEGIN
  SELECT pg_get_functiondef(v_rpc) INTO v_definition;
  v_normalized := lower(v_definition);

  IF position('insert into public.withholding_tax' IN v_normalized) = 0
     OR position('provisional_wht_amount' IN v_normalized) = 0 THEN
    RAISE EXCEPTION 'Monthly claim submission must retain provisional WHT for tax reconciliation';
  END IF;

  IF position('insert into public.ledger_entries' IN v_normalized) = 0
     OR position('accounts receivable' IN v_normalized) = 0
     OR position('claims revenue' IN v_normalized) = 0 THEN
    RAISE EXCEPTION 'Monthly claim submission must continue posting the submitted claim receivable and revenue';
  END IF;

  IF position('wht expense' IN v_normalized) > 0
     OR position('wht payable' IN v_normalized) > 0
     OR position('provisional withholding tax on submitted claims' IN v_normalized) > 0 THEN
    RAISE EXCEPTION 'Provisional WHT must not be posted as an expense or tax payable';
  END IF;
END;
$test$;
