# CareFlow Hub engineering delivery status — 2026-12-11

## Delivery completed in this tranche

- Merged PR #289, **Harden department permission lifecycle concurrency**, to `main`.
- Merge commit: `c8b827c3f9674ab5b9f8f0869f79cabbbfe1b09b`.
- The change adds a transaction-scoped advisory mutex acquired before department-permission lifecycle row locks, wraps the existing authorization/audit/notification implementations without replacing their validation bodies, and applies the same lock order to facility-member suspension and facility-membership status updates.
- Added SQL security/lock-order contracts and a two-independent-session PostgreSQL serialization test to the disposable database workflow.
- Pre-merge checks on PR head `8ee71503d3f646d5fc786f5c01515b7f1c5f1f08` passed: CI, CareFlow Quality Gate, Dependency Security Audit, and Disposable PostgreSQL Migration Tests. No review threads or submitted reviews were present. GitHub reported the PR mergeable and the merge succeeded.
- Post-merge workflows were started for the merge commit. At the time this report was written, Dependency Security Audit had passed; CI, CareFlow Quality Gate, GitHub Pages deployment and disposable PostgreSQL migration replay were still running. Their completion must be checked before treating the merge commit as fully verified.

## Scope and safety

This is repository/source delivery only. No production SQL, data, migration-ledger rows, grants, RLS, Auth, Storage, secrets, deployment configuration or capability flags were changed by this tranche. Existing facility data was not touched. No paid Supabase branch was created.

Backup remains excluded from this implementation work. PR #128 remains open and untouched.

## Current implementation boundary

Department delegation, audit/notification recipient isolation, context-aware effective-permission resolution, department-scoped claim-case authorization, rollback atomicity tests and lifecycle lock-order hardening now exist in source. Department grants must not be made global. Do not extend department scope to monthly claims, payments, settlement/remittance, WHT, diagnosis, pre-authorization, shared master data or letterhead until each module has an authoritative department-ownership field, explicit request context, matching RLS/RPC consumers and cross-department/cross-facility behavioral tests. Do not infer historical ownership.

## Remaining engineering and release sequence

1. **Close post-merge verification.** Confirm all five merge-commit workflows complete successfully: CI, CareFlow Quality Gate, Dependency Security Audit, Disposable PostgreSQL Migration Tests and GitHub Pages deployment/smoke checks. Fix any regression on a new branch and rerun the full gates.
2. **Refresh migration provenance from authoritative evidence.** Reconcile the exported production ledger (74 rows, latest reported version `20260921160938`) against the current migration source tree and live catalog. Preserve the exact ledger export and SHA-256 evidence. Resolve each source-to-ledger mapping semantically; explicitly classify unmatched and ambiguous entries. Resolve the three duplicate timestamp groups through provenance evidence and a reviewed forward-only plan. Do not rename/edit historical migrations or normalize production ledger rows.
3. **Rehearse on a restored production copy.** A disposable clean replay is necessary but not sufficient. Restore a verified production backup, replay the reviewed migration plan there, and verify schema, data invariants, function definitions, ownership, SECURITY DEFINER/search_path, effective grants, RLS, indexes, Storage policies and representative workflows. The backup feature workstream remains paused; do not bypass the restoration prerequisite.
4. **Refresh read-only production capability inventory.** Verify exact tables, columns, views, RPC signatures/bodies, grants, RLS and Storage state for facility administration, WHT rate/certificates, facility letterhead, notifications, pre-authorization prepared handoff, claim cases, settlement exceptions, remittances/receipt months and diagnosis drafts. Keep each corresponding build-time capability disabled until its entire contract is verified.
5. **Close financial-domain correctness gaps before enabling settlement capabilities.** Preserve insurer-advised approved gross as an independently transcribed value; reconcile submitted, approved, rejected, actual WHT and net cash by originating claims cycle; support multiple receipt/advice events and controlled reversals; keep receipt-month reporting separate from claims-month reporting; verify certificate-backed WHT credits without treating provisional WHT as actual cash or balance.
6. **Complete controlled facility test readiness.** Obtain signed data-owner mapping for legacy records; never infer facility or department ownership from insurer, names, email domains, creator IDs or timestamps. After the approved database release, create the designated test hospital and verify onboarding, membership, departmental delegation, suspension, notifications, audit and facility isolation with test identities.
7. **Approve and execute production release only after gates 2–6.** Confirm the exact project and reviewed migration bundle, obtain explicit owner approval and change window, apply only the approved forward-only migrations, rerun read-only postflight and feature-specific behavior checks, then enable only the matching capability flags. Never use an unreviewed `supabase db push --linked` as a shortcut.

