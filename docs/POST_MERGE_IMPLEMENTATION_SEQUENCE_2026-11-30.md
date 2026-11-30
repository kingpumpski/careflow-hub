# CareFlow Hub — post-merge implementation and release sequence

**Snapshot:** 2026-11-30  
**Repository baseline:** `4eb9e308408a4785e85571e73093eb8ef8933595`  
**Production project inspected read-only:** `jajfdgknctzqypdtvmxo` — intended production identity still requires explicit confirmation before any production write or deployment.

This is a sequencing record, not production deployment approval. Repository merges and disposable-database tests do not change the hosted Supabase schema.

## Completed source-control tranche

The following PRs are merged to `main`:

- #176 — enforce facility-approved settlement WHT rate and actual-WHT calculation at the database boundary.
- #177 — correct the blocker-register ACL description.
- #179 — correct the facility/notification blocker evidence.
- #180 — align the remittance-ledger SQL contract test with the authoritative aggregation implementation.
- #182 — make the facility-notification release diagnostic compatible with both permission-key column variants and respect explicit disabled grants.
- #184 — align facility-administration SQL tests with the final superuser-only SECURITY DEFINER wrapper boundary and private-helper ACLs.
- #185 — document controlled facility bootstrap, legacy ownership mapping, reconciliation and cross-facility verification.

PRs #184 and #185 each passed Dependency Security Audit, CI, CareFlow Quality Gate and Disposable PostgreSQL Migration Tests. The disposable migration workflow replayed the complete repository migration chain and ran the SQL contract suite successfully.

PR #128 is intentionally left untouched. Backup feature development remains paused.

## Latest read-only production diagnostic evidence

The facility/notification release preflight returned **13 BLOCKED, 3 PASS and 1 INFO**. This is one targeted diagnostic result; it must not be added to or described as the separate 48 BLOCKED / 16 PASS / 2 REVIEW result from the broader production release preflight.

The 13 targeted blockers were:

1. Audit-to-notification fan-out trigger.
2. Claim diagnosis draft persistence relation.
3. Claims-officer settlement permission catalogue entries and enabled role grants.
4. Report letterhead reader RPC and role scope.
5. Facility onboarding RPC signatures.
6. Facility test-environment readiness (no test facility; diagnostic does not create one).
7. Production migration-ledger head remains `20260921160938`.
8. Notification metadata columns.
9. Operational audit-trigger coverage.
10. Canonical prepared pre-authorization handoff relation and SECURITY INVOKER wrapper contract.
11. Security-audit notification trigger.
12. Settlement advice columns `approved_gross_amount` and `actual_receipt_date`.
13. Settlement exception, claim-case, remittance and receipt-month objects.

The three PASS results were audit-log read protection, facility base tables, and notification recipient isolation. The INFO result reported zero facilities and zero memberships.

These findings remain a snapshot of the connected project at the time of the read-only query. Re-run diagnostics after any approved deployment; do not treat source migrations or passing disposable tests as evidence that production has changed.

## Ordered next implementation sequence

### Gate 0 — confirm environment and preserve release safety

- Obtain explicit confirmation that `jajfdgknctzqypdtvmxo` is the intended production project before any write/deployment action.
- Keep production actions read-only until separate explicit approval is given.
- Keep backup feature development paused and do not modify PR #128.
- Do not create facilities, memberships, or assign legacy records by inference.
- No production migration push, ledger repair, DDL, DML, grants, RLS, Auth, Storage, Edge Function deployment or feature-flag activation is authorized by this document.

### Sequence 1 — finish migration provenance before selecting a production release order

- Preserve the original production migration-ledger export and calculate its SHA-256.
- Run `npm run audit:migration-statements -- --ledger <export>` and retain the machine-readable output.
- Disposition every exact, ambiguous and unmatched statement using deployed catalog/function evidence and Git history.
- Resolve the three duplicate source timestamp groups through an explicit reviewed crosswalk; do not rename or rewrite historical source migrations to make timestamps unique.
- Build a single ordered, forward-only release manifest and rehearse it on a verified restored copy.
- An exact-byte mismatch is not proof that a migration was not applied.

### Sequence 2 — facility and core-data isolation

- Review the merged facility-admin boundary and core operational RLS migrations together.
- Complete the row-by-row ownership map for the eight legacy operational tables: insurers, client companies, doctors, procedures, patients, claims, payments and withholding tax.
- Require data-owner evidence for each legacy row; quarantine unknown/conflicting ownership rather than assigning it to the first facility.
- On a restored copy, verify two-facility read/write isolation, NULL legacy-row behavior, audit coverage and superuser-only facility bootstrap.
- Do not create a production facility or membership until the initial owner and facility details are confirmed and approved.

### Sequence 3 — settlement and claims operations

- Release the approved-gross and actual-receipt-date contract, remittance/reversal ledger, receipt-month view, settlement exception lifecycle and individual claim-case lifecycle only after the provenance and restore gates.
- Verify same-cycle matching, duplicate advice protection, idempotent remittance, reversal exclusion, actual receipt-date grouping, facility/insurer scoping and REST response shapes.
- Add the dedicated `claims.settlement.read` and `claims.settlement.write` catalogue/role mappings only after confirming the application permission contract.
- Verify the claims officer role without broadening accounts-officer or cross-facility access.

### Sequence 4 — WHT certificate accounting

- Keep certificate capture disabled until the receipt table/RPC, immutable receipt contract, facility-approved rate reader and certificate-backed outstanding view are verified in the restored-copy rehearsal and production catalog.
- Preserve three distinct values: provisional WHT on submitted claims, advice-confirmed actual WHT on approved gross, and certificate-backed WHT actually received.
- Only received certificate amounts may reduce Accounts Receivable.
- Verify certificate idempotency, duplicate protection, journal balancing, reversal of provisional WHT exactly once, partial certificates and no insurer-paid-WHT cash/bank posting.
- Do not rewrite historical provisional rates without a documented effective-rate decision.

### Sequence 5 — facility and report letterhead

- Keep facility-specific saving disabled until the facility get/save RPCs, `settings.manage` checks, scoped `facility-logos` bucket/policies and generated-document behavior are verified.
- Keep report letterhead as an independent capability with its own allowlisted reader contract and security review.
- Verify a facility cannot read or overwrite another facility's settings or logo.
- Do not fall back to shared `system_settings` for facility-specific branding.

### Sequence 6 — notifications, audit and prepared pre-authorization

- Verify notification metadata, audit/security-audit fan-out triggers, event idempotency, redaction and recipient-only RLS.
- Restore claim-diagnosis draft persistence with facility scoping and save/reload tests.
- Release the canonical prepared-only pre-authorization relation and helper ACL correction only after checking wrapper/helper security mode, empty search paths, effective EXECUTE privileges and immutable handoff snapshots.
- Pre-authorization remains a document-preparation and officer-review handoff only; it must not submit to insurers or imply delivery or approval.

### Sequence 7 — production activation

- After the restored-copy rehearsal and explicit production approval, deploy only the reviewed forward-only migration manifest.
- Re-run the broad and targeted read-only diagnostics, role-effective ACL checks, REST contract checks and controlled behavior tests.
- Enable each feature flag independently only after its own exact production database and Storage contracts pass.
- Record deployment commit, migration evidence, before/after diagnostics and rollback/forward-recovery decision.

## Release decision

Production schema release remains **BLOCKED**. WHT certificate capture and facility-specific letterhead saving remain disabled. The legacy outstanding-balance view must not be treated as certificate-backed receivables. No production changes were made by the work recorded here.
