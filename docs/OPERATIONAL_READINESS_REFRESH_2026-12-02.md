# CareFlow Hub operational readiness refresh — 2026-12-02

**Repository baseline:** `main` after PR #243, merge commit `32125b4a8ca583f23fe7dd311745e5fb6ba6208e`  
**Production project:** `jajfdgknctzqypdtvmxo`  
**Evidence type:** repository and read-only production catalog refresh  
**Release decision:** production database release remains blocked

This report records the current operational gate and implementation order. It does not authorize production DDL/DML, migration-ledger repair, grants, RLS changes, Auth/Storage/Edge Function changes, deployments, facility creation, backfills, or feature-flag changes.

## 1. Current verified baseline

A fresh Supabase project check reports:
- Project status: `ACTIVE_HEALTHY`
- PostgreSQL: `17.11`
- Region: `eu-west-1`

A fresh read-only SQL query reports:
- Production migration ledger: **74 rows**
- Public schema: **35 base tables**
- `facilities`: **0 rows**
- `facility_memberships`: **0 rows**
- `claims_settlement_periods`: **0 rows**
- `insurance_companies`: **14 rows**
- `claims`: **1 row**
- `payments`: **1 row**
- `withholding_tax`: **1 row**
- `app_permissions`: **15 rows**
- `role_permissions`: **59 rows**

The production ledger export and provenance audit remain the evidence base. Exact-byte comparison found no byte-identical current source match for the 74 production statements. The token audit found 22 candidate-only matches, one ambiguous match, and 51 unresolved ledger rows. These findings do not mean that the migrations were not applied.

### Facility RLS ambiguous row

Ledger row `20260921160938` / `fix_facility_policy_recursion_runtime` now has a documented preferred source candidate:
`20260921161000_fix_facility_rls_runtime_recursion.sql`.

Its commit name/message/time and token fingerprint are the strongest fit. A read-only `pg_policies` inspection confirms the two corresponding SELECT policy effects currently exist. The other candidate is token-equivalent, and no deployment artifact ties either source blob to the production ledger row. Classification remains **ambiguous / preferred candidate only**. See PR #243 and `docs/database/facility-rls-migration-provenance-2026-12-02.md`.

## 2. Missing production relations

The latest exact-name catalog probe reports these relations missing:

| Capability area | Missing relations |
|---|---|
| WHT certificate accounting | `withholding_tax_receipts`, `withholding_tax_receipt_corrections` |
| Claims settlement | `claims_settlement_remittances`, `claims_settlement_receipt_months` |
| Settlement exceptions | `settlement_exceptions`, `settlement_exception_audit_events` |
| Individual claim cases | `claim_cases`, `claim_case_events` |
| Prepared pre-authorization handoff | `preauthorization_submissions`, `preauth_documents` |
| Facility letterhead | `facility_letterhead_settings` |
| Claim diagnosis persistence | `claim_diagnosis_drafts` |

The same probe tested a set of exact RPC signatures and found those exact signatures absent. A signature probe is not a complete overload inventory; the capability preflight must enumerate all overloads and compare full identity arguments, result types, security mode, search path, and ACLs before any RPC is classified as definitively absent or compatible.

Known production schema gaps remain:
- `claims_settlement_periods` lacks `approved_gross_amount` and `actual_receipt_date`.
- The current `claims_outstanding_periods` view is not certificate-backed and must not represent WHT certificate credits in receivables.
- Facility-specific letterhead settings RPCs, `facility-logos` bucket and scoped Storage policies are not verified as deployed.
- Prepared-only handoff remains blocked; do not route it through the legacy insurer submission queue.

## 3. Operational release blockers

### A. Facility tenancy and legacy data ownership — BLOCKED

Production has zero facilities and zero memberships. The existing operational tables contain legacy records, but there is no approved ownership mapping. Do not infer facility ownership from insurer, names, email domains, creator IDs, or timestamps. Obtain a signed data-owner mapping register and approval before any facility bootstrap or backfill.

### B. Claims settlement remittance workflow — BLOCKED

The remittance and receipt-month relations are missing; the period table lacks approved gross and actual receipt date. Before release, verify same-company/month/year matching, idempotency, reversal history, exception creation, approved gross, rejected amounts paid, and provisional-versus-actual WHT separation. A remittance must reconcile against the submitted claim cycle, not silently overwrite it.

