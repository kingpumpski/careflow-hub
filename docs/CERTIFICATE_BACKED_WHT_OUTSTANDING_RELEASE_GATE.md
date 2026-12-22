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

The supplied historical provenance scan used ledger export SHA-256
`3b8b1761bfec5ff91ad9e20cffa3e39d346ebba8662515f42e9f580fbb9643ed` and reported:

- 76 production ledger rows.
- 0 byte-identical source matches in the current migration tree.
- 0 byte-identical source matches in reachable Git history.
- 2 ambiguous historical source matches.
- 74 ledger rows with no exact source match.

The two ambiguous rows each have two historical candidate paths. The remaining 74 rows have no byte-identical source identified in the scanned refs. A non-match does not prove non-deployment, but the evidence is insufficient to reconstruct and safely replay the production migration sequence.

## Required next gates

1. Run the token-equivalence crosswalk as a navigation aid only; manually review every candidate against the exported SQL and its dependencies.
2. Recover any missing source migrations from the original development environment, backups, archived branches, CI artifacts, or other authoritative records.
3. Build a version/name/content crosswalk and resolve the two duplicate-content candidates without choosing by filename alone.
4. Restore the production snapshot into an isolated PostgreSQL 17 environment and rehearse the complete forward-only convergence sequence, including existing data, constraints, RLS, grants, triggers, and dependent views.
5. Verify certificate receipt posting, partial/full certificate balances, advice-only behavior, duplicate prevention, immutability, auditability, and facility-scoped permissions.
6. Obtain explicit release approval before any production DDL, DML, grants, RLS, or migration-ledger change.

No production database changes are authorized by this document. Do not replay historical migrations or apply the two WHT migrations directly to production.
