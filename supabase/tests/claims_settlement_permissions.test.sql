-- Claims settlement permissions must be available to claims officers
-- without broadening their general payment or ledger permissions.
DO $test$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.app_permissions
    WHERE permission_key = 'claims.settlement.read'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.app_permissions
    WHERE permission_key = 'claims.settlement.write'
  ) THEN
    RAISE EXCEPTION 'Claims settlement permission catalogue entries are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role = 'claims_officer'::public.app_role
      AND permission_key = 'claims.settlement.read'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role = 'claims_officer'::public.app_role
      AND permission_key = 'claims.settlement.write'
  ) THEN
    RAISE EXCEPTION 'Claims officers must receive both settlement permissions';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role = 'claims_officer'::public.app_role
      AND permission_key IN ('payments.write', 'ledger.write')
  ) THEN
    RAISE EXCEPTION 'Settlement permission release must not grant general payment or ledger write access';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role = 'accounts_officer'::public.app_role
      AND permission_key = 'payments.read'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.role_permissions
    WHERE role = 'accounts_officer'::public.app_role
      AND permission_key = 'payments.write'
  ) THEN
    RAISE EXCEPTION 'Existing accounts-officer payment permissions must remain intact';
  END IF;
END;
$test$;
