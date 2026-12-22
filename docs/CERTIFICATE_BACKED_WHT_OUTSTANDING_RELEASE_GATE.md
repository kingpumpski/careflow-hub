# Certificate-backed WHT outstanding release gate

**Status:** Release blocked pending production convergence and restored-database rehearsal.

## Financial invariant

Only withholding-tax certificate amounts actually received and recorded as certificate evidence may reduce the insurer receivable. Provisional WHT and WHT stated on payment advice remain visible as informational values; neither is a tax-certificate receipt. The outstanding calculation must therefore subtract the certified receipt aggregate, not the provisional or advice-actual aggregates.

The intended forward migration pair currently present in the repository is:

- `20261128150000_withholding_tax_receipt_certificate_posting.sql` — certificate receipt register, immutable receipt evidence, permission checks, and the non-cash tax-credit journal.
- `20261128153000_correct_claims_outstanding_actual_wht.sql` — separates provisional, advice-actual, and certified WHT in the outstanding view and subtracts only certified WHT.

Their presence in Git is source-code evidence only. It does not prove that either migration was deployed to production.

## Production evidence reviewed

The PostgreSQL 17 schema-only snapshot supplied on 2026-12-21 was inspected without applying SQL. It showed:

- `claims_outstanding_periods` exists, but its definition aggregates `withholding_tax.tax_amount` without restricting the aggregate to actual rows; the actual-entry count is used separately for classification.
- No `withholding_tax_receipts` relation was present in the snapshot.
- No certificate reference or receipt linkage was present in the inspected `withholding_tax` table definition.

This is incompatible with the certificate-backed receivable rule. Until corrected and verified, the existing outstanding value must not be represented as a certificate-backed official receivable or aging balance.

## Read-only diagnostic contract

The operational release audit now emits `withholding_tax_integrity` with these checks:

- `certificate_receipt_table_exists`
- `view_references_certificate_receipts`
- `view_exposes_certified_wht`
- `outstanding_expression_found`
- `outstanding_subtracts_certified_wht`
- `outstanding_subtracts_advice_actual_wht`
- `outstanding_subtracts_provisional_wht`
- `certificate_backed_outstanding_safe`

The final flag is true only when the receipt relation exists, the view references it, the outstanding expression subtracts certified WHT, and it does not subtract advice-actual or provisional WHT. The diagnostic is read-only; it does not create, alter, grant, revoke, or update database objects or records.

## Migration provenance gate

The historical provenance and token-equivalence reports used ledger export SHA-256
`3b8b1761bfec5ff91ad9e20cffa3e39d346ebba8662515f42e9f580fbb9643ed`. The 76-row ledger scan found no byte-identical source matches in the current migration tree or reachable Git history. The subsequent token crosswalk report, `careflow-migration-provenance-crosswalk-20261222.json`, reports:

- 76 production ledger rows; 0 exact byte matches.
- 22 unique token-equivalent source candidates (candidate-only, not verified provenance).
- 1 row with multiple token-equivalent candidates.
- 53 rows unresolved after token comparison.
- 0 skipped rows, 0 source tokenization errors, and 0 source reuse conflicts.
- 58 filename hints, which are weaker than token candidates and are not proof of identity.

The remaining ambiguous token row is `20260921160938` (`fix_facility_policy_recursion_runtime`), with two token-equivalent candidates: `20260910113000_system_admin_facility_select.sql` and `20260921161000_fix_facility_rls_runtime_recursion.sql`. The ledger export contains the SQL statement text, and both candidate files have the same token sequence after the crosswalk's permitted lexical normalization, so token comparison alone cannot distinguish them.

Git chronology provides corroborating—but not conclusive—evidence for the 21 September candidate: the ledger version timestamp corresponds to 2026-09-21 16:09:38 UTC, and the candidate file was committed at 16:10:19 UTC in [commit 09d541a](https://github.com/kingpumpski/careflow-hub/commit/09d541a33c0b38f2c77dbff1f42b9263d2efd7f6), 41 seconds later. The 10 September candidate was committed at 11:56:08 UTC in [commit 4d0bc4c](https://github.com/kingpumpski/careflow-hub/commit/4d0bc4c6ebd280a004ced0969352f09c840ee5ae). The timestamp/name/commit chronology makes the 21 September file the stronger candidate, but it does not prove that this file was the deployed source or that its effects remain in production. Keep the row classified as ambiguous until supported by authoritative deployment evidence.

The previously ambiguous `20260908222307` row now has one token-equivalent candidate, `20260908220926_add_system_calculated_outstanding_periods.sql`; this is still only a candidate and must be reviewed against the exported SQL and surrounding migration history.

The 53 unresolved rows have no token-equivalent source identified in the scanned refs. A non-match does not prove non-deployment, and a token match does not prove semantic equivalence or deployment.

### Ledger-export SQL body integrity check

A separate structural check of the supplied 76-row ledger export found that all 76 rows contain exactly one non-empty SQL string in `statements`, with no missing/duplicate versions or non-string statement values. The SHA-256 of each row's UTF-8 SQL string matches the corresponding `statementSha256` in the token-crosswalk report (76 of 76 verified). This means the export preserves a hash-verifiable SQL body for every recorded ledger row, including rows for which no Git source file was found.

These are **ledger-reconstructed SQL bodies**, not recovered original migration files: comments and original file formatting are not guaranteed to be preserved. They can support a controlled offline replay package after review, but they do not establish exact source-file provenance, prove current database effects, or authorize production replay. Any reconstructed package must remain outside `supabase/migrations/` until separately approved and must never update the production migration ledger.

## Required next gates

1. Build a deterministic offline archive from the 76 ledger `statements` strings, preserving each SQL body byte-for-byte and emitting a version/name/hash manifest; keep it outside `supabase/migrations/`.
2. Manually review all 22 unique token-equivalent candidates against the ledger SQL bodies, historical Git blobs, dependencies, and available deployment evidence; do not treat them as proven provenance.
3. Keep the facility-policy row marked ambiguous unless authoritative evidence establishes which historical source file was deployed; the 21 September commit chronology is corroborating context only.
4. Review all 76 ledger-reconstructed SQL bodies for destructive operations, ordering, platform dependencies, data assumptions, RLS/grants, and trigger/function dependencies. Recover original files where comments, metadata, or exact source provenance are needed.
5. Restore the production schema snapshot into an isolated PostgreSQL 17 Supabase-compatible environment and rehearse the reconstructed sequence plus forward-only convergence, using representative synthetic data where data-dependent behavior must be tested.
6. Verify certificate receipt posting, partial/full certificate balances, advice-only behavior, duplicate prevention, immutability, auditability, and facility-scoped permissions.
7. Obtain explicit release approval before any production DDL, DML, grants, RLS, or migration-ledger change.

No production database changes are authorized by this document. Do not replay historical migrations or apply the two WHT migrations directly to production.