## Open pull requests

- PR #128 — Fix backup Session Pooler URI parsing. Intentionally excluded and left open per the backup hold.
- No other open CareFlow Hub pull requests were found immediately after PR #289 merged.

## Delivery status

The department-permission concurrency tranche is merged. Full application delivery and production release are **not complete**: post-merge workflows are pending, migration provenance is unresolved, restored-backup rehearsal is outstanding, and several production database capabilities remain unverified/absent. A source merge is not production activation.


## Read-only production database refresh — 2026-12-11

The connected project `claims tracker` (`jajfdgknctzqypdtvmxo`) is `ACTIVE_HEALTHY` on PostgreSQL `17.11.0.003`. A fresh read-only inventory confirms exactly **74 migration ledger rows**, latest version `20260921160938`. No production changes were made.

The following required relations are still absent: `preauthorization_submissions`, `claim_cases`, `claim_case_events`, `settlement_exceptions`, `settlement_exception_audit_events`, `claims_settlement_remittances`, `claims_settlement_receipt_months`, `claim_diagnosis_drafts`, `withholding_tax_receipts`, `document_letterhead_profiles`, `departments`, `department_memberships`, `department_permission_grants`, and `department_permission_delegation_authorities`. The existing `facilities` and `facility_memberships` relations are present, but both contain zero rows.

Also absent are `claims_settlement_periods.approved_gross_amount`, `claims_settlement_periods.actual_receipt_date`, `notifications.event_type` and `notifications.read_at`. Existing facilities.settings and facility_memberships.status columns are present. These observations confirm that the recent department permission implementation is source-only and cannot yet be activated in production. Keep the corresponding feature flags disabled.

This inventory was a SELECT-only catalog check; it did not read patient-level records or mutate data. It does not replace the required full semantic migration crosswalk or restored-production-copy rehearsal.

## Post-merge verification and migration evidence refresh — 2026-12-11

The five workflows for main commit `b2817b0ee1ad31fda14b74d0521e95d51cc19c3b` have now all completed successfully:

- CareFlow Quality Gate — passed.
- CI — passed.
- Dependency Security Audit — passed.
- Disposable PostgreSQL Migration Tests — passed.
- GitHub Pages deployment — passed.

The exact production ledger export was recovered from the project Library and independently re-hashed from its original bytes. SHA-256: `00829ad425b2e09de5c8b832c7cb6d18e541b42328da48d813eb0b3bdcc307f5`. It contains 74 rows, first reported version `20260908181416`, latest `20260921160938`, and no duplicate ledger version values.

The current `main` migration tree contains 180 SQL migration files. Three source filename timestamp collisions remain, each with two files:

- `20260907140000`: `preauth_atomic_hardening` and `preauth_versions_workflow_hardening`.
- `20260907144000`: `preauth_document_integrity` and `preauth_document_lifecycle`.
- `20260907145000`: `preauth_audit_events` and `preauth_workflow_transitions`.

The existing candidate-only provenance crosswalk for the exact ledger export reports 0 exact-byte matches, 22 token-equivalent candidate-only rows, 1 ambiguous token candidate, 51 unresolved rows, 56 filename hints and 18 rows without filename hints. There are no source reuse conflicts or tokenization errors in that report. These are navigation/review results only: token equivalence and filename hints are not verified provenance. No candidate is approved for marking applied, replaying, renaming, or repairing the production ledger.

A focused review of the three colliding pre-authorization migration pairs confirms that the files contain distinct operations, not duplicate copies. In particular, the versions/workflow file is represented in the export under ledger version `20260908182040`; that does not establish whether the separate same-timestamp atomic-hardening file was applied. The document-integrity/lifecycle and audit-events/workflow-transition pairs also need deployment-history and live-catalog corroboration. Keep the migration release gate closed until each source file is mapped using authoritative deployment artifacts, Git history and catalog evidence.

No production database, migration ledger, application data, Auth, grants, RLS, Storage, secrets or feature flags were changed during this evidence refresh. Backup remains paused and PR #128 remains untouched.

## Source delivery and live production gate refresh — 2026-12-11 (latest)

The following additional source changes have been merged to main:

