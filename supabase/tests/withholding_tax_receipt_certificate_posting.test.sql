-- Contract tests for insurer-paid WHT certificate receipt accounting.
DO $test$
DECLARE
  v_rpc regprocedure := 'public.record_withholding_tax_receipt(uuid,text,date,date,numeric,text)'::regprocedure;
  v_definition TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relname = 'withholding_tax_receipts'
      AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'WHT certificate receipts must exist with RLS enabled';
  END IF;

  IF has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'INSERT')
     OR has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'UPDATE')
     OR has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'DELETE') THEN
    RAISE EXCEPTION 'Authenticated clients must not write certificate rows directly';
  END IF;

  IF NOT has_function_privilege('authenticated', v_rpc, 'EXECUTE')
     OR has_function_privilege('anon', v_rpc, 'EXECUTE') THEN
    RAISE EXCEPTION 'Only authenticated clients may execute the certificate receipt RPC';
  END IF;

  SELECT pg_get_functiondef(v_rpc) INTO v_definition;
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
     WHERE tgrelid = 'public.withholding_tax_receipts'::regclass
       AND tgname = 'withholding_tax_receipts_immutable'
       AND NOT tgisinternal
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_trigger
     WHERE tgrelid = 'public.ledger_entries'::regclass
       AND tgname = 'certified_wht_ledger_immutable'
       AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'WHT certificate and related ledger entries must be immutable';
  END IF;

  IF position('Withholding Tax Receivable' IN v_definition) = 0
     OR position('Accounts Receivable' IN v_definition) = 0
     OR position('WHT Payable' IN v_definition) = 0
     OR position('WHT Expense' IN v_definition) = 0
     OR position('actual_withholding_tax' IN v_definition) = 0
     OR position('user_has_facility_access' IN v_definition) = 0
     OR position('date_trunc' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Certificate receipt RPC is missing the required tax-credit, provisional reversal, confirmed amount or facility-scope controls';
  END IF;
END;
$test$;


-- Verify execution context, facility read scope, duplicate protection and trigger events.
DO $test$
DECLARE
  v_rpc regprocedure := 'public.record_withholding_tax_receipt(uuid,text,date,date,numeric,text)'::regprocedure;
  v_proc pg_proc%ROWTYPE;
  v_policy pg_policies%ROWTYPE;
  v_index_definition TEXT;
BEGIN
  SELECT * INTO v_proc FROM pg_proc WHERE oid = v_rpc;
  IF NOT v_proc.prosecdef
     OR NOT coalesce(v_proc.proconfig @> ARRAY['search_path=""'], false) THEN
    RAISE EXCEPTION 'WHT receipt RPC must be SECURITY DEFINER with an empty search_path';
  END IF;

  SELECT * INTO v_policy FROM pg_policies
   WHERE schemaname = 'public'
     AND tablename = 'withholding_tax_receipts'
     AND policyname = 'withholding_tax_receipts_read';
  IF v_policy.policyname IS NULL
     OR v_policy.cmd <> 'SELECT'
     OR NOT ('authenticated' = ANY(v_policy.roles))
     OR position('user_has_facility_access' IN coalesce(v_policy.qual, '')) = 0
     OR (
       position('payments.read' IN coalesce(v_policy.qual, '')) = 0
       AND position('ledger.read' IN coalesce(v_policy.qual, '')) = 0
     ) THEN
    RAISE EXCEPTION 'WHT receipt SELECT policy must require facility membership and an approved read permission';
  END IF;

  SELECT indexdef INTO v_index_definition FROM pg_indexes
   WHERE schemaname = 'public'
     AND tablename = 'withholding_tax_receipts'
     AND indexname = 'withholding_tax_receipts_certificate_once';
  IF v_index_definition IS NULL
     OR position('UNIQUE' IN upper(v_index_definition)) = 0
     OR position('facility_id' IN v_index_definition) = 0
     OR position('settlement_period_id' IN v_index_definition) > 0
     OR position('lower(btrim(certificate_reference))' IN lower(v_index_definition)) = 0 THEN
    RAISE EXCEPTION 'Normalized certificate references must be unique facility-wide, not merely within a settlement period';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes
     WHERE schemaname = 'public'
       AND tablename = 'withholding_tax_receipts'
       AND indexname = 'withholding_tax_receipts_journal_once'
       AND indexdef ILIKE '%UNIQUE%'
       AND indexdef ILIKE '%journal_entry_id%'
  ) THEN
    RAISE EXCEPTION 'Each certificate receipt must have a unique journal posting';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
     WHERE tgrelid = 'public.withholding_tax_receipts'::regclass
       AND tgname = 'withholding_tax_receipts_immutable'
       AND NOT tgisinternal
       AND tgenabled = 'O'
       AND (tgtype & 2) = 2
       AND (tgtype & 1) = 1
       AND (tgtype & 8) = 8
       AND (tgtype & 16) = 16
  ) THEN
    RAISE EXCEPTION 'WHT receipt immutability trigger must be enabled BEFORE UPDATE OR DELETE FOR EACH ROW';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
     WHERE tgrelid = 'public.ledger_entries'::regclass
       AND tgname = 'certified_wht_ledger_immutable'
       AND NOT tgisinternal
       AND tgenabled = 'O'
       AND (tgtype & 2) = 2
       AND (tgtype & 1) = 1
       AND (tgtype & 8) = 8
       AND (tgtype & 16) = 16
  ) THEN
    RAISE EXCEPTION 'Certified WHT journal immutability trigger must be enabled BEFORE UPDATE OR DELETE FOR EACH ROW';
  END IF;
