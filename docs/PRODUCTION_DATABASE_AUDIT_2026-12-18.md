# CareFlow production database audit — 18 December 2026

## Scope and safety

This report records a read-only inspection of the intended production Supabase project, `claims tracker` (`jajfdgknctzqypdtvmxo`). Project status was `ACTIVE_HEALTHY` on PostgreSQL 17. No production DDL, DML, grants, RLS policies, Auth settings, Storage objects, migration-ledger entries, or feature flags were changed.

The repeatable read-only SQL inventory is `supabase/diagnostics/operational-release-audit.sql`.

## Live database baseline

- Project status: `ACTIVE_HEALTHY`; PostgreSQL 17.11.
- Public tables: 35; the broader public table/view catalog contains 36 public relations when the existing outstanding view is included.
- Live migration ledger: 76 rows; latest recorded version `20261211150831`.
- The committed `careflow-production-ledger-export.json` contains 74 rows; a fresh read-only comparison against the live ledger confirms the two omitted rows are `20261211145241` (`harden_live_public_anonymous_access`) and `20261211150831` (`restore_system_administrator_and_claims_settlement_permissions`). The export has no rows absent from the live ledger, and all 74 exported `(version, name)` pairs match exactly. The original export bytes retain SHA-256 `00829ad425b2e09de5c8b832c7cb6d18e541b42328da48d813eb0b3bdcc307f5`.
- Repository source currently contains 182 SQL migration files.
- Three duplicate source timestamp groups remain:
  - `20260907140000`: pre-authorization atomic hardening and version workflow hardening.
  - `20260907144000`: pre-authorization document integrity and lifecycle definitions.
  - `20260907145000`: pre-authorization audit events and workflow transitions.
- A direct source-filename-to-ledger-name comparison identifies only 15 exact filename matches. This is not proof that every unmatched source migration was never applied; it is evidence that source provenance is not reconciled.

## Missing operational relations

The live catalog confirms these 17 relations are absent:

| Area | Missing relation | Expected kind |
|---|---|---|
| Claims settlement | `claims_settlement_remittances` | Table |
| Claims settlement | `claims_settlement_receipt_months` | View |
| Settlement exceptions | `settlement_exceptions` | Table |
| Settlement exceptions | `settlement_exception_audit_events` | Table |
| WHT certificates | `withholding_tax_receipts` | Table |
| WHT certificates | `withholding_tax_receipt_corrections` | Table |
| Individual claims | `claim_cases` | Table |
| Individual claims | `claim_case_events` | Table |
| Individual claims | `claim_diagnosis_drafts` | Table |
| Prepared preauthorization | `preauthorization_submissions` | Table |
| Prepared preauthorization | `preauth_documents` | Table |
| Prepared preauthorization | `preauthorization_audit_events` | Table |
| Department permissions | `facility_departments` | Table |
| Department permissions | `department_memberships` | Table |
| Department permissions | `department_delegable_permissions` | Table |
| Department permissions | `department_permission_delegation_authorities` | Table |
| Department permissions | `department_permission_grants` | Table |

Existing similarly named relations are not substitutes:
- `preauth_submissions` is a legacy insurer-execution queue, not the prepared-only `preauthorization_submissions` register.
- `preauth_document_registry` is not `preauth_documents`.
- The current `audit_logs` table is not the preauthorization-specific `preauthorization_audit_events` contract.
- The existing `preauth_handoff_log` is not a replacement for those records.

The existing `facilities`, `facility_memberships`, `claims_settlement_periods`, `system_settings`, and `claims_outstanding_periods` objects must be extended, not recreated.

## Missing columns

Eleven columns required by the current source migrations are absent:

- `claims_settlement_periods.approved_gross_amount`
- `claims_settlement_periods.actual_receipt_date`
- `notifications.category`
- `notifications.entity_type`
- `notifications.entity_id`
- `notifications.facility_id`
- `notifications.actor_id`
- `notifications.action_url`
- `notifications.metadata`
- `notifications.read_at`
- `notifications.source_audit_log_id`

The earlier proposed `notifications.event_type` column is not part of the current source migration contract and should not be added without a demonstrated application requirement. The existing `notifications.read` boolean remains; `read_at` is additive read metadata.

## Missing functions and Storage

