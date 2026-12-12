# Live-ledger and restored-database release evidence — 2026-12-12

## Scope and safety

This report records read-only observations from the owner-confirmed production Supabase project `jajfdgknctzqypdtvmxo` and the current `main` migration directory. No production DDL, DML, grants, RLS policies, Auth settings, Storage objects, Edge Functions, migration-ledger rows, or facility/business records were changed.

Backup development and PR #128 remain on hold. No Supabase branch or paid project was created. The production database remains the source of truth; disposable PostgreSQL replay is not a production backup restore.

## Live migration-ledger export

A read-only export of `supabase_migrations.schema_migrations` included `version`, `name`, `statements`, `created_by`, `idempotency_key`, and `rollback`.

- Ledger rows: **76**.
- Rows with exactly one recorded SQL statement: **76**.
- Total recorded SQL statement characters: **229,966**.
- Serialized `ledger_export` UTF-8 size: **246,828 bytes**.
- SHA-256 of the serialized `ledger_export` value: **c9b5b605ff287ddf9f3eb13ba462d2bf25e09b86a1cec7246328fa00c308c6ad**.

The export fingerprint identifies this complete six-field export. It is not interchangeable with the earlier, separately supplied export fingerprint.

## Exact current-source comparison

The 76 recorded statement payloads were compared byte-for-byte as UTF-8 Git blob contents against all **182** current `supabase/migrations/*.sql` files. Git blob object IDs were recomputed from the exact `blob <byte-length>\0<content>` bytes and compared with the repository's published blob IDs; no SQL normalization or token matching was used.

| Classification | Rows |
|---|---:|
| Exact match to one current source file | 2 |
| Ambiguous exact current-source match | 0 |
| No exact current-source match | 74 |
| Total | 76 |

The two exact matches are:

| Live ledger version | Current source file | SHA-256 of recorded SQL statement |
|---|---|---|
| `20261211145241` | `20261211145241_harden_live_public_anonymous_access.sql` | `2a91047b8910b7f338bd84973ba9b4eb881d3ffa0505ff31717b3cda8f7502d1` |
| `20261211150831` | `20261211150831_restore_system_administrator_and_claims_settlement_permissions.sql` | `2e81be097f0b3afae9e19272d4d978a101a4e6d6f1be937d564a7857e6feff7f` |

The 74 non-matches are **unresolved provenance**, not proof that the migrations were not applied. Of those 74 rows, 24 have one current source file with a matching 14-digit filename timestamp, one has an ambiguous duplicate-timestamp candidate, and 49 have no current source file with that timestamp prefix. Timestamp/name candidates are investigative leads only; none is accepted as provenance.

Three duplicate source timestamp groups remain to be reconciled without editing deployed history:

- `20260907140000`: `preauth_atomic_hardening`, `preauth_versions_workflow_hardening`.
- `20260907144000`: `preauth_document_integrity`, `preauth_document_lifecycle`.
- `20260907145000`: `preauth_audit_events`, `preauth_workflow_transitions`.

The live ledger's applied `version` values also differ from the original timestamp prefixes embedded in many `name` values (for example, applied version `20260908181416` records a name beginning `20260312132256`). This version/name divergence is a migration-history alignment hazard: a local filename must not be assumed applied because its descriptive name resembles a ledger row. Do not run `supabase db push --linked`, manually mark files applied, or replay source files until the exact crosswalk and a reviewed version-alignment plan are complete.\n\nA further exact Git-blob scan covered **30 selected branch tips** spanning migration reconciliation, provenance evidence, settlement/WHT, facility/letterhead, and department implementation branches. It found no additional exact matches beyond the same two statements already found on current `main`. This is a targeted branch-tip scan, not an exhaustive scan of every branch, commit, deleted path, or external archive.\n\nThe complete historical Git-object/commit/archive search is still outstanding. Do not infer that an unmatched current file is pending, and do not infer that a matching filename was applied. No production migration-ledger repair or source-file rewrite is authorized.

## Fresh production release preflight

The current read-only `supabase/diagnostics/production-release-preflight.sql` was executed against production.

| Result | Checks |
|---|---:|
| BLOCKED | 154 |
| REVIEW | 5 |
| PASS | 44 |
| Total | 203 |

The 154 blocked checks include repeated relation, column, function, RPC-security, and policy/ACL contract checks. They are not 154 independent root causes.

The five REVIEW results are not a clean pass and should remain visible in the release decision:
- The public-schema default ACL inventory reports anon/PUBLIC defaults owned by the platform role `supabase_admin`; this is platform-owned metadata and must not be altered as an application migration.
- Exact RLS policy definitions and table owner/RLS/raw ACL inventories require manual least-privilege review.
- The public preauthorization finalizer name exists, but this name-only check does not prove the expected exact signature; the separate finalizer checks expose the wrong relation/status semantics.
- The migration ledger relation exists; this diagnostic does not prove ledger provenance or count its rows.


The focused live snapshot reconfirmed **17 missing relations**:

- Settlement: `settlement_exceptions`, `settlement_exception_audit_events`, `claims_settlement_remittances`, `claims_settlement_receipt_months`.
- Certificate WHT: `withholding_tax_receipts`, `withholding_tax_receipt_corrections`.
- Claim operations: `claim_cases`, `claim_case_events`, `claim_diagnosis_drafts`.
- Prepared preauthorization: `preauthorization_submissions`, `preauth_documents`, `preauthorization_audit_events`.
- Department delegation: `facility_departments`, `department_memberships`, `department_delegable_permissions`, `department_permission_delegation_authorities`, `department_permission_grants`.

