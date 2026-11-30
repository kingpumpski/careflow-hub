# CareFlow Hub — production database release gate

**Evidence snapshot:** 2026-11-30 10:15 UTC  
**Repository:** `kingpumpski/careflow-hub`  
**Production Supabase project:** `jajfdgknctzqypdtvmxo`  
**Repository main after the application safety-gate merge:** `4ae066418c98aa514079d8328a0c72f44f16480f`

This is a read-only release assessment. It does not authorize or perform production DDL, migration repair, data writes, grants, Auth changes, Edge Function deployment, or feature-flag enablement.

## Release decision

**Production schema release remains blocked.** The WHT certificate and facility-specific letterhead features must remain disabled. The current production outstanding view must not be used as a certificate-backed receivable balance.

## Production evidence

### Migration provenance

- Supabase migration API returned **74 applied migration records**; latest recorded version is `20260921160938`.
- The current repository contains **150 SQL migration files**.
- Only **46** production ledger `name` values match repository migration filenames exactly.
- **28** applied ledger names have no exact filename match in the current repository.
- **104** repository migration filenames have no exact name match in the production ledger. This does not prove they are unapplied: some production names are aliases/renamed historical migrations and the ledger version IDs do not match repository filename timestamps.
- Three source timestamp collisions remain:
  - `20260907140000`: `preauth_atomic_hardening`, `preauth_versions_workflow_hardening`
  - `20260907144000`: `preauth_document_integrity`, `preauth_document_lifecycle`
  - `20260907145000`: `preauth_audit_events`, `preauth_workflow_transitions`

The 28 unmatched production ledger names include ten early UUID-named migrations whose ledger naming uses underscore-separated UUIDs while the current repository filenames use hyphens, plus historical rename/alias candidates such as `20260908182009_preauth_complete_fingerprint_name_compat`, `20260908183358_restore_preauth_rpc_execute_grants`, `20260908194924_fix_preauth_document_hash_schema`, `20260908195225_harden_preauth_document_handoff_idempotency`, `20260908220926_add_missing_preauth_foreign_key_indexes`, `20260909075750_harden_masterdata_rls_permissions_v2`, `20260909160047_restore_preauth_rls_helper_execution`, `20260909200454_expose_preauth_transition_rpc_safely`, `20260911134711_relax_insurer_read_policy_for_operational_readers`, `20260911134721_remove_redundant_insurer_select_policy`, and `20260921160938_fix_facility_policy_recursion_runtime`.

**Required to clear:** recover the authoritative deployed migration bundle or equivalent source provenance; map each production ledger row to exact SQL content and checksum; resolve aliases and duplicate source timestamps; build a single ordered forward-only release plan; replay it against a restored production copy and verify schema, policies, grants, and data invariants. Filename similarity alone is not sufficient evidence to repair migration history.

### Live outstanding view — confirmed unsafe for certificate-backed balances

A read-only `pg_get_viewdef('public.claims_outstanding_periods')` inspection shows the production view still calculates outstanding by subtracting `withholding_tax_amount` from net claims. Its tax CTE aggregates all rows in `withholding_tax` without separating provisional estimates from advice-confirmed WHT, and it has no join to a certificate-receipt register.

The live view exposes only the older columns:
`insurance_company_id`, `period_year`, `period_month`, `submitted_amount`, `rejected_amount`, `net_claim_amount`, `paid_amount`, `withholding_tax_amount`, `outstanding_amount`, `outstanding_status`, `payment_entry_count`, and `withholding_tax_entry_count`.

It does **not** expose `certified_withholding_tax_amount`, `provisional_withholding_tax_amount`, or `actual_withholding_tax_amount`. It therefore cannot safely support the rule that only WHT certificates actually received reduce Accounts Receivable.

### Missing production schema

The current read-only catalog inspection reconfirmed the absence of:
- `withholding_tax_receipts` and `record_withholding_tax_receipt(...)`
- `get_facility_letterhead_settings(uuid)` and `save_facility_letterhead_settings(uuid,jsonb)`
- the `facility-logos` Storage bucket
- `claims_settlement_remittances` and `claims_settlement_receipt_months`
- `settlement_exceptions` and `settlement_exception_audit_events`
- `claim_cases` and `claim_case_events`
- `claim_diagnosis_drafts`

The live `claims_settlement_periods` table still lacks `approved_gross_amount` and `actual_receipt_date`.

## Application release gates tightened in PR #149 (merged)

PR #149 was merged after CI, CareFlow Quality Gate, Dependency Security Audit, and Disposable PostgreSQL Migration Tests all passed. Merge commit: `4ae066418c98aa514079d8328a0c72f44f16480f`.

## Application release gates tightened in this tranche

- `VITE_CAREFLOW_WHT_CERTIFICATE_RECEIPTS_ENABLED` is explicitly pinned to `false` in the GitHub Pages build workflow.
- `VITE_CAREFLOW_FACILITY_LETTERHEAD_ENABLED` is explicitly pinned to `false` in the GitHub Pages build workflow.
- Reports and Schedule Generator do not query the legacy outstanding view when the WHT certificate capability is off.
- Account Balance, Outstanding Receivables, Claim Aging, their print/PDF/Excel outputs, and Claims Schedule generation are withheld until the certificate-backed view capability is released.
- Operational Performance can still show non-receivable operational sections; its outstanding-follow-up section and exports report the source as unavailable until release.
- The Letterhead Designer save path already fails closed while the facility-specific flag is off; it does not fall back to writing shared `system_settings`. Company-specific logo upload is also blocked.
- Existing Outstanding and Advanced Analytics pages already withhold financial figures when the capability is off.

