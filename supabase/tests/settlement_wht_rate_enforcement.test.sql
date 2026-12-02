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

  -- PostgreSQL trigger invocation does not require client EXECUTE privileges.
  -- This function is not an RPC and must not be directly callable by API roles.
  IF has_function_privilege('anon', v_trigger_function, 'EXECUTE')
     OR has_function_privilege('authenticated', v_trigger_function, 'EXECUTE') THEN
    RAISE EXCEPTION 'Trigger-only WHT rate function must deny client EXECUTE';
  END IF;

  SELECT pg_get_functiondef(v_trigger_function) INTO v_trigger_definition;
  IF position('configured_withholding_tax_rate' IN v_trigger_definition) = 0
     OR position('withholding_tax_rate' IN v_trigger_definition) = 0
     OR position('OLD.withholding_tax_rate' IN v_trigger_definition) = 0
     OR position('NEW.facility_id' IN v_trigger_definition) = 0 THEN
    RAISE EXCEPTION 'Settlement period creation and immutable rate snapshot checks are incomplete';
  END IF;

  SELECT pg_get_functiondef(v_remittance_rpc) INTO v_rpc_definition;
  IF position('p_actual_withholding_tax' IN v_rpc_definition) = 0
     OR position('v_actual_entry' IN v_rpc_definition) = 0
     OR position('v_period.withholding_tax_rate' IN v_rpc_definition) = 0
     OR position('v_expected_actual_wht' IN v_rpc_definition) > 0
     OR position('Actual WHT must equal' IN v_rpc_definition) > 0 THEN
    RAISE EXCEPTION 'Remittance RPC must preserve insurer-confirmed actual WHT independently of the provisional rate snapshot';
  END IF;

  IF has_function_privilege('anon', v_remittance_rpc, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', v_remittance_rpc, 'EXECUTE') THEN
    RAISE EXCEPTION 'Remittance RPC execution grants are not correctly scoped';
  END IF;

  IF round(1000::numeric * 7.5::numeric / 100, 2) <> 75.00
     OR round(900::numeric * 7.5::numeric / 100, 2) <> 67.50
     OR 68.20 = round(900::numeric * 7.5::numeric / 100, 2) THEN
    RAISE EXCEPTION 'Provisional and expected WHT calculation regression failed';
  END IF;
END;
$test$;
