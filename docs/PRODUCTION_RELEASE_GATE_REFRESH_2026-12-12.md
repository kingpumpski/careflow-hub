# Production release-gate refresh — 2026-12-12

This is a read-only evidence refresh for the owner-confirmed production Supabase project `jajfdgknctzqypdtvmxo`. It does not authorize or perform a production release.

## Safety boundary

- No production DDL, DML, grants, RLS, Auth, Storage, Edge Function, or migration-ledger changes were made for this refresh.
- Do not run `supabase db push --linked`, manually insert migration-ledger rows, or infer that a source migration is applied from a filename or feature description.
- Do not seed facility, membership, claim, or settlement data in production.
- Backup implementation and PR #128 remain on hold and untouched.
- No paid Supabase branch or replacement project is to be created without explicit owner approval.

## Fresh live schema observations

The following 17 expected relations are absent from `public`:

- Settlement: `settlement_exceptions`, `settlement_exception_audit_events`, `claims_settlement_remittances`, `claims_settlement_receipt_months`.
- Tax certificates: `withholding_tax_receipts`, `withholding_tax_receipt_corrections`.
- Claim cases: `claim_cases`, `claim_case_events`, `claim_diagnosis_drafts`.
- Prepared preauthorization: `preauthorization_submissions`, `preauth_documents`, `preauthorization_audit_events`.
- Department delegation: `facility_departments`, `department_memberships`, `department_delegable_permissions`, `department_permission_delegation_authorities`, `department_permission_grants`.

The following expected columns are absent:

- `claims_settlement_periods.approved_gross_amount`
- `claims_settlement_periods.actual_receipt_date`
- `notifications.event_type`
- `notifications.read_at`

The live counts for `facilities`, `facility_memberships`, and `claims_settlement_periods` were each zero at the time of this read-only check. This is not permission to seed or alter production records.

A selected set of candidate RPC signatures was also checked and was not found. Those probes are not a canonical RPC inventory: release tooling must derive the exact expected public and private signatures from the authoritative source migrations, not from guessed generic function names or parameter lists.

## Functional release implications

### Claims settlement and certificate-backed WHT

The legacy `claims_outstanding_periods` view must not be treated as the official receivables/aging source. It does not enforce the certificate-backed WHT rule and does not represent the complete approved-gross, rejection, remittance, actual-WHT, certificate-receipt, and correction lifecycle.

Do not publish official outstanding balances or aging until the replacement view and its source relations are released and verified. Provisional WHT, actual WHT, and received certificate-backed WHT must remain distinct. A provisional deduction is not a tax certificate receipt.

### Departmental permissions

The five department-delegation relations are absent. Department-scoped grants must remain unavailable until the full migration chain, authority/supervisor constraints, lifecycle locking, revocation/expiry behavior, and context-aware permission resolver are tested together. Do not fold department grants into the global permission resolver prematurely.

### Prepared preauthorization

The canonical prepared-only relation `public.preauthorization_submissions` is absent. The live private finalizer was previously observed to reference both the legacy insurer execution queue and the misspelled `public.pre_auth_submissions`, with legacy queue-state semantics. The repository migration `20261126150000_restore_prepared_preauthorization_handoff_contract.sql` corrects the source contract, but is not evidence of production deployment.

Keep this feature disabled until the canonical table, RLS, trigger, private finalizer, public SECURITY INVOKER wrapper, exact grants, and idempotency tests all pass against a restored copy. The feature prepares internal documents and an email handoff; it does not submit to or receive approval from an insurer.

### Permission helpers and Auth

Do not blanket-revoke authenticated execution from permission helper functions used by RLS and application permission resolution. Review each helper's caller graph, SECURITY DEFINER status, fixed search path, subject identity, and grants individually in the restored copy. Leaked-password protection remains an owner-approved Auth configuration decision and was not changed.

## Migration provenance

The live `supabase_migrations.schema_migrations` table has 76 rows, and all 76 rows contain recorded SQL statement payloads. The recorded payloads total approximately 229,966 SQL characters. Two latest December 11 source files were previously verified as exact UTF-8 byte matches to their corresponding live ledger statements:

- `20261211145241_harden_live_public_anonymous_access.sql`
- `20261211150831_restore_system_administrator_and_claims_settlement_permissions.sql`

The repository currently contains 182 migration SQL files. These facts do not establish a complete historical crosswalk. Earlier token/name matching was exploratory and is not deployment proof. All 76 live statement payloads must be exported unchanged and compared to every source file using SHA-256 over exact UTF-8 bytes; historical Git objects and archives should be examined for renamed or missing sources. Duplicate source-version groups must be resolved without rewriting applied history.

Read-only live-ledger export:

```sql
select json_agg(
  json_build_object(
    'version', version,
    'name', name,
    'statements', to_json(statements),
    'created_by', created_by,
    'idempotency_key', idempotency_key,
    'rollback', to_json(rollback)
  )
  order by version
)::text as ledger_export
from supabase_migrations.schema_migrations;
```

Save the returned JSON without reformatting, then run:

```powershell
npm run audit:migration-statements -- --ledger .\\careflow-production-ledger-live.json --json
```

The resulting crosswalk must distinguish exact byte match, historically recovered exact match, ambiguous candidate, and unresolved row. Token similarity is investigative evidence only. Do not repair or edit production migration history.

## Restored-database gate

A disposable PostgreSQL migration replay is not a production backup restore. A release rehearsal still requires:

1. An owner-approved backup artifact identity, timestamp, and integrity checksum.
2. An isolated non-production restore destination approved by the owner.
3. Restore logs and verification of database, Auth, and Storage recovery.
4. Schema, policy, ACL, record-count, relationship, and storage-object reconciliation.
5. Financial invariants for claim gross/approved/rejected values, cash remittances, provisional/actual/certified WHT, corrections, and outstanding balances.
6. Facility-scoped positive and negative authorization tests, concurrency tests, and application smoke tests.
7. A successful full migration-chain rehearsal and postflight contract report.

No restore destination or verified backup artifact was available during this refresh. The restored-database gate therefore remains blocked. Do not restore into production.

## Repository delivery since prior refresh

- PR #311 merged: private prepared-handoff finalizer security contract tests.
- PR #312 merged: documentation of live migration-ledger SQL payload evidence. Its CI, quality, dependency audit, disposable migration tests, and main-branch deployment checks passed.
- PR #128 remains untouched and open/on hold.

## Safe next sequence

1. Receive and preserve the raw live-ledger export and fresh audit JSON.
2. Complete the exact-byte and historical Git-object provenance crosswalk; publish a checksummed, dependency-ordered release manifest with prerequisites and postflight assertions.
3. Obtain the owner-approved backup and isolated restore destination; verify the restore before any schema release.
4. Replay the complete migration chain in that restored copy, run source SQL tests, RLS/ACL/RPC tests, settlement financial invariants, and facility/department authorization tests.
5. Refresh the read-only production preflight and Security Advisor evidence.
6. Obtain explicit owner approval for a coordinated release; only then consider the protected production migration and matching application/Edge Function deployment.

Until all gates pass, production remains unchanged and the affected production features remain disabled.
