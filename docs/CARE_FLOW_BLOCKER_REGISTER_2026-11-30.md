# CareFlow Hub — production blocker register

**Read-only snapshot:** 2026-11-30  
**Repository:** `kingpumpski/careflow-hub`  
**Inspected Supabase project:** `jajfdgknctzqypdtvmxo` (project identity must still be explicitly confirmed before any production write or deployment)  
**Main baseline:** `6a973ac44e70615260162fc4cbec9aae95023cb5`

This is a release-control register, not a claim that production is ready. Repository migrations, CI success, or a merged pull request do not alter the hosted database. A blocker closes only after the exact production schema, grants, RLS, Storage, behavior and deployment evidence are independently verified.

## Current preflight result

The latest execution of `supabase/diagnostics/production-release-preflight.sql` against the connected project returned:

| Result | Checks |
|---|---:|
| BLOCKED | 48 |
| PASS | 16 |
| REVIEW | 2 |

These are diagnostic checks, not 48 separate root causes. They group into the release blockers below. The preflight is read-only.

## Blocker register

| ID | Area | Status | Latest evidence | Required closure evidence |
|---|---|---|---|---|
| CF-DB-01 | Migration provenance and release sequence | **BLOCKED — export received; exact crosswalk pending** | The supplied production export contains 74 ledger rows, each with exactly one SQL statement; version values and ledger names are unique, and the last version is `20260921160938`. The repository currently contains 150 migration SQL files, including duplicate source timestamp groups `20260907140000`, `20260907144000`, and `20260907145000`. The export confirms naming drift in pre-authorization SQL: historical statements refer to `preauth_submissions` and later `pre_auth_submissions`; `preauthorization_submissions` is absent from the exported ledger SQL. | Run the repository SHA-256 exact-byte statement audit against the received export; disposition every unmatched/ambiguous row using Git history and deployed catalog evidence; resolve duplicate source timestamps without rewriting applied history; rehearse a reviewed forward-only sequence on a restored copy. Do not infer non-application from an exact-byte mismatch. |
| CF-OPS-01 | Backup and restore prerequisite | **BLOCKED — feature development paused** | No verified backup plus separate-project restoration rehearsal has been accepted as release evidence. | Keep backup feature development paused. Before production schema release, obtain a verified encrypted backup and complete a separate-project restore rehearsal. Do not merge or use PR #128 to bypass this gate. |
| CF-SET-01 | Claims settlement periods | **BLOCKED** | Live `claims_settlement_periods` lacks `approved_gross_amount` and `actual_receipt_date`. | Reconcile and release the additive schema safely; verify actual insurer-approved gross, receipt date, rejected amount, variance and same-claims-cycle matching with controlled advice cases. |
| CF-SET-02 | Remittance ledger and receipt-month view | **BLOCKED** | `claims_settlement_remittances` and `claims_settlement_receipt_months` are missing; required receipt-month output columns and record/reversal RPCs are missing. | Release the remittance/reversal contract after migration reconciliation; verify idempotency, reversal exclusion, actual receipt-date grouping, facility/insurer scoping and REST response shape. |
| CF-SET-03 | Settlement exception lifecycle | **BLOCKED** | `settlement_exceptions`, `settlement_exception_audit_events`, `record_settlement_exception` and `transition_settlement_exception_atomic` are missing. | Release the scoped lifecycle schema/RPCs; verify atomic transitions, audit immutability, permission boundaries and retry behavior. |
| CF-SET-04 | Settlement role permissions | **BLOCKED — claims-officer settlement permissions absent** | A fresh read-only role-permission query confirms `accounts_officer` has catalogue entries and effective role grants for `payments.read` and `payments.write` (the `granted` column is NULL, interpreted as enabled by the current schema). Both `claims.settlement.read` and `claims.settlement.write` are absent from the permission catalogue and `claims_officer` role grants. | Confirm the intended claims-officer permission keys against application permission checks, then add the missing catalogue and role mappings through a forward-only source migration. Verify no broad role or cross-facility access is introduced; retain accounts-officer payment grants as-is. |
| CF-WHT-01 | WHT certificate register and RPC | **BLOCKED** | `withholding_tax_receipts` and exact `record_withholding_tax_receipt` RPC are missing. | Release the append-only facility-scoped receipt table/RPC; verify authenticated-only execute, RLS, duplicate protection, immutable receipt records and balanced journal posting. |
| CF-WHT-02 | Facility WHT rate reader | **BLOCKED** | Exact `get_configured_withholding_tax_rate(uuid)` is missing. The global `system_settings.withholding_tax_rate` is 7.5%, but the live `claims_settlement_periods.withholding_tax_rate` and `withholding_tax.tax_rate` column defaults remain 5.00; the settlement-period table currently has zero rows, so no period data is affected by that default yet. | Release and verify facility membership checks, facility-rate preference, global fallback, 0–100 validation, empty search path and authenticated-only execution. Ensure new settlement capture uses the RPC result and fails closed when no approved rate exists; do not silently rely on the legacy 5.00 column default. |
| CF-WHT-03 | Certificate-backed outstanding view | **BLOCKED — live formula misclassifies WHT credits** | Existing `claims_outstanding_periods` subtracts the aggregate `withholding_tax_amount` from outstanding without a certificate-receipt join; its tax CTE includes provisional rows and does not separate provisional from advice-confirmed WHT. It lacks approved-gross, provisional/actual/certified WHT, certificate count and approved-unpaid-balance columns. The existing WHT row is GH¢280 on a GH¢5,600 base at 5.00%, marked `is_actual=false` (provisional); the live global setting is 7.5%. The Reports/Schedule application paths are fail-closed while certificate receipts are disabled, but the raw production view itself remains unsafe for official receivable reporting. | Replace the view only through the reviewed migration release `20261128153000_correct_claims_outstanding_actual_wht.sql` after migration provenance and restore rehearsal. Verify only received certificate amounts reduce Accounts Receivable; provisional and advice-only actual WHT must remain separate and never reduce receivables. Review the historical 5.00% provisional record against its effective period/rate policy; do not silently rewrite it to 7.5%. |
| CF-CORE-RLS-01 | Core operational facility isolation | **BLOCKED — source correction in PR #171; production unreleased** | Read-only production catalog inspection confirms `claims`, `payments`, `withholding_tax`, `insurance_companies`, `client_companies`, `doctors`, `procedures` and `patients` have RLS enabled but no `facility_id` column. Their live policies are permission-only; examples include `claims_select_permission`, `payments_select_permission`, `permission read withholding tax` and `insurance_companies_select`. The source history initially introduced facility columns/policies, but later permission-aware migrations replaced those policies without preserving facility membership checks. | Reconcile the final policy set with facility membership and the intended permission matrix; on a restored copy verify all eight tables, legacy NULL-row handling, cross-facility read/write denial, and no remaining permission-only permissive policies. Do not apply until migration provenance and a data-owner-approved legacy facility assignment plan are complete. |
| CF-LEDGER-01 | Facility-scoped ledger RLS and protected WHT journals | **BLOCKED — source correction merged; production unreleased** | Read-only catalog inspection confirms `ledger_entries` has RLS enabled but no `facility_id` column and still has the four permission-only policies `ledger_read_permission`, `ledger_insert_permission`, `ledger_update_permission`, and `ledger_delete_admin`. The existing audit trigger is present. These policies can coexist permissively with later facility-scoped policies unless explicitly removed. PR #169 adds a forward-only cleanup, facility-scoped insert policy, and exclusion of certificate receipt/provisional-reversal journal types from direct authenticated inserts. | On a restored copy, apply the reviewed migration; verify only the intended facility-scoped policies remain, cross-facility reads/writes/deletes are denied, direct users cannot manufacture protected WHT journal types, and protected journal rows cannot be updated/deleted or promoted from ordinary rows. |
| CF-CASE-01 | Individual claim-case lifecycle | **BLOCKED** | `claim_cases`, `claim_case_events`, `create_individual_claim_case` and `transition_individual_claim_case` are missing. | Release facility-scoped relations/RPCs; verify atomic lifecycle, audit events, permissions and cross-facility isolation. |
| CF-PREAUTH-01 | Prepared-document handoff | **BLOCKED — production relation and security contract unreleased** | Production has `preauth_submissions` (legacy queue); `pre_auth_submissions` and canonical prepared-only `preauthorization_submissions` are absent. The public wrapper remains SECURITY DEFINER in production, while merged source migration `20261126150000_restore_prepared_preauthorization_handoff_contract.sql` changes it to SECURITY INVOKER. The private helper is postgres-owned, SECURITY DEFINER and pins an empty search_path, but `proacl` is NULL (default PUBLIC EXECUTE); anon currently lacks `USAGE` on `security_internal` and cannot reach it through that schema today, while authenticated has schema USAGE and can invoke it directly. The helper still references the absent misspelled relation. | After provenance and restore gates, release the canonical prepared-only relation and corrected wrapper/helper ACLs. Verify wrapper SECURITY INVOKER; helper SECURITY DEFINER with PUBLIC/anon denied and authenticated execute only; empty search paths; prepared-only status constraint; immutable snapshot and idempotency. Run the prepared-handoff release and security-definer diagnostics. This module prepares an officer-reviewed package only; it must not submit to insurers or imply delivery/approval. |
| CF-LETTER-01 | Facility-specific letterhead | **BLOCKED — source available, production unreleased** | Facility get/save RPCs and the `facility-logos` bucket are missing. Live production has zero facility and facility-membership rows, so facility isolation cannot be exercised end-to-end. | Release exact RPC signatures, membership and `settings.manage` checks, scoped Storage policies and bucket constraints; verify one facility cannot read or overwrite another facility's settings/logo. |
| CF-LETTER-02 | Report letterhead | **BLOCKED** | `get_report_letterhead_settings` is missing. | Release and verify allowlisted settings access, correct security mode, permissions and generated report/PDF output. Keep report and facility-specific letterhead as independent capabilities. |
| CF-DIAG-01 | Claim diagnosis draft persistence | **BLOCKED** | `claim_diagnosis_drafts` is missing. | Release facility-scoped persistence with save/reload and cross-facility isolation tests. |
| CF-SEC-01 | Security review | **REVIEW REQUIRED — targeted ACL/body review remains** | Five audited public SECURITY DEFINER functions are postgres-owned, pin an empty search_path and deny anon execution. The private `security_internal.finalize_preauthorization_handoff(...)` helper is postgres-owned, SECURITY DEFINER and pins an empty search_path, but has default PUBLIC EXECUTE (`proacl` NULL). Anon currently lacks schema USAGE on `security_internal`, so the PUBLIC grant is not directly reachable by anon through schema-qualified SQL today; authenticated has schema USAGE and can invoke the helper directly, consistent with the SECURITY INVOKER wrapper contract. The helper references absent `public.pre_auth_submissions`. Other internal PUBLIC-executable functions and four non-empty `search_path=public` functions remain under targeted caller/trigger review. Leaked-password protection remains disabled. | Release the merged helper ACL correction only after migration provenance and restore gates; then rerun role-effective EXECUTE plus schema-USAGE checks. Inspect each remaining function's caller, trigger and RLS-recursion contract individually. Do not blanket-revoke RBAC helpers or change Auth settings without explicit approval and recovery testing. |
| CF-NOTIFY-01 | Notification fan-out | **BLOCKED / verify current catalog** | Earlier production inspection found the legacy notification shape without the new audit-driven fan-out triggers and metadata. | Re-run current notification-specific catalog/behavior checks; verify idempotent fan-out, recipient isolation, event routing and audit redaction before enabling the capability. |

