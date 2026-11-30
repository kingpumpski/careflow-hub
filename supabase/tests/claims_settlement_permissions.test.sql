-- Verify the existing schema-aware settlement permission migration against
-- both supported deployed RBAC layouts (app_permissions.key or permission_key).
DO $test$
DECLARE
  v_catalog_key text;
  v_read_catalogued boolean;
  v_write_catalogued boolean;
BEGIN
  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'app_permissions' AND column_name = 'key'
    ) THEN 'key'
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'app_permissions' AND column_name = 'permission_key'
    ) THEN 'permission_key'
    ELSE NULL
  END INTO v_catalog_key;

  IF v_catalog_key IS NULL THEN
    RAISE EXCEPTION 'Unsupported app_permissions schema: expected key or permission_key';
  END IF;

  EXECUTE format('SELECT EXISTS (SELECT 1 FROM public.app_permissions WHERE %I = $1)', v_catalog_key)
    INTO v_read_catalogued USING 'claims.settlement.read';
  EXECUTE format('SELECT EXISTS (SELECT 1 FROM public.app_permissions WHERE %I = $1)', v_catalog_key)
    INTO v_write_catalogued USING 'claims.settlement.write';

  IF NOT v_read_catalogued OR NOT v_write_catalogued THEN
    RAISE EXCEPTION 'Claims settlement permission catalogue entries are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role::text = 'claims_officer' AND permission_key = 'claims.settlement.read'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role::text = 'claims_officer' AND permission_key = 'claims.settlement.write'
  ) THEN
    RAISE EXCEPTION 'Claims officers must receive both dedicated settlement permissions';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role::text = 'claims_officer'
      AND permission_key IN ('payments.write', 'ledger.write')
  ) THEN
    RAISE EXCEPTION 'Settlement permissions must not grant general payment or ledger write access to claims officers';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role::text = 'accounts_officer' AND permission_key = 'payments.read'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role::text = 'accounts_officer' AND permission_key = 'payments.write'
  ) THEN
    RAISE EXCEPTION 'Existing accounts-officer payment permissions must remain intact';
  END IF;
END;
$test$;