The four confirmed missing columns are:

- `claims_settlement_periods.approved_gross_amount`
- `claims_settlement_periods.actual_receipt_date`
- `notifications.event_type`
- `notifications.read_at`

The existing `claims_outstanding_periods` view does not join certificate receipts and does not expose the approved-gross, provisional-WHT, actual-WHT, certified-WHT, approval-variance, and approved-unpaid fields required by the current release contract. It must not be used for official balances or aging.

The live private preauthorization finalizer still references the misspelled `public.pre_auth_submissions` relation and legacy `queued` status. The canonical prepared-only `public.preauthorization_submissions` relation is absent. Keep prepared handoff disabled until the canonical relation, RLS, trigger, private finalizer, public invoker wrapper, exact grants, and idempotency contract are verified together.

Live row counts for `facilities`, `facility_memberships`, and `claims_settlement_periods` were each **zero**. This is not permission to seed production.

## Security review observations

The four Supabase Security Advisor findings for authenticated execution of SECURITY DEFINER functions were re-inspected. Each function has an empty `search_path`, no anon/PUBLIC execute privilege, and resolves the current caller through `auth.uid()`. The permission functions are referenced by RLS and/or application permission resolution. The findings require deliberate exposure review; a blanket revoke from authenticated users could break RLS or permission resolution and is not an approved remediation.

Leaked-password protection remains disabled in Supabase Auth. Enabling it is an owner-approved Auth configuration action and was not performed.

## Candidate implementation dependency areas

These are source-level candidates for a restored-copy rehearsal, not an approved deployment order or a claim that the files are pending. Their exact provenance and dependency graph must be completed first.

1. **Settlement and certificate WHT:** remittance ledger and receipt-month model; reversal and reversal-exclusion behavior; certificate receipt posting; auditable certificate corrections; approved-gross/actual-receipt fields; certificate-backed outstanding view; settlement total refresh and WHT certificate reference constraints.
2. **Claim case foundation:** claim diagnosis draft relation and individual claim-case/event lifecycle before department-scoped claim authorization is enabled.
3. **Department authorization:** department delegation foundation before department-scoped claim-case policies/RPCs, member directory, grant/authority history, notification recipient scoping, context-aware permission resolution, and final lock-order/concurrency hardening.
4. **Prepared preauthorization:** prepared-only handoff contract before wrapper ACL hardening and later document/submission write restrictions. This is an internal document-preparation/email-handoff workflow, not insurer submission or approval.
5. **Facility letterhead:** document-specific profile storage and report letterhead RPC/settings contract, verified independently from the preauthorization handoff.

The source repository contains later department migrations including `20261207144304_departmental_permission_delegation_foundation.sql`, `20261208121735_department_scoped_claim_case_authorization.sql`, `20261208131235_department_scoped_member_directory.sql`, `20261208151129_department_permission_grant_history_details.sql`, `20261209111927_department_permission_delegation_authority_history_details.sql`, `20261209143934_department_notification_recipient_scoping.sql`, `20261210091326_department_context_permission_resolversupabase.sql`, and `20261210103358_department_permission_lock_order_and_concurrency_hardening.sql`. None of these names alone proves deployment. The release preflight's obsolete 13-argument claim-case creation signature was corrected separately in PR #314 to the canonical 14-argument signature.

## Restored-database release gate

The production project is `ACTIVE_HEALTHY`, but the Supabase project has **no development branches**. No owner-approved backup artifact, checksum, restore timestamp, or isolated non-production restore target has been supplied or verified.

A genuine restore rehearsal still requires:

1. Owner-approved backup artifact identity, timestamp, and integrity checksum.
2. An owner-approved isolated non-production restore destination.
3. Restore logs plus database, Auth, and Storage recovery verification.
4. Schema, RLS, ACL, record-count, relationship, and object reconciliation.
5. Financial reconciliation for submitted/approved/rejected claims, cash remittances, provisional/actual/certified WHT, corrections, and outstanding balances.
6. Facility/department positive and negative authorization tests, concurrency tests, and application smoke tests.
7. Full migration-chain replay and postflight contract results on that restored copy.

Do not restore into production. Do not create a paid Supabase branch. Do not treat disposable PostgreSQL replay as a backup restore. PR #128 and backup development remain on hold.

## Next release sequence

1. Finish exact historical source recovery for all 74 unresolved live-ledger rows; preserve the export fingerprint and all original SQL payloads outside the repository.
2. Resolve duplicate source timestamps and produce a checksummed, dependency-ordered, forward-only manifest with prerequisites, expected effects, and postflight assertions.
3. Obtain the approved backup and isolated restore destination; prove restore integrity and reconcile the restored data.
4. Replay the full proposed migration sequence on that restored copy; run RLS/ACL/RPC, financial invariants, facility/department concurrency, and application smoke tests.
5. Re-run the read-only production preflight and Security Advisor review.
6. Obtain explicit owner approval for a coordinated schema/application/Edge Function release. Only then consider production DDL.

Until these gates pass, production remains unchanged and the affected production features remain disabled.