- PR #298 — prevent the Outstanding page from displaying zero balances or an empty-state result while the certificate-backed query is still loading. Merge commit: d3e3d50300312878b23b2e9b3a1ab0d851a6ead5.
- PR #299 — reject impossible or malformed payment receipt dates while preserving valid date-only/ISO timestamp values and negative reversal entries. Merge commit: ee3889090700802a4729588e1a3838cc4529e887.
- PR #300 — validate monthly WHT period boundaries, percentage ranges and financial source values; ignore invalid certificate amounts rather than allowing them into certified-credit totals. Merge commit: b761675c19cebae29d8d3df8f570c1f312f53919.
- PR #301 — validate statement date ranges and ledger transaction dates as real calendar dates before producing financial output. Merge commit: dad49d4db8d32e689409995c063620987310fcf7.
- PR #302 — validate the configured facility WHT rate response and suppress the global fallback when the facility-rate RPC fails or returns malformed data. Merge commit: 1492bdcaac828a5668038b81c59bbd05d0575bad.

All workflows on the latest main commit 1492bdcaac828a5668038b81c59bbd05d0575bad completed successfully: CI, CareFlow Quality Gate, Dependency Security Audit, Disposable PostgreSQL Migration Tests and GitHub Pages deployment. The backup PR #128 remains the only open pull request and remains intentionally untouched.

### Fresh read-only live catalog and security findings

A fresh read-only inspection of the active claims tracker project confirms the 74-row migration ledger still ends at 20260921160938. The production database has zero facilities, zero facility memberships, zero settlement periods and zero notification rows. Existing insurance-company and audit-log records were not modified.

The following relations are still absent: preauthorization_submissions, claim_cases, claim_case_events, settlement_exceptions, settlement_exception_audit_events, claims_settlement_remittances, claims_settlement_receipt_months, claim_diagnosis_drafts, withholding_tax_receipts, withholding_tax_receipt_corrections, document_letterhead_profiles, departments, department_memberships, department_permission_grants, and department_permission_delegation_authorities. The legacy preauth_submissions table exists; it is not the same relation as the newer preauthorization_submissions contract.

The live claims_settlement_periods table has facility_id and the earlier settlement fields, but still lacks approved_gross_amount and actual_receipt_date. The live notifications table contains only its legacy fields and lacks event_type and read_at. The live claims_outstanding_periods view still exposes only the legacy period, submitted/rejected/net claims, paid, aggregate WHT and outstanding fields; it has no approved-gross, provisional/actual WHT, certified WHT, certificate count or approved-unpaid-balance contract. It remains unsafe as a certificate-backed receivables source.

The expected WHT rate/receipt/correction RPCs, report and facility letterhead RPCs, facility onboarding/member RPCs and individual claim-case lifecycle RPCs were not found in the live public function catalog. Five SECURITY DEFINER functions are callable by authenticated users and were flagged by the database advisor: current_user_has_any_role, current_user_has_permission, finalize_preauthorization_handoff, get_my_permissions, and user_has_facility_access. They deny anon execution and currently set an empty search_path, but their authorization dependencies and exact call sites must be reviewed individually before any grant change. Do not blanket-revoke these functions. The Auth leaked-password protection advisor warning also remains; enabling it requires an owner-approved Auth configuration change.

This was a catalog, migration-ledger and advisor-only inspection. No production DDL, DML, migration-ledger entries, grants, RLS policies, Auth settings, Storage configuration or feature flags were changed. No patient-level records were queried. The source PRs and successful disposable migration replay do not clear these live production blockers.

### Next controlled sequence

1. Preserve this live catalog snapshot and reconcile every expected object against the full source migration tree and exact production ledger export; do not mark candidate migrations as applied based on filenames or token similarity.
2. Review the five authenticated SECURITY DEFINER functions individually, including source bodies, dependencies, grants, call sites, RLS interactions and safe search_path behavior. Keep the permission helper functions available where required until a tested replacement is approved.
3. Complete a verified production-backup restore rehearsal before any migration release. The backup workstream remains paused; do not bypass the prerequisite or create a paid Supabase branch.
4. Prepare a reviewed, forward-only production migration bundle and run all preflight, postflight, cross-facility, cross-department and financial behavior tests on the restored copy.
5. Keep WHT certificate capture, facility onboarding, department delegation, letterhead persistence, notifications and official outstanding/aging/schedule outputs disabled until their exact live schema, RPC, grants, RLS and behavior contracts pass. Do not activate them from source/CI success alone.
6. Obtain explicit data-owner approval and a production change window before applying any production migration or changing Auth/security configuration.
