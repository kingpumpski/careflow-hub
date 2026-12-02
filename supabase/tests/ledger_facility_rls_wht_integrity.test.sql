-- Regression tests for facility-scoped ledger RLS and protected WHT journal types.
DO $test$
DECLARE
  v_insert_policy pg_policies%ROWTYPE;
  v_trigger_definition TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_class
     WHERE oid = 'public.ledger_entries'::regclass
       AND relrowsecurity
  ) THEN
    RAISE EXCEPTION 'Ledger entries must retain RLS';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
     WHERE schemaname = 'public'
       AND tablename = 'ledger_entries'
       AND policyname IN (
         'ledger_read_permission',
         'ledger_insert_permission',
         'ledger_update_permission',
         'ledger_delete_admin',
         'Permission read ledger entries',
         'Permission insert ledger entries',
         'Permission update ledger entries',
         'Permission delete ledger entries'
       )
  ) THEN
    RAISE EXCEPTION 'Legacy permissive ledger policies must not coexist with facility-scoped policies';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
     WHERE schemaname = 'public'
       AND tablename = 'ledger_entries'
       AND cmd IN ('INSERT', 'ALL')
       AND policyname <> 'ledger_entries_facility_insert'
  ) THEN
    RAISE EXCEPTION 'Every authenticated ledger INSERT path must use the facility-scoped insert policy';
  END IF;

  SELECT * INTO v_insert_policy FROM pg_policies
   WHERE schemaname = 'public'
     AND tablename = 'ledger_entries'
     AND policyname = 'ledger_entries_facility_insert';
  IF v_insert_policy.policyname IS NULL
     OR v_insert_policy.cmd <> 'INSERT'
     OR NOT ('authenticated' = ANY(v_insert_policy.roles))
     OR position('user_has_facility_access' IN coalesce(v_insert_policy.with_check, '')) = 0
     OR position('ledger.write' IN coalesce(v_insert_policy.with_check, '')) = 0
     OR position('withholding_tax_receipt' IN coalesce(v_insert_policy.with_check, '')) = 0
     OR position('withholding_tax_provisional_reversal' IN coalesce(v_insert_policy.with_check, '')) = 0
     OR position('withholding_tax_receipt_correction' IN coalesce(v_insert_policy.with_check, '')) = 0 THEN
    RAISE EXCEPTION 'Facility-scoped ledger insert policy must require membership, ledger.write and exclude protected WHT journal types';
  END IF;

  SELECT pg_get_functiondef('public.prevent_certified_wht_ledger_mutation()'::regprocedure)
    INTO v_trigger_definition;
  IF position('OLD.entry_type' IN v_trigger_definition) = 0
     OR position('NEW.entry_type' IN v_trigger_definition) = 0
     OR position('withholding_tax_receipt' IN v_trigger_definition) = 0
     OR position('withholding_tax_provisional_reversal' IN v_trigger_definition) = 0
     OR position('withholding_tax_receipt_correction' IN v_trigger_definition) = 0 THEN
    RAISE EXCEPTION 'WHT journal immutability trigger must block edits to protected rows and promotion of ordinary rows into protected WHT types';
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
    RAISE EXCEPTION 'Certified WHT journal protection must remain enabled BEFORE UPDATE OR DELETE FOR EACH ROW';
  END IF;
END;
$test$;