## Source work merged since the prior 2026-11-28 register

The following source improvements are merged but do not clear the corresponding production blockers:

- PR #148: WHT certificate accounting, statement and document workflows.
- PR #149: fail-closed reporting while certificate-backed outstanding balances are unreleased.
- PR #150: production database workflow release preflight and duplicate migration-version guard.
- PR #151: RPC-only writes for lifecycle/audit relations.
- PR #152: exact SQL migration statement provenance audit tooling.
- PR #153–#158: canonical claim-case RPC checks, safe missing-RBAC preflight, settlement/WHT view checks, pre-authorization security preflight, WHT/letterhead capability gates and append-only WHT receipt access.
- PR #159: non-destructive versioned letterhead logo replacement.
- PR #160: complete independent database capability release map.
- PR #161: public prepared-handoff wrapper corrected to SECURITY INVOKER in the pending source migration.
- PR #164: prepared pre-authorization release catalog diagnostic merged.
- PR #166: read-only WHT certificate/facility-letterhead production diagnostic and evidence record merged.
- PR #167: stronger disposable SQL contracts for WHT receipt, certificate-backed outstanding view, facility letterhead and logo Storage security.
- PR #169: forward-only ledger RLS reconciliation and protected WHT journal integrity migration plus regression test.
- PR #170: refreshed the blocker register with latest WHT, letterhead and ledger RLS production evidence.
- PR #171: restores facility-scoped RLS on eight core operational tables after later permission-only migrations had replaced the earlier facility policies.
- PR #172: adds a read-only legacy facility-backfill readiness diagnostic, including candidate and conflicting-parent lineage counts.
- PR #174: adds a read-only audit for SECURITY DEFINER function ownership, effective role execution, PUBLIC/anon ACLs, explicit search_path and prepared-handoff relation dependencies.
- PR #176: enforces the immutable facility-approved WHT rate snapshot and validates actual settlement WHT against approved gross inside PostgreSQL.
- PR #177: corrects the production pre-authorization helper ACL reachability analysis by distinguishing function EXECUTE from schema USAGE.

