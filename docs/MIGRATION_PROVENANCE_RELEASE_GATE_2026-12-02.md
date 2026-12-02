# Production migration provenance and release gate — 2026-12-02

**Repository:** `kingpumpski/careflow-hub`  
**Inspected main commit:** `ec9a78839da3e72c674881a16432989425ae4689`  
**Production Supabase project:** `jajfdgknctzqypdtvmxo`  
**Assessment type:** source/evidence documentation only; no production mutation.

## Executive decision

**The production database release remains BLOCKED.** The current 74-row production migration ledger is structurally readable, but its applied SQL cannot be mapped byte-for-byte to the current migration source tree. Token-equivalent candidates are useful for investigation only and do not prove deployment provenance.

Do not repair or rewrite the production migration ledger, replay historical migrations, rename historical migration files to force a match, run `supabase db push --linked`, or enable database-dependent capabilities on the strength of this report.

## Evidence snapshot

The unchanged production ledger export contains 74 rows and is identified by SHA-256:

```text
00829ad425b2e09de5c8b832c7cb6d18e541b42328da48d813eb0b3bdcc307f5
```

The exact-byte statement audit used the exported SQL statement strings without whitespace, comment, or SQL normalization. Its result:

| Measure | Result |
|---|---:|
| Production ledger rows | 74 |
| Current timestamped migration source files | 169 |
| Exact byte-identical ledger/source matches | 0 |
| Ledger rows without exact byte match | 74 |
| Source files without exact byte match | 169 |
| Duplicate production ledger version values | 0 |
| Duplicate source timestamp groups | 3 |

Zero exact matches does **not** mean zero migrations were applied. It means only that no stored statement string is byte-identical to a current source file under the audit's strict comparison method.

The subsequent token-equivalence candidate pass reported:

| Classification | Result |
|---|---:|
| Unique token-equivalent candidate only | 22 |
| Ambiguous token-equivalent candidates | 1 |
| Unresolved after token comparison | 51 |
| Skipped ledger rows | 0 |
| Source tokenization errors | 0 |
| Source reuse conflicts | 0 |
| Filename-only navigation hints | 56 |
| Rows without filename hints | 18 |

The 22 candidates are not verified matches. The one ambiguous ledger row is production version `20260921160938`, name `fix_facility_policy_recursion_runtime`, with two source candidates:

- `20260910113000_system_admin_facility_select.sql`
- `20260921161000_fix_facility_rls_runtime_recursion.sql`

Neither candidate establishes which SQL was deployed. The 51 unresolved rows require historical source/deployment evidence or an explicitly documented forward-only compatibility plan.

## Duplicate source timestamp groups

The current source tree still contains three duplicate 14-digit filename prefixes:

| Prefix | Files |
|---|---|
| `20260907140000` | `preauth_atomic_hardening`; `preauth_versions_workflow_hardening` |
| `20260907144000` | `preauth_document_integrity`; `preauth_document_lifecycle` |
| `20260907145000` | `preauth_audit_events`; `preauth_workflow_transitions` |

The production ledger has no duplicate version values. Source-prefix collisions are a separate source-history and replay-order concern. Preserve the historical files; do not rename them or change the ledger to manufacture a reconciliation.

The `20260907144000` pair both define `public.preauth_documents` and the same nine-argument `register_preauth_document` signature, while the lifecycle variant changes the table/function contract. A clean disposable replay requires integrity first, lifecycle second. That replay accommodation does not establish production history.

## Production contract blockers

The latest read-only production preflight and catalog observations continue to show missing relations/RPCs for:

- WHT certificate receipts and corrections;
- claims settlement remittances and receipt-month reporting;
- settlement exceptions and their audit events;
- individual claim cases and their events;
- prepared pre-authorization submissions;
- facility-specific letterhead settings.

The live `claims_settlement_periods` relation lacks `approved_gross_amount` and `actual_receipt_date`. The current `claims_outstanding_periods` view does not join certificate receipts and must not be treated as a certificate-backed receivable balance.

Production has zero facilities and zero facility memberships in the recorded read-only snapshot. Facility-scoped workflows cannot be end-to-end certified until the ownership mapping and a controlled onboarding test are available.

Keep WHT certificate capture, facility-specific letterhead, prepared handoff, settlement remittance, settlement exception and individual claim-case capabilities disabled until their exact live schema, RPC, grant, RLS, storage (where applicable), and behavior contracts are independently verified.

For WHT accounting, retain the three distinct values:
1. provisional WHT estimated from submitted gross;
2. actual WHT based on insurer-approved gross/advice;
3. certificate-backed WHT actually received, which alone may reduce Accounts Receivable.

## Additional repository control finding

The GitHub branch endpoint currently reports `main` as unprotected (`protected: false`, protection disabled). This is not a database finding, but it is a release-control weakness. Configure repository rules/branch protection so production merges require the intended CI, quality, dependency-security and disposable PostgreSQL checks, and prevent direct pushes where supported. This repository setting is not changed by this documentation PR.

## Required next sequence

1. Preserve the original ledger export and its SHA-256; do not modify the export used by the audits.
2. Build a 74-row evidence crosswalk that links each ledger row to candidate source, historical Git commit/blob, deployment artifact and relevant current catalog effects. Keep candidate, confirmed and unresolved evidence classes separate.
3. Resolve the single ambiguous row and investigate the 51 unresolved rows. Recover original deployed SQL where possible; catalog presence alone does not prove which migration created an object.
4. Compare the three duplicate-prefix groups with the actual production catalog and historical deployment artifacts. Do not infer order from filenames.
5. Prepare a reviewed, forward-only migration sequence from the **observed live schema**, not from an assumed clean replay.
6. Rehearse the complete sequence on a restored production copy, including RLS, grants, RPC security/search_path, facility isolation, accounting invariants, and application smoke tests.
7. Obtain explicit release approval before any production DDL, DML, grants, RLS, Auth, Storage, Edge Function, deployment, or feature-flag change.

## Change boundary

This report records repository and read-only evidence only. It does not apply migrations, alter production data or permissions, edit the migration ledger, deploy Edge Functions, change Storage, activate feature flags, or resume backup development.
