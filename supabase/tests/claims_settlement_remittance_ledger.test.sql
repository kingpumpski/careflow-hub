-- Run with: supabase test db
-- Contract checks for append-only insurer advice/remittance persistence.
DO $test$
DECLARE
  v_rpc regprocedure :=
    'public.record_claims_settlement_remittance(uuid,text,date,date,numeric,numeric,numeric,numeric)'::regprocedure;
  v_rpc_definition text;
  v_view_definition text;
  v_reverse regprocedure := 'public.reverse_claims_settlement_remittance(uuid,text)'::regprocedure;
  v_refresh regprocedure := 'public.refresh_claims_settlement_period_totals(uuid)'::regprocedure;
BEGIN
  IF to_regclass('public.claims_settlement_remittances') IS NULL THEN
    RAISE EXCEPTION 'Claims settlement remittance ledger is missing';
  END IF;
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.claims_settlement_remittances'::regclass) THEN
    RAISE EXCEPTION 'RLS must be enabled on the remittance ledger';
  END IF;
  IF NOT has_table_privilege('authenticated', 'public.claims_settlement_remittances', 'SELECT')
     OR has_table_privilege('authenticated', 'public.claims_settlement_remittances', 'INSERT')
     OR has_table_privilege('authenticated', 'public.claims_settlement_remittances', 'UPDATE')
     OR has_table_privilege('authenticated', 'public.claims_settlement_remittances', 'DELETE') THEN
    RAISE EXCEPTION 'Authenticated users must have read-only table access; writes use the atomic RPC';
  END IF;
  IF NOT has_function_privilege('authenticated', v_rpc, 'EXECUTE')
     OR has_function_privilege('anon', v_rpc, 'EXECUTE') THEN
    RAISE EXCEPTION 'Remittance RPC must be executable by authenticated users only';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid = 'public.claims_settlement_remittances'::regclass
      AND tgname = 'claims_settlement_remittances_immutable'
      AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'Append-only remittance trigger is missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname = 'public'
      AND indexname = 'claims_settlement_remittances_reference_idx'
  ) THEN
    RAISE EXCEPTION 'Normalized advice-reference uniqueness index is missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'claims_settlement_periods'
      AND column_name = 'approved_gross_amount'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'claims_settlement_periods'
      AND column_name = 'actual_receipt_date'
  ) THEN
    RAISE EXCEPTION 'Explicit approved gross and actual receipt date fields are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.claims_settlement_remittances'::regclass
      AND conname = 'claims_settlement_remittance_receipt_ck'
      AND position('legacy_snapshot' in pg_get_constraintdef(oid)) > 0
  ) THEN
    RAISE EXCEPTION 'Legacy advice snapshots must preserve unknown receipt dates without inventing values';
  END IF;
  IF NOT (SELECT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[] FROM pg_proc p WHERE p.oid = v_rpc) THEN
    RAISE EXCEPTION 'Security-definer remittance RPC must pin an empty search_path';
  END IF;
  v_rpc_definition := pg_get_functiondef(v_rpc);
  IF position('auth.uid() IS NULL' in v_rpc_definition) = 0
     OR position('FOR UPDATE' in v_rpc_definition) = 0
     OR position('user_has_facility_access' in v_rpc_definition) = 0
     OR (position('payments.write' in v_rpc_definition) = 0
         AND position('claims.settlement.write' in v_rpc_definition) = 0)
     OR position('lower(btrim(r.advice_reference)) = lower(v_reference)' in v_rpc_definition) = 0
     OR position('INSERT INTO public.claims_settlement_remittances' in v_rpc_definition) = 0
     OR position('sum(approved_gross_amount)' in v_rpc_definition) = 0
     OR position('sum(rejected_amount)' in v_rpc_definition) = 0
     OR position('sum(actual_withholding_tax)' in v_rpc_definition) = 0
     OR position('sum(net_cash_received)' in v_rpc_definition) = 0
     OR position('approved_gross_amount = v_approved' in v_rpc_definition) = 0
     OR position('payment_received = v_net_cash' in v_rpc_definition) = 0 THEN
    RAISE EXCEPTION 'Atomic remittance RPC must authenticate, lock and scope the parent, reject normalized duplicate references, persist advice, and refresh every settlement total';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'claims_settlement_remittances'
      AND policyname = 'claims_settlement_remittances_read'
  ) THEN
    RAISE EXCEPTION 'Facility-scoped remittance read policy is missing';
  END IF;

  IF to_regclass('public.claims_settlement_receipt_months') IS NULL THEN
    RAISE EXCEPTION 'Receipt-month reporting view is missing';
  END IF;
  IF position('settlement_submission_periods' in pg_get_viewdef('public.claims_outstanding_periods'::regclass)) = 0 THEN
    RAISE EXCEPTION 'Aggregate claims-settlement periods must be the canonical monthly submission source';
  END IF;
  v_view_definition := lower(regexp_replace(
    pg_get_viewdef('public.claims_outstanding_periods'::regclass),
    '\s+',
    ' ',
    'g'
  ));
  IF position('sum(coalesce(c.claim_amount' in v_view_definition) = 0 THEN
    RAISE EXCEPTION 'Submitted gross must include claims later rejected; rejected amounts are reported separately';
  END IF;
  IF position('approved_gross_amount' in pg_get_viewdef('public.claims_outstanding_periods'::regclass)) = 0
     OR position('approval_variance' in pg_get_viewdef('public.claims_outstanding_periods'::regclass)) = 0 THEN
    RAISE EXCEPTION 'Monthly outstanding reporting must use explicit insurer-approved gross and expose approval variance';
  END IF;
  IF position('receipt_date' in pg_get_viewdef('public.claims_settlement_receipt_months'::regclass)) = 0 THEN
    RAISE EXCEPTION 'Cash/WHT receipt-month view must group by actual receipt date';
  END IF;
  IF position('reversal_of_id' in pg_get_viewdef('public.claims_settlement_receipt_months'::regclass)) = 0 THEN
    RAISE EXCEPTION 'Reversed remittance events must be excluded from receipt-month totals';
  END IF;

  IF has_function_privilege('authenticated', v_refresh, 'EXECUTE')
     OR position('approved_gross_amount' in pg_get_functiondef(v_refresh)) = 0
     OR position('entry_source = ''reversal''' in pg_get_functiondef(v_refresh)) = 0 THEN
    RAISE EXCEPTION 'Private total-refresh helper must remain inaccessible to clients and aggregate compensating reversals';
  END IF;
  IF NOT has_function_privilege('authenticated', v_reverse, 'EXECUTE')
     OR has_function_privilege('anon', v_reverse, 'EXECUTE') THEN
    RAISE EXCEPTION 'Compensating reversal RPC must be executable by authenticated users only';
  END IF;
  IF NOT (SELECT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[] FROM pg_proc p WHERE p.oid = v_reverse) THEN
    RAISE EXCEPTION 'Security-definer reversal RPC must pin an empty search_path';
  END IF;
  IF position('correction_reason' in pg_get_functiondef(v_reverse)) = 0
     OR position('reversal_of_id' in pg_get_functiondef(v_reverse)) = 0
     OR position('refresh_claims_settlement_period_totals' in pg_get_functiondef(v_reverse)) = 0 THEN
    RAISE EXCEPTION 'Reversal RPC must require an audit reason, reference the original event and refresh parent totals';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname = 'public'
      AND indexname = 'claims_settlement_remittance_reversal_once_idx'
  ) THEN
    RAISE EXCEPTION 'A remittance must not be reversed more than once';
  END IF;
  -- Verify both public mutation RPCs retain their guarded definer boundary.
  IF NOT (SELECT prosecdef FROM pg_proc WHERE oid=v_rpc)
     OR NOT (SELECT prosecdef FROM pg_proc WHERE oid=v_reverse) THEN
    RAISE EXCEPTION 'Remittance and reversal RPCs must remain SECURITY DEFINER';
  END IF;
  IF NOT (SELECT coalesce(proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[] FROM pg_proc WHERE oid=v_reverse) THEN
    RAISE EXCEPTION 'Reversal RPC must pin an empty search_path';
  END IF;
  IF has_function_privilege('authenticated',v_refresh,'EXECUTE')
     OR has_function_privilege('anon',v_refresh,'EXECUTE') THEN
    RAISE EXCEPTION 'Period total refresh helper must not be directly callable by clients';
  END IF;

  -- Assert server-side authorization and serialization, not just object grants.
  IF position('auth.uid() IS NULL' in v_rpc_definition)=0
     OR position('FOR UPDATE' in v_rpc_definition)=0
     OR position('user_has_facility_access' in v_rpc_definition)=0
     OR (position('payments.write' in v_rpc_definition)=0
         AND position('claims.settlement.write' in v_rpc_definition)=0)
     OR position('lower(btrim(r.advice_reference))' in v_rpc_definition)=0 THEN
    RAISE EXCEPTION 'Remittance RPC must authenticate, lock its parent, scope facility/permission and reject duplicate normalized references';
  END IF;

  IF position('auth.uid() IS NULL' in pg_get_functiondef(v_reverse))=0
     OR position('FOR UPDATE' in pg_get_functiondef(v_reverse))=0
     OR position('user_has_facility_access' in pg_get_functiondef(v_reverse))=0
     OR position('correction_reason' in pg_get_functiondef(v_reverse))=0
     OR position('entry_source <> ''remittance''' in pg_get_functiondef(v_reverse))=0
     OR position('already been reversed' in pg_get_functiondef(v_reverse))=0 THEN
    RAISE EXCEPTION 'Reversal RPC must authenticate, lock parent/original, scope facility, require reason, reject legacy snapshots and prevent repeat reversal';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='claims_settlement_remittances'
      AND policyname='claims_settlement_remittances_read'
      AND cmd='SELECT'
      AND position('user_has_facility_access' in coalesce(qual,''))>0
  ) THEN
    RAISE EXCEPTION 'Remittance read policy must enforce facility membership through the parent period';
  END IF;

  IF position('entry_source' in pg_get_viewdef('public.claims_settlement_receipt_months'::regclass))=0
     OR position('reversal_of_id' in pg_get_viewdef('public.claims_settlement_receipt_months'::regclass))=0 THEN
    RAISE EXCEPTION 'Receipt-month view must exclude reversal entries from active receipt totals';
  END IF;
END;
$test$;
