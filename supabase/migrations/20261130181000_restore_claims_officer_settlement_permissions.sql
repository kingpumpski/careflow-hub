-- Restore the dedicated settlement permissions expected by the application RBAC model.
-- Claims officers may review and record insurer payment advice without being
-- granted general payment or ledger write access. Accounts officers retain
-- their existing payments.read/payments.write grants.

INSERT INTO public.app_permissions (permission_key, label, description)
VALUES
  (
    'claims.settlement.read',
    'View claim settlement advice',
    'View insurer payment advice, approved claim amounts and confirmed WHT for claims reconciliation.'
  ),
  (
    'claims.settlement.write',
    'Record claim settlement advice',
    'Create and update claim settlement periods and record actual payment-advice figures without granting general payment or ledger write access.'
  )
ON CONFLICT (permission_key) DO UPDATE
SET label = EXCLUDED.label,
    description = EXCLUDED.description;

INSERT INTO public.role_permissions (role, permission_key)
VALUES
  ('claims_officer'::public.app_role, 'claims.settlement.read'),
  ('claims_officer'::public.app_role, 'claims.settlement.write')
ON CONFLICT (role, permission_key) DO NOTHING;
