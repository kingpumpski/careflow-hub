# CareFlow Hub — production blocker register

**Read-only snapshot:** 2026-11-30  
**Repository:** `kingpumpski/careflow-hub`  
**Inspected Supabase project:** `jajfdgknctzqypdtvmxo` (project identity must still be explicitly confirmed before any production write or deployment)  
**Main baseline:** `78c65c29a7712bfefefe4b540e9381045e42ebfc`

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
| CF-WHT-02 | Facility WHT rate reader | **BLOCKED** | Exact `get_configured_withholding_tax_rate(uuid)` is missing. | Release and verify facility membership checks, facility-rate preference, global fallback, 0–100 validation, empty search path and authenticated-only execution. |
| CF-WHT-03 | Certificate-backed outstanding view | **BLOCKED** | Existing `claims_outstanding_periods` does not join certificate receipts and lacks approved-gross, provisional/actual/certified WHT, certificate count and approved-unpaid-balance columns. | Replace the view only through the reviewed migration release. Verify only received certificate amounts reduce Accounts Receivable; provisional and advice-only actual WHT must not be treated as certificate-backed credits. |
| CF-CORE-RLS-01 | Core operational facility isolation | **BLOCKED — source correction in PR #171; production unreleased** | Read-only production catalog inspection confirms `claims`, `payments`, `withholding_tax`, `insurance_companies`, `client_companies`, `doctors`, `procedures` and `patients` have RLS enabled but no `facility_id` column. Their live policies are permission-only; examples include `claims_select_permission`, `payments_select_permission`, `permission read withholding tax` and `insurance_companies_select`. The source history initially introduced facility columns/policies, but later permission-aware migrations replaced those policies without preserving facility membership checks. | Reconcile the final policy set with facility membership and the intended permission matrix; on a restored copy verify all eight tables, legacy NULL-row handling, cross-facility read/write denial, and no remaining permission-only permissive policies. Do not apply until migration provenance and a data-owner-approved legacy facility assignment plan are complete. |
| CF-LEDGER-01 | Facility-scoped ledger RLS and protected WHT journals | **BLOCKED — source correction merged; production unreleased** | Read-only catalog inspection confirms `ledger_entries` has RLS enabled but no `facility_id` column and still has the four permission-only policies `ledger_read_permission`, `ledger_insert_permission`, `ledger_update_permission`, and `ledger_delete_admin`. The existing audit trigger is present. These policies can coexist permissively with later facility-scoped policies unless explicitly removed. PR #169 adds a forward-only cleanup, facility-scoped insert policy, and exclusion of certificate receipt/provisional-reversal journal types from direct authenticated inserts. | On a restored copy, apply the reviewed migration; verify only the intended facility-scoped policies remain, cross-facility reads/writes/deletes are denied, direct users cannot manufacture protected WHT journal types, and protected journal rows cannot be updated/deleted or promoted from ordinary rows. |
| CF-CASE-01 | Individual claim-case lifecycle | **BLOCKED** | `claim_cases`, `claim_case_events`, `create_individual_claim_case` and `transition_individual_claim_case` are missing. | Release facility-scoped relations/RPCs; verify atomic lifecycle, audit events, permissions and cross-facility isolation. |
| CF-PREAUTH-01 | Prepared-document handoff | **BLOCKED — production helper ACL and relation contract invalid** | Read-only catalog audit confirms `preauth_submissions` exists (legacy queue), while `pre_auth_submissions` and canonical prepared-only `preauthorization_submissions` are absent. The live public wrapper is SECURITY DEFINER with empty search_path; anon execution is denied and authenticated execution is allowed. Its private SECURITY DEFINER helper has an empty search_path but PUBLIC EXECUTE is granted on the helper, so anon, authenticated and service_role have effective function EXECUTE privilege; however, anon currently lacks USAGE on the `security_internal` schema, while authenticated has USAGE. The helper is therefore reachable to authenticated callers, not directly callable by anon through normal schema-qualified SQL. The helper body inserts into the absent misspelled `pre_auth_submissions` relation with legacy `queued` status. PR #161 corrects source ACLs/wrapper only; production remains unchanged. | Reconcile migration provenance and restore rehearsal, then release the canonical prepared-only relation and corrected wrapper/helper ACLs. Verify wrapper SECURITY INVOKER, private helper SECURITY DEFINER with anon/PUBLIC denied, authenticated-only execution, empty search paths, prepared-only status constraint, immutable snapshot and idempotency. Run `supabase/diagnostics/preauthorization-handoff-release-check.sql` and `supabase/diagnostics/preauthorization-security-definer-audit.sql`. The module prepares an officer-reviewed package only; it must not submit to insurers or imply delivery/approval. |
| CF-LETTER-01 | Facility-specific letterhead | **BLOCKED — source available, production unreleased** | Facility get/save RPCs and the `facility-logos` bucket are missing. Live production has zero facility and facility-membership rows, so facility isolation cannot be exercised end-to-end. | Release exact RPC signatures, membership and `settings.manage` checks, scoped Storage policies and bucket constraints; verify one facility cannot read or overwrite another facility's settings/logo. |
| CF-LETTER-02 | Report letterhead | **BLOCKED** | `get_report_letterhead_settings` is missing. | Release and verify allowlisted settings access, correct security mode, permissions and generated report/PDF output. Keep report and facility-specific letterhead as independent capabilities. |
| CF-DIAG-01 | Claim diagnosis draft persistence | **BLOCKED** | `claim_diagnosis_drafts` is missing. | Release facility-scoped persistence with save/reload and cross-facility isolation tests. |
| CF-SEC-01 | Security review | **BLOCKED / REVIEW REQUIRED** | Individual read-only inspection found the five public SECURITY DEFINER functions (four RBAC helpers plus pre-authorization wrapper) owned by postgres, all with explicit empty search_path and no effective anon execution. The private pre-authorization helper is an additional SECURITY DEFINER function with empty search_path but a PUBLIC EXECUTE grant, which gives anon effective execution. The helper also depends on the absent `public.pre_auth_submissions` relation. Leaked-password protection remains disabled. | Review each function body, callers, RLS recursion dependency, search path and grants individually. Revoke unnecessary PUBLIC execution on the private helper and explicitly grant only intended roles through the approved, provenance-reconciled production release. Do not indiscriminately revoke RBAC helpers or change Auth settings without explicit approval and recovery testing. |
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
- PR #174 (open): adds a read-only audit for SECURITY DEFINER function ownership, effective role execution, PUBLIC/anon ACLs, explicit search_path and prepared-handoff relation dependencies.

