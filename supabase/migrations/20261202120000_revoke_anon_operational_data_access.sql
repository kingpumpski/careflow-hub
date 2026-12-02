-- Restrict anonymous access to operational and financial records.
-- RLS is not a substitute for removing unnecessary table grants. In particular,
-- the legacy outstanding view was created without security_invoker and therefore
-- evaluated underlying reads with its owner privileges.
--
-- This migration intentionally preserves authenticated grants and policies.
-- Facility-level isolation for legacy rows is a separate release gate; this change
-- only closes the anonymous access path and restores invoker semantics on the view.

REVOKE ALL ON TABLE
  public.app_permissions,
  public.claims,
  public.claims_settlement_periods,
  public.client_companies,
  public.doctors,
  public.facilities,
  public.facility_memberships,
  public.insurance_companies,
  public.patients,
  public.payments,
  public.pre_authorizations,
  public.preauth_document_registry,
  public.preauth_email_log,
  public.preauth_handoff_log,
  public.preauth_items,
  public.preauthorization_submissions,
  public.preauthorization_versions,
  public.procedures,
  public.role_permissions,
  public.user_permission_overrides,
  public.user_roles,
  public.withholding_tax
FROM PUBLIC, anon;

ALTER VIEW public.claims_outstanding_periods
  SET (security_invoker = true);

REVOKE ALL ON TABLE public.claims_outstanding_periods FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.claims_outstanding_periods TO authenticated;

COMMENT ON VIEW public.claims_outstanding_periods IS
  'Legacy outstanding summary. Reads execute with invoker privileges and are subject to underlying table grants and RLS; facility scoping of legacy source rows remains a separate migration gate.';