These flags must only be changed after the exact migrations are deployed and independently verified against the production catalog and behavior. The flag is a client-side release switch, not a substitute for database permissions or RLS.

## Exact database release prerequisites

Before enabling WHT certificate capture:
1. Reconcile migration provenance and rehearse the entire release on a restored production copy.
2. Deploy and verify the settlement approved-gross/receipt-date dependencies and WHT certificate table/RPC.
3. Verify facility scope, RLS, append-only constraints, duplicate receipt protection, and journal balancing.
4. Verify the first certificate reverses provisional WHT expense/payable exactly once.
5. Verify each received certificate posts Dr Withholding Tax Receivable / Cr Accounts Receivable; no cash/bank posting is created for insurer-paid WHT.
6. Verify partial certificate receipts reduce AR only by the amount received.
7. Replace `claims_outstanding_periods` and assert provisional/advice-only WHT never reduces outstanding.
8. Verify the REST view shape, all relevant reports, statements, and schedules against controlled test cases.

Before enabling facility-specific letterhead saving:
1. Reconcile and release the facility-scoped settings migration.
2. Verify the settings RPCs, membership checks, `settings.manage` authorization, and Storage bucket policies.
3. Verify an authorized facility admin can save/read its own letterhead and cannot read or overwrite another facility's settings.
4. Verify document generation reads the active facility's branding and that logo upload is isolated to that facility.
5. Only then enable `VITE_CAREFLOW_FACILITY_LETTERHEAD_ENABLED`.

## Deployment safety

The production Supabase workflow is manual and requires explicit migration-ledger, restore-test, and production-deploy inputs plus the protected production database environment. The follow-up workflow hardening in PR #150 adds a preflight that validates all approvals, restricts dispatch to `main`, and checks the configured project reference before starting the backup job. Do not dispatch it while the evidence above is unresolved. The preflight also rejects any duplicate 14-digit migration version prefixes. The repository currently has three documented legacy collisions (`20260907140000`, `20260907144000`, and `20260907145000`), so this gate will deliberately stop a production release until those filenames and their deployed provenance are reconciled. Disposable migration replay currently normalizes those collisions for testing; that test accommodation is not evidence that production `supabase db push` can safely apply them. The workflow's backup/restore job is a release prerequisite; it is not permission to resume backup feature development.

- No production migrations, DDL, migration repair, data writes, grants, Auth settings, or Edge Function deployments were performed during this assessment.
- No production records were created or changed.
- No feature flags were enabled.
- Backup feature development remains on hold.
- PR #128, `Fix backup Session Pooler URI parsing`, remains open and unmerged.


### Additional migration statement evidence — read-only

The production `supabase_migrations.schema_migrations` table also stores a `statements` array. The read-only catalog/query check found one recorded SQL statement per each of the 74 ledger rows, together with the stored `version` and `name`. This is a stronger provenance source than the migration API's name-only summary.

A targeted exact-text comparison between recorded statements and current repository SQL files identified these source-to-ledger matches:

| Repository migration file | Production ledger version | Production ledger name |
|---|---:|---|
| `20260909081000_remove_duplicate_insurance_select_policy.sql` | `20260909075805` | `remove_duplicate_insurance_select_policy` |
| `20260909104500_optimize_preauthorization_rls_auth_initplans.sql` | `20260909141006` | `optimize_preauthorization_rls_auth_initplans` |
| `20260910242000_harden_remaining_sensitive_rls.sql` | `20260911002855` | `harden_remaining_sensitive_rls` |
| `20260911135000_align_insurer_read_access.sql` | `20260911134735` | `align_insurer_read_access` |

The first is also an exact name match; the other three are confirmed SQL-content matches despite different migration timestamps/names. In a separate exact-text check, the first eight UUID-named historical source files did **not** match their corresponding recorded production SQL statements. Therefore, the UUID separator difference is not sufficient to declare those migrations reconciled.

This is a partial crosswalk, not a completed reconciliation. The remaining unmatched statements still require content-level matching or authoritative provenance, including cases where the deployed SQL may have come from an earlier branch or a migration file that no longer exists on `main`. Do not repair migration history or deploy forward migrations on the basis of this partial crosswalk.

### Duplicate source-version collision evidence

A focused read-only lookup of the production ledger for the six source files involved in the three duplicate-prefix groups found only one row whose `name` exactly matches a collision filename: production version `20260908182040`, name `20260907140000_preauth_versions_workflow_hardening`. No exact production ledger name was found for the other five collision filenames. Comparing the full source-file text against the stored production `statements[1]` values did not produce exact-text matches for any of the six files. The applied row's SQL preview is structurally similar to the version-workflow source, but not byte-for-byte identical.

This does **not** prove the other five files were never deployed: their SQL may have been included in differently named historical migrations or modified before deployment. The three collision groups therefore remain unresolved. The production preflight introduced in PR #150 now rejects duplicate 14-digit version prefixes before the backup job can run, so this unresolved state cannot accidentally progress to production migration deployment.

