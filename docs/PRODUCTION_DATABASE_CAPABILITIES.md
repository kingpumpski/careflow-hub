# Production database capability gates

CareFlow Hub is deployed against a production Supabase project whose migration ledger may lag the repository. A successful source build or disposable migration replay does not prove that production has the same tables, columns, RPCs, grants, RLS policies, Storage buckets, or facility data.

The GitHub Pages build uses explicit, build-time capability flags. The matching `VITE_...` variables are read by `src/config/databaseCapabilities.ts`; only the exact string `true` enables a capability. All capabilities default to disabled.

## Complete capability map

| Build-time variable | Enables | Required production objects and verification |
|---|---|---|
| `VITE_CAREFLOW_PREAUTH_HANDOFF_ENABLED` | Frozen prepared-document handoff in Pre-Authorization Studio | `preauthorization_submissions`; corrected `finalize_preauthorization_handoff` public wrapper and private helper; prepared-only status contract; audit/document registry objects; facility RLS and grants; exact RPC signature/security tests. This prepares an officer-reviewed email package only. It must not submit to an insurer or imply delivery/approval. |
| `VITE_CAREFLOW_CLAIM_CASES_ENABLED` | Individual claim cases and lifecycle history | `claim_cases`, `claim_case_events`, `create_individual_claim_case`, `transition_individual_claim_case`, facility-scoped RLS/grants, atomic transition and audit tests. |
| `VITE_CAREFLOW_SETTLEMENT_EXCEPTIONS_ENABLED` | Online settlement exception register | `settlement_exceptions`, `settlement_exception_audit_events`, `record_settlement_exception`, `transition_settlement_exception_atomic`, scoped permissions/RLS/grants and lifecycle tests. |
| `VITE_CAREFLOW_SETTLEMENT_REMITTANCES_ENABLED` | Payment-advice remittance history, reversals and claims-cycle reconciliation | `claims_settlement_remittances`, `claims_settlement_receipt_months`, `approved_gross_amount`, `actual_receipt_date`, remittance/reversal RPCs, role permissions, RLS/grants, idempotency/reversal/month-matching tests. |
| `VITE_CAREFLOW_FACILITY_ADMIN_ENABLED` | Facility creation, owner/member onboarding, suspension and facility WHT-rate administration | `create_facility_with_owner`, `add_facility_member_by_email`, `deactivate_facility_member`, `set_facility_provisional_wht_rate`, `get_configured_withholding_tax_rate`, private helpers, RLS/grants and onboarding authorization tests. |
| `VITE_CAREFLOW_CLAIM_DIAGNOSIS_DRAFTS_ENABLED` | Persisted claim diagnosis drafts | `claim_diagnosis_drafts`, facility-scoped RLS and persistence RPCs; verify save/reload isolation and authorization. |
| `VITE_CAREFLOW_NOTIFICATION_EVENTS_ENABLED` | Audit-driven notification routing, event metadata and read timestamps | Additive notification metadata columns, audit-to-notification fan-out trigger, recipient/idempotency indexes, RLS/grants and delivery contract tests. Legacy notifications remain a separate capability. |
| `VITE_CAREFLOW_DOCUMENT_LETTERHEAD_ENABLED` | Report/document letterhead settings reader | `get_report_letterhead_settings` exact signature, safe execution context, allowlisted settings, permission checks and report/PDF output verification. |
| `VITE_CAREFLOW_WHT_CERTIFICATE_RECEIPTS_ENABLED` | Insurer-paid WHT certificate capture and accounting credits | `withholding_tax_receipts`, `record_withholding_tax_receipt`, `get_configured_withholding_tax_rate`, append-only receipt/journal contract, duplicate protection, authenticated-only RPC execution, RLS and immutable-record checks. Replace and verify `claims_outstanding_periods` before certificate-backed credits are reflected in balances. |
| `VITE_CAREFLOW_FACILITY_LETTERHEAD_ENABLED` | Facility-specific letterhead settings and logo storage | `get_facility_letterhead_settings`, `save_facility_letterhead_settings`, facility membership/permission enforcement, `facility-logos` bucket and scoped Storage policies. Verify facility isolation and logo read/write access before enabling. |

These flags are independent release switches. Enabling report letterhead does not enable facility-specific letterhead; enabling facility administration does not enable WHT certificate capture. The WHT rate reader and WHT certificate recorder have separate capability contracts and must both be verified for the certificate workflow.

## Current production release state

The latest read-only release assessment for Supabase project `jajfdgknctzqypdtvmxo` records a 74-row migration ledger ending at `20260921160938`. The repository has substantially more migration files than the live ledger, and exact source-to-ledger provenance remains unresolved. The duplicate migration timestamp groups and restored-backup rehearsal remain release blockers.

Production preflight has reported missing settlement remittance/receipt-month objects, WHT certificate receipt objects, claim-case objects, settlement-exception objects, diagnosis-draft persistence, and the canonical prepared-document handoff relation. `claims_settlement_periods` lacks `approved_gross_amount` and `actual_receipt_date`. The existing `claims_outstanding_periods` view is not yet a verified certificate-backed WHT balance source.

The facility letterhead source migrations and RPCs exist in the repository, but their live production release is not verified. The production environment previously contained no facility or facility-membership rows, so facility isolation and real facility-scoped workflows cannot be end-to-end verified until a controlled, approved onboarding/release test is possible.

The live WHT certificate and facility-specific letterhead features are intentionally disabled pending the database release. Their source implementation is retained; they are not deprecated or removed.

## Enabling a capability after release approval

1. Complete a verified backup and restoration rehearsal and the semantic migration crosswalk documented in [Migration Reconciliation](MIGRATION_RECONCILIATION.md). Do not use a disposable migration replay as a substitute for a restored production copy.
2. Apply only the reviewed forward-only migration plan to the explicitly confirmed project, with explicit owner approval. Do not bypass duplicate migration versions or run an unreviewed `supabase db push --linked`.
3. Run the read-only production release preflight and verify exact table/view definitions, columns, RPC signatures and bodies, SECURITY DEFINER/INVOKER mode, search_path, execute grants, RLS policies, role permissions, Storage bucket policies, and facility boundaries as applicable.
4. Run feature-specific behavior tests, including failure, retry, duplicate, reversal, and cross-facility isolation cases. For WHT, prove provisional WHT, actual WHT, and certificate-backed WHT credits remain distinct.
5. In GitHub, open **Settings → Secrets and variables → Actions → Variables** and set only the corresponding build-time variable to the exact value `true`. Do not set unrelated capability flags.
6. Rebuild and deploy, then smoke-test the enabled workflow against the released database. Keep every unverified capability disabled.

These are feature flags, not secrets. Never put Supabase keys, database credentials, JWTs, or Storage secrets in them. Do not enable a capability merely because its source migration exists or CI passes.