The following feature RPC groups are absent from the live public function catalog:
- Facility onboarding, membership and facility WHT rate: `create_facility_with_owner`, `add_facility_member_by_email`, `deactivate_facility_member`, `set_facility_provisional_wht_rate`, `get_configured_withholding_tax_rate`.
- Settlement remittances and reversals: `record_claims_settlement_remittance`, `reverse_claims_settlement_remittance`.
- Settlement exceptions: `record_settlement_exception`, `transition_settlement_exception_atomic`.
- WHT certificate posting and correction: `record_withholding_tax_receipt`, `correct_withholding_tax_receipt`.
- Individual claim lifecycle: `create_individual_claim_case`, `transition_individual_claim_case`.
- Report/facility letterhead: `get_report_letterhead_settings`, `get_facility_letterhead_settings`, `save_facility_letterhead_settings`.
- Department membership, delegation and grant/revocation RPCs listed in the source migration `20261207144304_departmental_permission_delegation_foundation.sql`.

The `facility-logos` Storage bucket is absent. Its policies must be installed only after the bucket and facility-folder access predicate are verified.

## Existing permission rows and data

- `app_permissions`: 17 rows.
- `role_permissions`: 65 rows.
- `claims.settlement.read` and `claims.settlement.write` are already present for `superuser`, `admin`, and `claims_officer`. Older blocker notes saying these keys are absent are stale.
- `role_permissions` has RLS enabled and zero client policies. Preserve deny-by-default access; do not add a broad read policy to silence the linter.
- Facilities and facility memberships currently contain zero rows; claims settlement periods and notifications also contain zero rows.
- Existing non-sensitive counts: claims 1, payments 1, withholding-tax entries 1, user roles 2, profiles 2.

The global `withholding_tax_rate` setting is 7.5%. One existing WHT record is retained at its historical 5% rate. Do not rewrite historical tax rates or financial records as part of schema release.

## Financial integrity blocker

The current `claims_outstanding_periods` view still uses the legacy `withholding_tax` aggregate and subtracts it from outstanding receivables. It does not join the certificate receipt register or net append-only corrections. This is not safe as the official certificate-backed receivables source.

The intended source migration chain separates provisional estimates, advice-confirmed actual WHT, received certificate credits, and certificate corrections. Only a valid received certificate should reduce the receivable as a WHT credit. Provisional WHT and advice-only WHT must remain separately visible and must not be treated as a certificate-backed credit.

## Security and performance findings

Supabase's current issue scan reports:
- A `SECURITY DEFINER` event-trigger function `public.rls_auto_enable()` with PUBLIC/anonymous execute ACL. It is attached to DDL event-trigger behavior; inspect its event-trigger registration and invocation constraints before changing its ACL.
- Authenticated-executable `SECURITY DEFINER` helpers: `current_user_has_any_role`, `current_user_has_permission`, `get_my_permissions`, and `user_has_facility_access`. Review each helper and its callers; do not blanket-revoke.
- Leaked-password protection is disabled. This requires an owner-approved Auth setting change.
- 76 unused-index informational findings. Do not drop indexes without workload and query-plan evidence.
- RLS enabled without a policy on `role_permissions`; this is intentional deny-by-default behavior and must be preserved.

## Release sequence

1. Refresh the production ledger export and resolve its 74-versus-76 row discrepancy.
2. Reconcile all 76 live ledger entries against source SQL and recover the three duplicate-timestamp migration pairs in their correct order.
3. Build a forward-only convergence package for only the verified missing contracts; never replay all 182 source files against production.
4. Rehearse the exact package against an approved isolated restored database. No paid Supabase branch is to be created.
5. Apply the additive schema, constraints, indexes, private helpers, RPC wrappers, RLS policies and grants in dependency order.
6. Run schema, RPC, RLS, cross-facility isolation, idempotency, reversal, notification and financial reconciliation tests.
7. Verify the certificate-backed outstanding view against preserved historical records.
8. Enable each feature flag individually only after its complete capability contract passes.
9. Run end-to-end UAT and obtain the production release approval.

## Current disposition

No production writes were performed. No missing object was fabricated or enabled merely to remove a UI warning. The next production-changing step is gated on the reconciled migration package and isolated restore rehearsal.
