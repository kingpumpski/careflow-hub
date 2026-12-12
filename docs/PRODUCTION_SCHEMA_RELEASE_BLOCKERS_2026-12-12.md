# Production schema release blockers — 2026-12-12

## Executive status

**Production release remains blocked.** This is a read-only status record based on the connected Supabase project `jajfdgknctzqypdtvmxo`, repository main at `8b9f44195a216c3ef5647a935c21626bd67c5d1e`, and the migration-provenance audit described below.

No production DDL, migration repair, grants, Auth changes, Edge Function deployment, facility creation, or operational data mutation is authorized by this record. Existing facility and business records must remain unchanged.

## Live project and ledger verification

- Supabase project: `claims tracker` / `jajfdgknctzqypdtvmxo`
- Project status: `ACTIVE_HEALTHY`
- PostgreSQL: 17.11
- Live migration ledger: **76 rows**
- Latest live versions:
  - `20261211145241_harden_live_public_anonymous_access`
  - `20261211150831_restore_system_administrator_and_claims_settlement_permissions`

The December 11 security migrations are present in the live ledger. They do not constitute release of the newer operational schema listed below.

## Directly verified missing relations

A read-only catalog query found all 17 of these relations absent:

1. `settlement_exceptions`
2. `settlement_exception_audit_events`
3. `claims_settlement_remittances`
4. `claims_settlement_receipt_months`
5. `withholding_tax_receipts`
6. `withholding_tax_receipt_corrections`
7. `claim_cases`
8. `claim_case_events`
9. `claim_diagnosis_drafts`
10. `preauthorization_submissions`
11. `preauth_documents`
12. `preauthorization_audit_events`
13. `facility_departments`
14. `department_memberships`
15. `department_delegable_permissions`
16. `department_permission_delegation_authorities`
17. `department_permission_grants`

The following expected columns are also absent:
- `claims_settlement_periods.approved_gross_amount`
- `claims_settlement_periods.actual_receipt_date`
- `notifications.event_type`
- `notifications.read_at`

A live row-count query returned zero rows in `facilities`, `facility_memberships`, and `claims_settlement_periods`. This does not authorize seeding facilities or assigning legacy operational rows to a facility.

## Financial and operational activation rules

Until the corresponding schema and behavior are verified, keep these capabilities disabled:

- Certificate-backed WHT receivable credits and official outstanding/aging schedules.
- Settlement remittance, receipt-month, exception and reversal workflows.
- Claim-case lifecycle and diagnosis draft persistence.
- Department creation, membership, permission delegation and grant/revoke RPCs.
- Facility onboarding/member management and facility-specific letterhead persistence.
- Prepared-preauthorization handoff persistence.

The outstanding view must not treat provisional WHT or unverified certificate amounts as cash or certificate-backed receivable credits. Submitted gross, approved gross, rejected amount, actual WHT, cash remittance, and received tax-certificate evidence remain distinct accounting facts.

## Migration provenance: unresolved

The retained exact-byte audit used SHA-256 over original UTF-8 SQL bytes with no whitespace or SQL normalization. The original production export fingerprint was:

`00829ad425b2e09de5c8b832c7cb6d18e541b42328da48d813eb0b3bdcc307f5`

Prior audit result for that export:
- 76 ledger rows and 169 repository SQL source files.
- 0 exact byte-identical matches.
- 22 token-equivalent candidate-only rows.
- 1 ambiguous token candidate.
- 51 unresolved ledger rows.
- 56 rows with filename hints; 18 without filename hints.
- Three duplicate source timestamp groups:
  - `20260907140000`: `preauth_atomic_hardening` / `preauth_versions_workflow_hardening`
  - `20260907144000`: `preauth_document_integrity` / `preauth_document_lifecycle`
  - `20260907145000`: `preauth_audit_events` / `preauth_workflow_transitions`

The export fingerprint is an integrity identifier, not proof of completeness or provenance. Token-equivalent candidates and filename hints are not evidence that a migration ran. Do not rewrite old migrations, mark migrations applied, delete duplicate files, or use the disposable normalizer against the production migration directory. Temporary duplicate-version normalization is allowed only in an isolated disposable replay.

Required next provenance work:
1. Export the live ledger including the complete recorded SQL statements and preserve the raw export unchanged.
2. Recompute and record the export SHA-256.
3. Obtain available historical deployment artifacts/CI logs/release commits from the project owner.
4. Map every ledger row to a source migration or documented unavailable historical artifact; label exact, semantic candidate, ambiguous and unresolved distinctly.
5. Resolve the three duplicate timestamp groups only for a future forward-only release plan; preserve deployed ledger history.
6. Produce a reviewed dependency-ordered pending migration manifest, with checksums, prerequisites, expected object effects and postflight assertions.

## Restored-database rehearsal: hard stop

A verified full-system backup and restore rehearsal has **not** been established. Backup development remains on hold and PR #128 remains untouched. The migration replay against disposable PostgreSQL is not a substitute for restoring the actual production database and Storage evidence.

Do not create a paid Supabase branch or paid project as a workaround. The restore gate requires an owner-approved, already available backup mechanism and an isolated non-production destination with appropriate access. The restore must verify database, Auth and Storage integrity without modifying production.

After a valid restore:
- Rehearse the complete proposed forward-only migration sequence.
- Run all SQL contract tests and two-facility isolation/authorization behavior tests.
- Verify settlement matching, actual WHT, certificate receipt/correction, reversals, month boundaries, claim cases, department delegation, notifications and document letterhead behavior.
- Compare before/after record counts and representative checksums; verify no existing row was silently assigned to a facility.
- Run the canonical production preflight and review every ACL, policy, function grant, view and SECURITY DEFINER contract.

## Current Supabase security findings

The current project issue scan reports:
- Leaked-password protection disabled (owner-approved Auth configuration change and login/reset testing required).
- Four authenticated-callable SECURITY DEFINER helper RPC warnings: `current_user_has_any_role`, `current_user_has_permission`, `get_my_permissions`, and `user_has_facility_access`.

These helper functions are caller-scoped authorization helpers used by application policies/UI. Do not blanket-revoke or convert them without reviewing every caller and proving equivalent RLS behavior. The warning is a review item, not an automatic instruction to remove required permissions.

## Release sequence and stop conditions

1. Close the test/CI review on the prepared-handoff RPC-only write contract.
2. Obtain the complete raw migration export and provenance evidence.
3. Complete the migration crosswalk and dependency-ordered release manifest.
4. Obtain and verify an approved backup; complete database/Auth/Storage restore rehearsal in isolated non-production infrastructure.
5. Run full migration replay and multi-role/multi-facility behavioral acceptance against the restored copy.
6. Obtain owner approval for facility ownership mapping, Auth password policy and production deployment window.
7. Re-check project identity, live ledger fingerprint, schema preflight, backup evidence and reviewed SQL immediately before deployment.
8. Apply only reviewed pending forward-only migrations in controlled units; stop on any unexpected result.
9. Re-run postflight and verify accounting invariants, permission boundaries and no legacy data reassignment.

**Until steps 2–6 pass, production release remains blocked.** A successful source build or disposable migration replay is not a substitute for provenance and restored-copy evidence.
