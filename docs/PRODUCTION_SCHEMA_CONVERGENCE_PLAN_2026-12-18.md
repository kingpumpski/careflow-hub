# CareFlow production schema convergence plan — 18 December 2026

## Objective

Release the operational database contracts missing from the connected production project without replaying or rewriting the historical migration ledger, fabricating operational data, or changing existing facility/claims/financial records.

This plan is a forward-only convergence strategy. It is not a production deployment approval.

## Confirmed live foundation

The following required foundation objects already exist and must be preserved:

- `facilities`, `facility_memberships`
- `claims_settlement_periods`, `claims_outstanding_periods`
- `notifications`, `system_settings`
- `audit_logs`, `ledger_entries`
- `app_permissions` (17 rows), `role_permissions` (65 rows)
- `preauth_submissions` (legacy execution queue), `preauth_document_registry`, `preauth_handoff_log`

Existing `claims.settlement.read/write` mappings already exist for `claims_officer`, `admin`, and `superuser`. Do not duplicate those permission rows. The five department delegation tables are absent; their initial delegable-permission catalogue must be seeded idempotently from the reviewed allowlist in the department foundation migration.

## Convergence work packages

| Package | Required database contract | Source reference migrations |
|---|---|---|
| Facility onboarding | Owner creation, member add/deactivate, superuser-only WHT rate administration, audit logging | `20261120173000_facility_admin_onboarding.sql`, `20261124121000_facility_provisional_wht_rate.sql`, `20261125120000_superuser_only_facility_admin.sql`, `20261127170000_facility_wht_and_audit_notifications.sql`, `20261128151000_scoped_configured_wht_rate_reader.sql` |
| Settlement exceptions | Exception register, immutable event history, atomic record/transition RPCs, scoped permission checks | `20260908150000_settlement_exception_register.sql`, `20261120160000_settlement_exception_atomic_lifecycle.sql`, `20261125110000_allow_scoped_settlement_exception_permissions.sql` |
| Remittance ledger | Remittance table, approved gross and actual receipt date columns, receipt-month view, append-only advice entries, reversals, month matching and totals refresh | `20261123153000_add_claims_settlement_remittance_ledger.sql`, `20261123160000_match_aggregate_claims_periods_and_receipt_months.sql`, `20261123170000_add_claims_settlement_remittance_reversals.sql`, `20261123173000_exclude_reversed_remittances_from_receipt_reporting.sql`, `20261130182000_enforce_settlement_wht_rate.sql`, `20261202200000_refresh_settlement_totals_after_remittance.sql`, `20261201120000_block_remittance_reversal_after_wht_certificate.sql` |
| WHT certificates | Append-only certificate receipts, immutable full corrections, duplicate reference protection, journal integrity, facility/global rate resolution and certificate-backed outstanding view | `20261128150000_withholding_tax_receipt_certificate_posting.sql`, `20261128151000_scoped_configured_wht_rate_reader.sql`, `20261128153000_correct_claims_outstanding_actual_wht.sql`, `20261201160000_keep_provisional_wht_off_general_ledger.sql`, `20261201170000_accept_insurer_confirmed_actual_wht.sql`, `20261201180000_enforce_facility_wide_wht_certificate_reference.sql`, `20261201200000_auditable_wht_certificate_corrections.sql`, `20261202190000_revoke_client_execute_wht_rate_trigger.sql`, `20261202220000_enforce_facility_wht_certificate_reference_uniqueness.sql` |
| Individual claim cases | Claim case and immutable event tables, atomic lifecycle RPCs, facility/department authorization | `20261120170000_individual_claim_case_lifecycle.sql`, `20261208121735_department_scoped_claim_case_authorization.sql` |
| Diagnosis drafts | Facility-scoped draft table, audit trigger, immutable/validated persistence and safe grants | `20261104085000_claim_diagnosis_assistant.sql` |
| Prepared preauthorization | Canonical prepared-only submission register, document/version/audit relations, corrected finalizer and wrapper; preserve the legacy execution queue as disabled | `20260907140000_preauth_atomic_hardening.sql`, `20260907140000_preauth_versions_workflow_hardening.sql`, `20260907144000_preauth_document_integrity.sql`, `20260907144000_preauth_document_lifecycle.sql`, `20260907145000_preauth_audit_events.sql`, `20260907145000_preauth_workflow_transitions.sql`, `20260907150000_preauth_facility_tenancy_foundation.sql`, `20260907152000_preauth_facility_rls_hardening.sql`, `20260907160000_preauthorization_submission_lifecycle.sql`, `20260907170000_preauthorization_scope.sql`, `20260908100000_preauth_handoff_security.sql`, `20260908113000_preauth_rpc_boundary_hardening.sql`, `20261126150000_restore_prepared_preauthorization_handoff_contract.sql`, `20261126160000_harden_prepared_preauth_wrapper_security.sql`, `20261203100000_revoke_public_preauth_document_acl.sql` |
| Department delegation | Five department tables, scoped permission resolver, authority history, grants/revocations, expiry, member directory and lock-order hardening | `20261207144304_departmental_permission_delegation_foundation.sql`, `20261208121735_department_scoped_claim_case_authorization.sql`, `20261208131235_department_scoped_member_directory.sql`, `20261208151129_department_permission_grant_history_details.sql`, `20261209111927_department_permission_delegation_authority_history_details.sql`, `20261209143934_department_notification_recipient_scoping.sql`, `20261210091326_department_context_permission_resolversupabase.sql`, `20261210103358_department_permission_lock_order_and_concurrency_hardening.sql` |
| Notifications | Additive event/routing/read metadata, idempotent audit-to-notification fan-out, recipient scoping and indexes | `20261127170000_facility_wht_and_audit_notifications.sql`, `20261127180000_complete_operational_audit_coverage.sql`, `20261209143934_department_notification_recipient_scoping.sql` |
| Letterhead and logo storage | Allowlisted report reader; facility-scoped settings read/write RPCs; private logo bucket with public-read logos and membership/permission-scoped write policies | `20261125130000_report_letterhead_read_rpc.sql`, `20261128152000_facility_scoped_letterhead_settings.sql`, `20261201190000_secure_facility_logo_storage_access.sql`, `20261205092315_facility_letterhead_document_profiles.sql` |

