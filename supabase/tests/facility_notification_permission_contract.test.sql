-- Verify the facility/notification release preflight's settlement-role contract
-- against both supported app_permissions catalogue column layouts.
DO $test$
DECLARE
  v_catalog_key text;
  v_missing_count integer;
BEGIN
  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema='public' AND table_name='app_permissions' AND column_name='key'
    ) THEN 'key'
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema='public' AND table_name='app_permissions' AND column_name='permission_key'
    ) THEN 'permission_key'
    ELSE NULL
  END INTO v_catalog_key;

  IF v_catalog_key IS NULL THEN
    RAISE EXCEPTION 'Unsupported app_permissions schema';
  END IF;

  EXECUTE $query$
    SELECT count(*)::integer
    FROM (VALUES
      ('claims.settlement.read'),
      ('claims.settlement.write')
    ) required(permission_key)
    WHERE NOT EXISTS (
      SELECT 1
      FROM public.app_permissions ap
      JOIN public.role_permissions rp
        ON rp.permission_key = coalesce(to_jsonb(ap)->>'key', to_jsonb(ap)->>'permission_key')
      WHERE coalesce(to_jsonb(ap)->>'key', to_jsonb(ap)->>'permission_key') = required.permission_key
        AND rp.role::text = 'claims_officer'
        AND coalesce(to_jsonb(rp)->>'granted', 'true') = 'true'
    )
  $query$ INTO v_missing_count;

  IF v_missing_count <> 0 THEN
    RAISE EXCEPTION 'Claims-officer settlement permissions are missing from the catalogue or are not enabled';
  END IF;
END;
$test$;
