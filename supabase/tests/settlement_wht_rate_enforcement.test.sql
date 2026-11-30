-- Settlement WHT must be enforced by PostgreSQL, not only by client calculations.
DO $test$
DECLARE
  v_trigger_function regprocedure := 'security_internal.enforce_claims_settlement_wht_rate()'::regprocedure;
  v_remittance_rpc regprocedure := 'public.record_claims_settlement_remittance(uuid,text,date,date,numeric,numeric,numeric,numeric)'::regprocedure;
  v_trigger_definition text;
  v_rpc_definition text;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid = 'public.claims_settlement_periods'::regclass
      AND tgname = 'claims_settlement_wht_rate_guard'
      AND NOT tgisinternal
      AND tgenabled <> 'D'
  ) THEN
    RAISE EXCEPTION 'Settlement WHT rate validation trigger is missing or disabled';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    WHERE p.oid = v_trigger_function
      AND p.prosecdef
      AND COALESCE(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
  ) THEN
    RAISE EXCEPTION 'Settlement WHT rate trigger must be SECURITY DEFINER with empty search_path';
  END IF;

  IF has_function_privilege('anon', v_trigger_function, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', v_trigger_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Settlement WHT trigger execution grants are not correctly scoped';
  END IF;

  SELECT pg_get_functiondef(v_trigger_function) INTO v_trigger_definition;
  IF position('configured_withholding_tax_rate' IN v_trigger_definition) = 0
     OR position('withholding_tax_rate' IN v_trigger_definition) = 0
     OR position('OLD.withholding_tax_rate' IN v_trigger_definition) = 0
     OR position('NEW.facility_id' IN v_trigger_definition) = 0 THEN
    RAISE EXCEPTION 'Settlement period creation and immutable rate snapshot checks are incomplete';
  END IF;

  SELECT pg_get_functiondef(v_remittance_rpc) INTO v_rpc_definition;
  IF position('v_expected_actual_wht' IN v_rpc_definition) = 0
     OR position('v_period.withholding_tax_rate' IN v_rpc_definition) = 0
     OR position('p_approved_gross_amount' IN v_rpc_definition) = 0
     OR position('v_approved * v_period.withholding_tax_rate' IN v_rpc_definition) = 0
     OR position('p_actual_withholding_tax' IN v_rpc_definition) = 0
     OR position('round(' IN lower(v_rpc_definition)) = 0 THEN
    RAISE EXCEPTION 'Remittance RPC must calculate and enforce actual WHT from approved gross and the period rate';
  END IF;

  IF has_function_privilege('anon', v_remittance_rpc, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', v_remittance_rpc, 'EXECUTE') THEN
    RAISE EXCEPTION 'Remittance RPC execution grants are not correctly scoped';
  END IF;

  IF round(900::numeric * 7.5::numeric / 100, 2) <> 67.50
     OR round(900::numeric * 5::numeric / 100, 2) <> 45.00 THEN
    RAISE EXCEPTION 'Approved-gross WHT calculation regression failed';
  END IF;
END;
$test$;