The source migrations are reference implementations, not a command to replay them against production. The release bundle must reconcile their prerequisites and final definitions into a small set of new, uniquely versioned, forward-only migrations.

## Critical migration-provenance constraints

- The live migration ledger has 76 rows; the committed export has 74. A fresh read-only pairwise comparison confirmed that all 74 export rows match the live ledger exactly, with no export-only rows; the only missing export entries are `20261211145241` (`harden_live_public_anonymous_access`) and `20261211150831` (`restore_system_administrator_and_claims_settlement_permissions`). The original export fingerprint is unchanged: `00829ad425b2e09de5c8b832c7cb6d18e541b42328da48d813eb0b3bdcc307f5`.
- The repository has 182 source migration files.
- Three duplicate source-version groups exist at `20260907140000`, `20260907144000`, and `20260907145000`. In particular, the two `20260907144000` files both define `preauth_documents` and the same register RPC with materially different shapes.
- The production deployment workflow explicitly rejects duplicate migration prefixes and requires owner attestations for ledger reconciliation, restored-backup testing, and production approval.
- Do not rename or edit a migration already recorded in production. Do not manually insert/mark historical migration versions. Do not run `supabase db push --linked` as a shortcut.

The convergence package must use new migration identities and include postflight assertions for exact table/view kinds, columns, constraints, indexes, functions/signatures, SECURITY DEFINER/INVOKER modes, search paths, RLS policies, ACLs, triggers and Storage policy definitions.

## Data and row policy

### Rows that may be seeded

Only deterministic reference rows required for operation may be seeded, using idempotent upserts and reviewed allowlists. Examples include the initial department-delegable permission catalogue. Current core application permission keys and claims-settlement role mappings already exist.

### Rows that must not be fabricated

Do not create synthetic facilities, facility memberships, claim cases, claims, settlement periods, remittances, tax certificates, corrections, patient records, notification history, or audit history. Operational records must be created through authenticated application workflows or an owner-approved, validated import.

Existing historical WHT rates and amounts must remain unchanged. The live global rate is 7.5%, while an existing WHT record retains its 5% historical rate. The migration must preserve effective-period history rather than rewriting prior values.

## Financial invariants

For each insurer and claims period:

- Submitted gross, approved gross, rejected amount, cash received, provisional WHT, advice-confirmed actual WHT, received certificate WHT, and certificate corrections remain separate.
- A provisional WHT estimate never reduces the receivable.
- Advice-confirmed actual WHT is not a tax certificate and does not reduce the receivable until the corresponding valid certificate is recorded.
- A received certificate reduces the receivable only by the amount recorded on that certificate.
- A certificate correction posts a compensating journal and restores the receivable; the original receipt and correction remain immutable.
- Remittance reversals cannot invalidate a period with a linked WHT certificate.
- Legacy rows with unknown approved gross remain unknown; do not infer or backfill approved values from net payments.

## Feature activation matrix

Keep each build-time feature flag disabled until its own complete contract passes:
- `PREAUTH_HANDOFF`: canonical prepared-only tables, wrapper/helper security, document registry, idempotency and handoff tests.
- `CLAIM_CASES`: case/event tables, lifecycle RPCs, facility/department RLS and immutable event tests.
- `SETTLEMENT_EXCEPTIONS`: register/events, atomic RPCs, permission and concurrency tests.
- `SETTLEMENT_REMITTANCES`: remittance ledger, receipt-month view, period columns, reversal and reconciliation tests.
- `FACILITY_ADMIN`: owner/member RPCs, superuser authority, membership isolation and rate reader/writer tests.
- `CLAIM_DIAGNOSIS_DRAFTS`: facility-scoped persistence, audit and save/reload tests.
- `NOTIFICATION_EVENTS`: audit fan-out, recipient scoping, idempotency, read-state and notification-center tests.
- `DOCUMENT_LETTERHEAD`: allowlisted report settings RPC and report/PDF verification.
- `WHT_CERTIFICATE_RECEIPTS`: receipt/correction tables, append-only journal behavior and certificate-backed view tests.
- `FACILITY_LETTERHEAD`: facility settings RPCs, bucket, public-read object policy and cross-facility write isolation.

The Pages workflow currently hardcodes WHT certificate receipts and facility letterhead to false. Other flags are sourced from repository Actions variables and default to disabled if unset; their current secret/variable values were not available through the connector and must be checked by an authorized repository administrator before a deployment.

## Release gates

1. Complete the raw live migration-ledger export and exact-byte source crosswalk.
2. Resolve duplicate-version source ordering using verified historical Git objects/archives and the live resulting schema; preserve all production history.
3. Produce the forward-only convergence migrations and SQL contract tests.
4. Obtain an owner-approved backup artifact and restore it to an isolated, approved non-production target. No paid Supabase branch is to be created.
5. Apply the exact convergence bundle to the restored copy and run full schema, RPC, RLS, ACL, Storage, cross-facility, concurrency, idempotency, notification and financial invariant tests.
6. Obtain owner approval for the production migration and application release.
7. Apply only the reviewed release bundle, run the read-only postflight, then enable feature flags one by one and smoke-test each feature.
8. Keep backup development on hold; the deployment safety gate still requires a verified backup/restore artifact before production schema changes.

No production changes are authorized by this plan.