### C. WHT certificate accounting — BLOCKED

Certificate receipt and correction relations are missing. Keep three values separate:
1. Provisional WHT calculated on submitted claims.
2. Actual insurer-advice WHT calculated on approved gross.
3. Certificate-backed WHT actually received.

Only received certificate amounts may reduce Accounts Receivable as WHT credits. They are not cash receipts. The outstanding view must be replaced and verified before reporting certificate-backed balances. Keep capture and correction paths disabled until the full database contract and accounting behavior pass.

### D. Settlement exceptions and individual claim cases — BLOCKED

Their event/history relations and atomic lifecycle RPCs are not deployed. Verify permission keys, facility-scoped RLS, audit immutability, concurrency/locking, idempotency, and invalid-transition behavior before enabling.

### E. Prepared pre-authorization handoff — BLOCKED

The prepared-only target relation and canonical document relation are missing. Production's existing document registry is a distinct contract; do not replace it with the historical nine-argument metadata migration by assumption. Verify the authenticated wrapper, private finalizer, status contract, document registry integration, and ACL boundary. This module creates an officer-reviewed package; it is not an insurer submission channel.

### F. Facility-specific letterhead — BLOCKED

Settings relation/RPCs, logo bucket and scoped Storage policies are not verified in production. Keep facility-specific save and logo upload disabled. Shared `system_settings` is not an acceptable fallback for facility-specific writes.

### G. Main branch protection — UNRESOLVED

The repository's main branch protection/ruleset state could not be confirmed through the connected GitHub integration because the connection lacks repository-administration access. Do not report this as configured. Repository owner must configure and verify required status checks, PR-only changes, and restrictions on direct pushes through GitHub Settings or an authorized administrator connection.

## 4. Ordered engineering sequence

1. **Finish provenance crosswalk:** continue row-by-row evidence mapping across the 74 ledger entries using historical commits, immutable deployment artifacts, backups, and catalog effects. Keep candidate-only and ambiguous states explicitly distinct from confirmed provenance.
2. **Establish migration release inventory:** enumerate every source migration, duplicate version prefix, dependency edge, object replacement, and destructive operation. Do not rename historical files or edit the production ledger to force alignment.
3. **Build forward-only release bundle:** derive it from the actual production catalog, not from a blind replay of the entire repository. Preserve the live pre-authorization registry contract unless a separately reviewed compatibility migration proves otherwise.
4. **Rehearse twice:** run the ordered bundle on disposable PostgreSQL and on a restored production copy. Compare tables, columns, views, functions, function security/search_path/ACLs, policies, grants, Storage, indexes, and data invariants.
5. **Resolve facility ownership:** obtain data-owner mapping and approval; test two-facility isolation before onboarding or backfill.
6. **Release operational dependencies in layers:** facility tenancy and role grants first; claims settlement/remittance and exception lifecycle next; WHT certificate posting and outstanding-view replacement next; prepared handoff and facility letterhead only after their contracts pass.
7. **Enable one capability at a time:** exact feature flag only after production catalog and behavioral checks pass. Run smoke tests and rollback rehearsal after each capability.
8. **Production release authorization:** require a separately approved change window, confirmed project identity, verified restore, reviewed SQL bundle, preflight evidence, and explicit authorization. No production apply is authorized by this report.

## 5. Repository and safety state

- PR #242: merged, migration provenance release-gate report.
- PR #243: merged, preferred-candidate evidence and read-only catalog corroboration.
- PR #128: remains open and untouched; backup feature development is paused.
- No production SQL writes or schema changes were performed during this refresh.
- No migration ledger rows, production data, grants, RLS, Auth, Storage, Edge Functions, deployments, or feature flags were changed.
- No paid Supabase branch was created.

## 6. Evidence limitations

This refresh verifies project health, aggregate counts, exact-name relation presence, and selected current catalog policy effects. It does not constitute a complete schema/RPC/ACL/RLS/Storage acceptance suite, a full 74-row provenance resolution, a restored-production-copy rehearsal, or approval to release. Exact RPC signature probes must not be mistaken for an exhaustive function overload inventory.