## Additional read-only production evidence — 2026-11-30

The targeted WHT/facility-letterhead diagnostic in PR #166 executed successfully. It reconfirmed that the following production objects are absent: `withholding_tax_receipts`, its required columns and duplicate-protection indexes, the receipt read policy, `record_withholding_tax_receipt(...)`, `get_configured_withholding_tax_rate(uuid)`, the receipt immutability trigger, both facility letterhead RPCs, the `facility-logos` bucket and all four expected Storage policies. The report letterhead RPC is also absent.

The existing `claims_outstanding_periods` view is SECURITY INVOKER, but its definition does not join `withholding_tax_receipts`; it is not a safe certificate-backed WHT balance source. Keep the view/reporting capability withheld until the corrected view is released and verified.

A separate read-only catalog inspection of `public.ledger_entries` found RLS enabled, no `facility_id` column, four legacy permission-only policies (`ledger_read_permission`, `ledger_insert_permission`, `ledger_update_permission`, `ledger_delete_admin`), and the existing audit trigger. The facility-scoped ledger migration has not been applied to production. PR #169 corrects the source migration chain but does not change the live database.

A broader read-only catalog inspection found that eight core operational tables — `claims`, `payments`, `withholding_tax`, `insurance_companies`, `client_companies`, `doctors`, `procedures` and `patients` — have RLS enabled but no live `facility_id` column. Their live policies rely on permissions alone. Source history shows that `20260908130000_core_facility_rls_hardening.sql` introduced nullable facility columns and membership-scoped policies, but later migrations `20260908190000_finalize_permission_aware_rls.sql`, `20260910230000_harden_rbac_rls.sql` and `20260911135000_align_insurer_read_access.sql` replaced portions of that policy set with permission-only predicates. PR #171 restores facility predicates and adds disposable regression coverage. This source correction does not add live columns or change production policies.