## Additional read-only production evidence — 2026-11-30

The targeted WHT/facility-letterhead diagnostic in PR #166 executed successfully. It reconfirmed that the following production objects are absent: `withholding_tax_receipts`, its required columns and duplicate-protection indexes, the receipt read policy, `record_withholding_tax_receipt(...)`, `get_configured_withholding_tax_rate(uuid)`, the receipt immutability trigger, both facility letterhead RPCs, the `facility-logos` bucket and all four expected Storage policies. The report letterhead RPC is also absent.

The existing `claims_outstanding_periods` view is SECURITY INVOKER, but its definition does not join `withholding_tax_receipts`; it is not a safe certificate-backed WHT balance source. Keep the view/reporting capability withheld until the corrected view is released and verified.

A separate read-only catalog inspection of `public.ledger_entries` found RLS enabled, no `facility_id` column, four legacy permission-only policies (`ledger_read_permission`, `ledger_insert_permission`, `ledger_update_permission`, `ledger_delete_admin`), and the existing audit trigger. The facility-scoped ledger migration has not been applied to production. PR #169 corrects the source migration chain but does not change the live database.

A broader read-only catalog inspection found that eight core operational tables — `claims`, `payments`, `withholding_tax`, `insurance_companies`, `client_companies`, `doctors`, `procedures` and `patients` — have RLS enabled but no live `facility_id` column. Their live policies rely on permissions alone. Source history shows that `20260908130000_core_facility_rls_hardening.sql` introduced nullable facility columns and membership-scoped policies, but later migrations `20260908190000_finalize_permission_aware_rls.sql`, `20260910230000_harden_rbac_rls.sql` and `20260911135000_align_insurer_read_access.sql` replaced portions of that policy set with permission-only predicates. PR #171 restores facility predicates and adds disposable regression coverage. This source correction does not add live columns or change production policies.

The read-only diagnostic `supabase/diagnostics/core-facility-backfill-readiness.sql` in PR #172 reports facility-column presence, assigned/unassigned row counts, candidate lineage from insurer/pre-authorization/claim parents, conflicting claim parent facilities, and facility/membership counts. Candidate lineage is a review aid only; it is not authorization to backfill. Tables without a verified parent mapping require an explicit data-owner decision.

The new read-only backfill diagnostic was executed against the configured production project. It found zero facilities, zero memberships and zero active memberships. All eight core tables still lack `facility_id`. Current row counts are: `insurance_companies` 14; `claims` 1; `payments` 1; `withholding_tax` 1; `procedures` 1; `client_companies` 0; `doctors` 0; `patients` 0. No safe lineage candidates or conflicting parent assignments were identified because the relevant facility columns are not yet present. These are catalog/row-count findings only; no data was changed. The 14 insurer rows and the other legacy rows cannot be assigned to a facility until the data owner confirms the intended facility ownership and an authorized facility/membership bootstrap is approved.



A separate read-only function audit confirmed the five public SECURITY DEFINER functions are owned by postgres, set an explicit empty search_path and deny anon execution. The private `security_internal.finalize_preauthorization_handoff(...)` helper is also SECURITY DEFINER with an empty search_path, and its effective ACL includes PUBLIC EXECUTE; consequently `has_function_privilege` confirms anon, authenticated and service_role can execute it. Its body inserts into `public.pre_auth_submissions`, which is absent; `public.preauth_submissions` exists as a different legacy queue relation, and canonical `public.preauthorization_submissions` is also absent. The public wrapper's anon denial does not protect the helper from direct invocation. An expanded read-only audit of all SECURITY DEFINER functions in `public` and `security_internal` found two additional PUBLIC-executable internal functions: `transition_preauthorization_atomic(...)` and the trigger-only `guard_preauth_lifecycle_mutation()`. Anon lacks schema USAGE on `security_internal`, but authenticated has schema USAGE and effective execution on both; the transition function performs facility and permission checks, while the guard is a trigger function. The same audit flagged four functions with non-empty `search_path=public` for call-context review (`audit_trigger_fn`, `handle_new_user`, `has_role`, `set_preauth_request_number`); no blanket conversion or revocation is justified without inspecting their trigger/caller contracts. PR #174's expanded diagnostic reports schema USAGE alongside ACLs and distinguishes anonymous reachability from a PUBLIC grant. No production ACL or schema changes were made.

A fresh rerun of `supabase/diagnostics/production-release-preflight.sql` returned the same 48 BLOCKED / 16 PASS / 2 REVIEW results (66 checks total). The targeted settlement permission query further isolated CF-SET-04: accounts-officer payment read/write catalogue entries and grants are present, while both claims-officer settlement permission keys are missing from the catalogue and role grants. No permission rows were changed.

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