END;
$test$;

-- The configured rate reader must not expose system_settings or bypass facility scope.
DO $test$
DECLARE
  v_rpc regprocedure := 'public.get_configured_withholding_tax_rate(uuid)'::regprocedure;
  v_definition TEXT;
BEGIN
  IF NOT has_function_privilege('authenticated', v_rpc, 'EXECUTE')
     OR has_function_privilege('anon', v_rpc, 'EXECUTE') THEN
    RAISE EXCEPTION 'Configured WHT rate reader must be authenticated-only';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_proc
     WHERE oid = v_rpc
       AND prosecdef
       AND coalesce(proconfig @> ARRAY['search_path=""'], false)
  ) THEN
    RAISE EXCEPTION 'Configured WHT rate reader must be SECURITY DEFINER with empty search_path';
  END IF;
  SELECT pg_get_functiondef(v_rpc) INTO v_definition;
  IF position('configured_withholding_tax_rate' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Public configured WHT rate reader must delegate to its scoped private helper';
  END IF;
END;
$test$;


-- Guard the period-level accounting boundary: serialize receipts, reject invalid
-- dates/precision, cap cumulative certificates at confirmed advice WHT, and
-- reverse the provisional estimate at most once for the same settlement period.
DO $test$
DECLARE
  v_rpc regprocedure := 'public.record_withholding_tax_receipt(uuid,text,date,date,numeric,text)'::regprocedure;
  v_definition TEXT;
  v_normalized TEXT;
BEGIN
  SELECT pg_get_functiondef(v_rpc) INTO v_definition;
  v_normalized := lower(v_definition);

  IF position('auth.uid()' IN v_normalized) = 0
     OR position('p_certificate_date > p_received_date' IN v_normalized) = 0
     OR position('p_tax_amount <> round(p_tax_amount, 2)' IN v_normalized) = 0 THEN
    RAISE EXCEPTION 'WHT certificate recorder must require an authenticated actor, ordered certificate/receipt dates and exact two-decimal amounts';
  END IF;

  IF position('for update' IN v_normalized) = 0
     OR position('v_recorded - v_corrected + p_tax_amount > v_period.actual_withholding_tax' IN v_normalized) = 0
     OR position('withholding_tax_receipt_corrections' IN v_normalized) = 0 THEN
    RAISE EXCEPTION 'WHT certificate receipts must lock the settlement period and cap net active certificates against advice-confirmed actual WHT after corrections';
  END IF;

  IF position('wht-provisional-reversal:' IN v_normalized) = 0
     OR position('withholding_tax_provisional_reversal' IN v_normalized) = 0
     OR position('not exists' IN v_normalized) = 0 THEN
    RAISE EXCEPTION 'The period provisional WHT estimate must be reversed at most once when certificate evidence is first recorded';
  END IF;

  IF position('settlement_status not in' IN v_normalized) = 0
     OR position('payment_advice_received' IN v_normalized) = 0
     OR position('reconciled' IN v_normalized) = 0 THEN
    RAISE EXCEPTION 'Certificate receipts must be limited to periods with confirmed payment advice';
  END IF;
END;
$test$;

-- Full-value correction workflow contract: authenticated callers may only
-- invoke the audited RPC; correction evidence is append-only and facility-scoped.
DO $correction_contract$
DECLARE
  v_rpc regprocedure := 'public.correct_withholding_tax_receipt(uuid,text)'::regprocedure;
  v_definition text;
  v_proc pg_proc%ROWTYPE;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c
    JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public'
      AND c.relname='withholding_tax_receipt_corrections'
      AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'WHT certificate corrections must exist with RLS enabled';
  END IF;

  IF has_table_privilege('authenticated','public.withholding_tax_receipt_corrections','INSERT')
     OR has_table_privilege('authenticated','public.withholding_tax_receipt_corrections','UPDATE')
     OR has_table_privilege('authenticated','public.withholding_tax_receipt_corrections','DELETE') THEN
    RAISE EXCEPTION 'Authenticated clients must not write correction evidence directly';
  END IF;

  IF NOT has_function_privilege('authenticated',v_rpc,'EXECUTE')
     OR has_function_privilege('anon',v_rpc,'EXECUTE') THEN
    RAISE EXCEPTION 'Only authenticated users may execute the correction RPC';
  END IF;

  SELECT * INTO v_proc FROM pg_proc WHERE oid=v_rpc;
  IF NOT v_proc.prosecdef
     OR NOT coalesce(v_proc.proconfig @> ARRAY['search_path=""'],false) THEN
    RAISE EXCEPTION 'Correction RPC must be SECURITY DEFINER with an empty search_path';
  END IF;

  SELECT pg_get_functiondef(v_rpc) INTO v_definition;
  IF position('auth.uid()' IN v_definition)=0
     OR position('payments.write' IN v_definition)=0
     OR position('ledger.write' IN v_definition)=0
     OR position('user_has_facility_access' IN v_definition)=0
     OR position('Accounts Receivable' IN v_definition)=0
     OR position('Withholding Tax Receivable' IN v_definition)=0
     OR position('withholding_tax_receipt_correction' IN v_definition)=0 THEN
    RAISE EXCEPTION 'Correction RPC must authenticate, authorize, enforce facility membership and post the compensating WHT journal';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
     WHERE tgrelid='public.withholding_tax_receipt_corrections'::regclass
       AND tgname='withholding_tax_receipt_corrections_immutable'
       AND NOT tgisinternal
       AND tgenabled='O'
       AND (tgtype & 2)=2
       AND (tgtype & 1)=1
       AND (tgtype & 8)=8
       AND (tgtype & 16)=16
  ) THEN
    RAISE EXCEPTION 'Correction evidence must have an enabled BEFORE UPDATE OR DELETE row trigger';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes
     WHERE schemaname='public'
       AND tablename='withholding_tax_receipt_corrections'
       AND indexdef ILIKE '%UNIQUE%'
       AND indexdef ILIKE '%receipt_id%'
  ) THEN
    RAISE EXCEPTION 'A certificate receipt may be corrected only once';
  END IF;
END;
$correction_contract$;