The read-only diagnostic `supabase/diagnostics/core-facility-backfill-readiness.sql` in PR #172 reports facility-column presence, assigned/unassigned row counts, candidate lineage from insurer/pre-authorization/claim parents, conflicting claim parent facilities, and facility/membership counts. Candidate lineage is a review aid only; it is not authorization to backfill. Tables without a verified parent mapping require an explicit data-owner decision.

The new read-only backfill diagnostic was executed against the configured production project. It found zero facilities, zero memberships and zero active memberships. All eight core tables still lack `facility_id`. Current row counts are: `insurance_companies` 14; `claims` 1; `payments` 1; `withholding_tax` 1; `procedures` 1; `client_companies` 0; `doctors` 0; `patients` 0. No safe lineage candidates or conflicting parent assignments were identified because the relevant facility columns are not yet present. These are catalog/row-count findings only; no data was changed. The 14 insurer rows and the other legacy rows cannot be assigned to a facility until the data owner confirms the intended facility ownership and an authorized facility/membership bootstrap is approved.



A targeted read-only recheck of the pre-authorization finalizer confirms that the five audited public SECURITY DEFINER functions are owned by postgres, pin an empty search_path and deny anon execution. The private `security_internal.finalize_preauthorization_handoff(...)` helper is also owned by postgres, SECURITY DEFINER and pins an empty search_path, but its `proacl` is NULL (default PUBLIC EXECUTE). `has_function_privilege` therefore reports EXECUTE for anon and authenticated; however, anon currently lacks `USAGE` on the `security_internal` schema and cannot resolve/invoke the helper through that schema today. Authenticated has schema USAGE and helper EXECUTE, so it can reach the helper directly without going through the public wrapper. This is a latent ACL defect for anon if schema USAGE is ever granted. Authenticated direct execution is consistent with the source contract, which grants authenticated execute so the SECURITY INVOKER wrapper can call the private helper; it should not be described as an independent privilege bypass because the helper itself performs the permission, facility, idempotency and payload checks. The helper body inserts into `public.pre_auth_submissions`, which is absent; `public.preauth_submissions` exists as a different legacy queue relation, and canonical `public.preauthorization_submissions` is also absent, so the helper remains functionally blocked. Source migration `20261126150000_restore_prepared_preauthorization_handoff_contract.sql` (PR #161) revokes PUBLIC/anon execution in the source chain; production has not received that correction. Keep prepared handoff disabled until the exact relation, helper ACL, wrapper security mode and end-to-end prepared-only semantics are verified. An expanded read-only audit of all SECURITY DEFINER functions in `public` and `security_internal` found two additional PUBLIC-executable internal functions: `transition_preauthorization_atomic(...)` and the trigger-only `guard_preauth_lifecycle_mutation()`. Anon lacks schema USAGE on `security_internal`, but authenticated has schema USAGE and effective execution on both; the transition function performs facility and permission checks, while the guard is a trigger function. The same audit flagged four functions with non-empty `search_path=public` for call-context review (`audit_trigger_fn`, `handle_new_user`, `has_role`, `set_preauth_request_number`); no blanket conversion or revocation is justified without inspecting their trigger/caller contracts. PR #174's expanded diagnostic reports schema USAGE alongside ACLs and distinguishes anonymous reachability from a PUBLIC grant. No production ACL or schema changes were made.

A fresh rerun of `supabase/diagnostics/production-release-preflight.sql` returned the same 48 BLOCKED / 16 PASS / 2 REVIEW results (66 checks total). The targeted settlement permission query further isolated CF-SET-04: accounts-officer payment read/write catalogue entries and grants are present, while both claims-officer settlement permission keys are missing from the catalogue and role grants. No permission rows were changed.

Read-only inspection of `claims_outstanding_periods` confirmed that its current `outstanding_amount` expression subtracts `withholding_tax_amount` and that the tax CTE aggregates all `withholding_tax` rows, including provisional (`is_actual=false`) rows. The existing August 2026 WHT row is GH¢5,600 × 5.00% = GH¢280 and is explicitly provisional; the global setting is currently 7.5% (updated 2026-11-27). The `claims_settlement_periods` table has no rows, but its default rate is also 5.00%. The source migration `20261128153000_correct_claims_outstanding_actual_wht.sql` already corrects the outstanding view to subtract certificate-backed credits only and keep provisional/actual WHT separate; production remains unreleased. The existing Reports and Schedule paths are fail-closed while the certificate capability is disabled. No historical rate or tax record was changed.

These checks are additional evidence and do not change the 48 BLOCKED / 16 PASS / 2 REVIEW snapshot.

## Capability state

Keep all production-dependent feature flags disabled until the matching database objects and behavior are released and verified. This includes prepared handoff, claim cases, settlement exceptions, remittances, facility administration, claim-diagnosis drafts, notification events, report letterhead, WHT certificate capture and facility-specific letterhead. The exact flag names and per-capability prerequisites are documented in [PRODUCTION_DATABASE_CAPABILITIES.md](PRODUCTION_DATABASE_CAPABILITIES.md).

The source features are retained for reintegration; they are not deprecated. WHT certificate capture and facility letterhead are important capabilities but cannot safely be activated against missing or semantically incompatible production objects.

## Received production migration-ledger evidence

The read-only `schema_migrations(version, name, statements)` JSON export has been received and structurally inspected:

- 74 rows; every row contains exactly one SQL statement string.
- All 74 version identifiers and all 74 ledger names are unique; the final version is `20260921160938`.
- No empty statement payloads were found.
- The export's SQL does not contain `withholding_tax_receipts`, `claims_settlement_remittances`, `claims_settlement_receipt_months`, `settlement_exceptions`, `claim_cases`, or the `facility-logos` bucket contract.
- Pre-authorization naming drift is evidenced in the exported SQL: `preauth_submissions` and `pre_auth_submissions` occur, while canonical `preauthorization_submissions` does not. Later finalizer SQL also retains legacy `queued` status semantics.

The exact SHA-256 crosswalk has **not** yet been completed; initial exact-byte checks against sampled repository files did not match, consistent with the production export's comment-stripped/compacted SQL representation. Exact-byte mismatch is therefore not a safe provenance conclusion; a reviewed token-level comparison and Git-history crosswalk are still required. Run the repository audit against the received export as documented in [MIGRATION_STATEMENT_PROVENANCE_AUDIT.md](MIGRATION_STATEMENT_PROVENANCE_AUDIT.md). A non-match is unresolved provenance, not proof that SQL was never applied. Do not infer equivalence from filenames or timestamps.

## Safety boundary

- This snapshot used read-only production inspection. No production DDL, migrations, data writes, grants, RLS, Auth settings, Storage objects, Edge Functions or feature flags were changed.
- The configured project ref is `jajfdgknctzqypdtvmxo`; retain the explicit production-write/deployment approval gate and verify the target ref in the protected release workflow immediately before any change.
- Do not run `supabase db push --linked`, edit the production migration ledger, arbitrarily rename duplicate migrations, or seed test facilities/claims.
- Do not create a paid Supabase branch/project.
- Backup feature development remains paused; PR #128 remains open and intentionally untouched.
- Preserve the claims accounting boundary: submitted/provisional WHT, insurer-advice actual WHT and certificate-backed WHT credits are distinct. Only a received certificate may reduce Accounts Receivable as a WHT credit.


## 2026-12-02 targeted internal-function ACL follow-up

A fresh read-only catalog inspection of the connected Supabase project found:

- The security_internal schema denies USAGE to anon and grants it to authenticated.
- The security_internal.transition_preauthorization_atomic(uuid,text,text) function has default PUBLIC execution. The public.transition_preauthorization_atomic(...) wrapper is SECURITY INVOKER, so authenticated execution of the internal helper is required; source hardening must revoke PUBLIC/anon and explicitly retain authenticated execution.
- The security_internal.guard_preauth_lifecycle_mutation() function is a SECURITY DEFINER trigger-only function with default PUBLIC execution. It is attached to public.pre_authorizations; client execution is not required for PostgreSQL to invoke the trigger. Source hardening removes client EXECUTE while retaining the trigger binding.
- The private security_internal.finalize_preauthorization_handoff(...) helper intentionally retains authenticated execution in the current source contract because its public wrapper is SECURITY INVOKER. The live production implementation remains stale: its public wrapper is SECURITY DEFINER and its helper references absent public.pre_auth_submissions; the prepared-only feature must remain disabled until the exact source contract is safely released and verified.
- public.role_permissions remains RLS-enabled with no client policies. This is intentional deny-by-default behavior; permission resolution uses guarded RPCs. Do not add a broad client-read policy to suppress the advisor INFO finding.

PR #230 has now merged the explicit anonymous table-ACL revocation for the 33 relations confirmed by the live ACL inventory. Neither PR #230 nor the targeted internal-function ACL source correction changes production. Production migration release remains blocked by provenance, backup/restore, and coordinated approval gates.


## 2026-12-02 SECURITY DEFINER search_path follow-up

A full read-only catalog review counted 22 SECURITY DEFINER functions across public and security_internal. Three private security_internal functions reported effective anon EXECUTE due to default PUBLIC ACLs; anon currently has no USAGE on that schema, so these are not presently API-reachable. The internal finalizer helper and transition helper have authenticated execution paths required by SECURITY INVOKER wrappers; their permission/facility checks and wrapper modes must be preserved.

The four functions previously flagged for search_path=public were inspected individually:

- public.audit_trigger_fn(): all table references are explicitly public.audit_logs; trigger-only; no anon/authenticated EXECUTE.
- public.handle_new_user(): all table references are explicitly public.profiles and public.user_roles; trigger-only; no anon/authenticated EXECUTE.
- public.has_role(uuid,public.app_role): table reference is explicitly public.user_roles; no anon/authenticated EXECUTE.
- security_internal.set_preauth_request_number(): derives a value from NEW fields and built-in PostgreSQL functions only; trigger-only; no anon/authenticated EXECUTE.

A repository migration and regression test now pin all four functions to an empty search_path without changing their bodies, security mode, grants, or trigger bindings. This is a source-only correction until the normal production release approval gates are satisfied.

PR #231 merged as 79198afad0ee691b2b1d9ca180e3fa85c8c9c09c; its explicit transition-helper and trigger-guard ACL correction remains repository-only.


## 2026-12-02 WHT rate trigger ACL follow-up

The source migration `20261130182000_enforce_settlement_wht_rate.sql` grants authenticated EXECUTE on `security_internal.enforce_claims_settlement_wht_rate()`, although the function is only invoked by the `claims_settlement_wht_rate_guard` trigger and is not a client RPC. A new source-only migration revokes EXECUTE from PUBLIC, anon and authenticated while preserving the trigger binding. The regression contract now asserts that API roles cannot invoke the trigger function directly. Production is unchanged.


## 2026-12-02 settlement remittance append-after-reversal follow-up

Review of the final source migration `20261201170000_accept_insurer_confirmed_actual_wht.sql` found that its replacement `record_claims_settlement_remittance(...)` RPC re-aggregates all remittance rows directly after each insert. Because reversal rows intentionally remain in the append-only ledger with positive source amounts, a later advice entry would count both the original event and its compensating reversal. The reversal RPC itself correctly uses `refresh_claims_settlement_period_totals(uuid)`, which applies signed reversal values and excludes reversed events from active latest-receipt fields. A follow-up source migration now makes the recording RPC delegate to that canonical helper. Disposable behavioral coverage appends a third remittance after reversing the first and verifies period totals and receipt-month reporting include only the two active advice events. Production remains unchanged.



## 2026-12-02 merged settlement and security source follow-ups

The following repository-only changes are now merged to `main` after their required checks passed:

- PR #231 (`79198afad0ee691b2b1d9ca180e3fa85c8c9c09c`): restricts direct client execution of the pre-authorization transition helper and trigger-only lifecycle guard while preserving the authenticated wrapper call path.
- PR #232: pins the audited SECURITY DEFINER trigger/helper functions to an empty `search_path`, preserving their bodies and trigger bindings.
- PR #233 (`ba45c3dc56399eec6579ff4a7a3c71b40132ca71`): removes unnecessary client EXECUTE privileges from the trigger-only WHT-rate enforcement function.
- PR #235 (`62aa0c6bbe302ac78cc35ba8979217b3776025ad`): makes remittance recording delegate to the canonical reversal-aware settlement-total refresh helper. The regression test now covers appending a later advice event after an earlier advice was reversed, including receipt-month reporting.

These merges improve the source migration chain and disposable PostgreSQL contracts. They do **not** clear CF-SET-02, CF-WHT-01, CF-WHT-03, CF-PREAUTH-01 or CF-SEC-01 in production. The connected production database has not received these migrations or ACL changes.

The next release sequence remains gated by CF-DB-01 migration provenance reconciliation, a verified encrypted backup and separate-project restore rehearsal (backup feature development remains paused), a reviewed forward-only migration plan, and explicit production-target/action approval. Keep all affected capability flags disabled until their exact production schema, RPC, grants, RLS and behavior are verified. No production SQL, records, grants, RLS, Auth, Storage, Edge Functions or feature flags were changed by these repository merges.


## 2026-12-02 public-table structural privilege hardening candidate

A read-only production ACL inventory found that the `postgres` and `supabase_admin` default ACLs include broad table privileges for API roles in the `public` schema. In the current production `public` table inventory, authenticated has effective `TRUNCATE`, `TRIGGER`, `REFERENCES`, and PostgreSQL 17 `MAINTAIN` privileges on 34 tables, including claims, payments, ledger, facilities, pre-authorizations, and the prepared-document registry. These privileges are not needed by ordinary application requests; in particular, TRUNCATE is not constrained by row-level security.

A source-only candidate migration `20261202210000_revoke_structural_public_table_acls.sql` now:
- revokes only `TRUNCATE`, `TRIGGER`, `REFERENCES`, and `MAINTAIN` from `anon` and `authenticated` on existing public tables;
- revokes those same privileges from the `postgres` role's future public-table default ACL;
- preserves existing SELECT/INSERT/UPDATE/DELETE grants and all RLS policies.

A SQL contract test verifies the effective structural privilege boundary across public base/partitioned tables and the postgres default ACL. This is a repository proposal only; production grants/default ACLs have not been changed. The `supabase_admin` default ACL remains system-managed and is not modified by this migration. Review the disposable PostgreSQL replay and contract test before merge.


## 2026-12-02 WHT certificate-reference uniqueness correction

A source review found a mismatch between the initial certificate table migration and its existing SQL contract: the initial unique index includes settlement_period_id, but the contract requires a normalized certificate reference to be unique across the entire facility. This could allow the same insurer-issued certificate reference to be recorded against two different monthly periods in one facility.

A forward-only candidate migration, 20261202220000_enforce_facility_wht_certificate_reference_uniqueness.sql, now:
- checks for existing duplicate normalized references per facility and aborts with a reconciliation error rather than changing evidence;
- replaces the period-scoped unique index with a facility-wide unique index on facility_id, lower(btrim(certificate_reference));
- leaves receipt rows, corrections, journals and existing accounting balances untouched.

This is repository-only. Production certificate tables are still absent and no production DDL or data was changed. Keep CF-WHT-01 and CF-WHT-03 blocked until the migration chain is reconciled, replayed and reviewed, and the production target/action gates are explicitly approved. The supabase_admin default ACL remains system-managed and outside the current source migration's scope.
