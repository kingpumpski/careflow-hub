-- Trigger functions are invoked by PostgreSQL after CREATE TRIGGER has
-- validated the creator's EXECUTE privilege. They are not RPC entry points.
-- Keep the installed trigger active while removing unnecessary client access.
REVOKE ALL ON FUNCTION security_internal.enforce_claims_settlement_wht_rate()
  FROM PUBLIC, anon, authenticated;
