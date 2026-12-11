# Current authoritative production release state — 2026-12-11

> This section supersedes older dated snapshots further down this file. For the detailed latest evidence, see `docs/ENGINEERING_DELIVERY_STATUS_2026-12-11.md`. Do not use historical 74-row/permissions-missing statements below as current facts.

## Production project and verified releases

- Target: `claims tracker`, Supabase ref `jajfdgknctzqypdtvmxo`.
- Live migration ledger: **76 rows**, latest applied version `20261211150831`.
- ACL release `20261211145241_harden_live_public_anonymous_access`: 0 of 36 public relations retain anonymous table privileges; authenticated SELECT remains available on all 36; postgres-owned public default ACLs have no PUBLIC/anon entries; no anon-executable functions remain in `public` or `security_internal`.
- Permission release `20261211150831_restore_system_administrator_and_claims_settlement_permissions`: administrator permission resolver consistency restored; `claims.settlement.read/write` exist in the catalogue and are granted to `superuser`, `admin`, and `claims_officer`; claims officers were not granted `payments.write` or `ledger.write`; existing accounts-officer payment permissions remain.
- Settlement-period SELECT/INSERT/UPDATE policies now enforce facility access and either dedicated settlement permissions or existing accounts payment permissions. DELETE remains administrator-only.
- PRs #304, #306, #305, #307 and #309 are merged after their required repository checks. The exact migration filenames now match the two newly recorded production ledger versions.

## Remaining production blockers — do not enable

The latest live preflight still reports **17 required relations absent**:

- Settlement exceptions and audit events.
- Remittance ledger and receipt-month view.
- WHT certificate receipts and correction ledger.
- Individual claim cases, claim events and diagnosis drafts.
- Canonical prepared-preauthorization submissions, documents and audit events.
- Facility departments, department memberships, delegable permissions, delegation authorities and grants.

Additional missing contracts:
- `claims_settlement_periods.approved_gross_amount` and `actual_receipt_date`.
- Certificate-backed outstanding-view columns and receipt join; the current legacy view is not safe for official receivables, aging or schedule generation.
- `notifications.event_type` and `read_at`, plus audit-driven notification routing.
- Required settlement, WHT, facility administration, letterhead, claim-case, settlement-exception and department RPCs.
- The private prepared-preauthorization finalizer still references the misspelled `public.pre_auth_submissions` and legacy `queued` status; the canonical prepared-only relation is absent.
- Department lifecycle mutex and RPC contracts are absent.

Current live row counts remain zero for facilities, facility memberships, claims settlement periods and notifications. No facility, officer membership, claim, settlement or patient records were created or modified.

## Release gate

**Do not apply the remaining schema chain to production yet.** The repository and production migration history still need a complete semantic crosswalk; three historical duplicate source-version groups remain unresolved. A clean disposable PostgreSQL replay is necessary but does not replace a verified production backup and successful restored-copy rehearsal. Backup feature development remains on hold and PR #128 remains untouched; do not create a paid Supabase branch.

Before the next production DDL release:
1. Obtain and verify an owner-approved backup of the current production database and required Auth/Storage configuration.
2. Restore it to an approved non-production target without creating a paid Supabase branch.
3. Reconcile the complete 76-row live ledger—including recorded SQL statements—against source migrations; do not infer equivalence from filenames.
4. Build and rehearse a forward-only schema release for remittances/reversals, receipt-month reporting, WHT certificates/corrections and certificate-backed receivables, settlement exceptions, claim cases, prepared handoff, department delegation, facility settings/letterheads and notifications.
5. Verify every function signature/body, SECURITY DEFINER/search_path, effective grants, RLS predicate, indexes, Storage policy and cross-facility/cross-department behavior on the restored copy.
6. Obtain explicit production-owner approval and a change window. Keep all affected feature flags disabled until the live postflight and controlled behavior tests pass.

No `supabase db push --linked`, migration-ledger repair, bulk migration replay, broad permission grant, Auth setting change or feature-flag activation is authorized by this document.

---

# CareFlow Hub — Release Readiness

## Release policy

`development` is the integration branch. `main` is the production branch. Production changes must pass the automated quality and security gates before merge.

## Application gates

- [x] TypeScript check passes.
- [x] ESLint regression gate passes; the baseline now records 729 existing warnings (0 errors) across the current main code inventory, with no new warning signatures. The remaining warnings are tracked for incremental cleanup.
- [x] Unit/regression tests pass.
- [x] Production build completes successfully.
- [x] Claims financial UI reads the authoritative `claims_outstanding_periods` view.
- [x] Outstanding balances use the canonical formula: `max(0, submitted - rejected - payments - withholding_tax)`.
- [x] Financial analytics use authoritative period data and distinguish actual vs provisional settlement.
- [x] Provisional WHT estimates do not count as proof of actual WHT settlement.
- [x] No client-side service-role or privileged Supabase credentials exist.
- [x] Document intake requires human review before database commit.
- [x] Offline operations remain available where supported and synchronize through the durable queue when connectivity returns.

## Database gates

- [x] PR #84: branded financial report print output, per-insurer report selection, and print-only removal of interactive sort controls are merged and validated.
- [x] PR #84: Facilities & Access is restricted to superusers in navigation, direct routes, RPCs, and database policies; the migration and authorization tests pass on disposable PostgreSQL.
- [x] PR #84: least-privilege report-letterhead RPC and facility administration security tests pass on a disposable database.
- [x] PR #84 merge commit `19474435e286c5a1f1fbb5703c8f29e7dfb0dfad` passes the main CI, quality, dependency audit and disposable migration-replay workflows.
- [x] GitHub Pages deployment and post-deploy smoke test succeed for the PR #84 merge commit; the published site is `https://kingpumpski.github.io/careflow-hub/`.
- [ ] Apply the PR #84 Supabase migrations to production only after the required encrypted backup/restore evidence, production migration-ledger reconciliation and protected `production-database` approval are complete. The current production project ledger has 74 entries and its latest applied migration is `20260921160938`; the new report-letterhead and superuser-facility RPCs are not yet present in production.

### Read-only production verification after PR #84 (2026-11-25)

The connected Supabase project `jajfdgknctzqypdtvmxo` is `ACTIVE_HEALTHY`, but the production schema has not received the PR #84 migrations:

- The production migration ledger still contains 74 entries; latest applied version: `20260921160938`.
- `public.get_report_letterhead_settings()`, `public.create_facility_with_owner(...)` and `public.add_facility_member_by_email(...)` are absent.
- `public.facilities` and `public.facility_memberships` currently contain zero rows.
- The existing letterhead settings contain an accent colour and style, but no provider/company name, address, phone, email or logo URL. After the RPC migration is applied, those identity fields must still be configured in Settings before the printout can display complete company details.

These are read-only observations. No production schema, migration ledger, settings, facility or membership data was changed.
- [x] Schema changes are represented by versioned files under `supabase/migrations/`.
- [x] RLS policies are enabled for application tables and reviewed for the affected role boundary.
- [x] New privileged operations are protected by authenticated Edge Functions and explicit role checks.
- [x] Calculated financial views remain `security_invoker` where appropriate.
- [x] WHT rows distinguish calculated/provisional amounts from confirmed actual settlement (`is_actual`).
- [x] WHT updates use the existing `payments.write` permission boundary.
- [x] Production data changes are performed through application workflows or controlled SQL/migration procedures.
- [ ] A rollback/recovery approach is documented for destructive schema changes.
- [ ] Duplicate migration version prefixes are reconciled against the production migration ledger; see [Migration version reconciliation](MIGRATION_RECONCILIATION.md).
- [ ] Organization-level tenant schema, active-organization context and cross-tenant RLS tests are implemented (facility scoping alone is not organization tenancy).
- [x] Individual claim-case lifecycle implementation is merged in PR #72: facility-scoped cases, transactional create/transition RPCs, immutable events and Claims UI are in `main`; production deployment remains blocked because `claim_cases` and `claim_case_events` are absent from the live schema.
- [x] Settlement exception register and atomic online/offline lifecycle implementation are merged in `main`, integrated into Claims Settlement, and covered by SQL contract tests. Production deployment remains blocked because `settlement_exceptions`, `settlement_exception_audit_events` and their RPCs are absent from the live schema.

These checkboxes confirm repository implementation only; they do not mark the production database as migrated or operational.

## Security gates

- [x] Dependency audit passes (main run 44720017229 on 2026-11-20: 0 production and 0 full-tree vulnerabilities; audit gates now block pull requests).
- [x] Edge Function authentication and origin controls pass.
- [x] Sensitive secrets exist only in server-side configuration.
- [x] Admin/self-role escalation protections are verified.
- [x] Audit logging exists for privileged or financially material actions.
- [x] Import/transcription inputs enforce size and type boundaries.

## Latest connected-project advisor snapshot (2026-11-21 15:05 UTC)

The live Supabase security advisor reported the following findings for project `jajfdgknctzqypdtvmxo`:

- **One RLS configuration finding (INFO):** `public.role_permissions` has RLS enabled but no policies. This table must be reviewed against the intended permission lookup model before adding a policy; do not grant broad client reads as a shortcut.
- **Five SECURITY DEFINER RPCs (WARN):** authenticated users can execute `public.current_user_has_any_role(public.app_role[])`, `public.current_user_has_permission(text)`, `public.finalize_preauthorization_handoff(...)`, `public.get_my_permissions()`, and `public.user_has_facility_access(uuid)`. Each function's caller contract, internal authorization checks, search path, and required execute grants must be reviewed individually. Some authenticated RPCs may be intentional; the advisor finding alone does not prove exploitability. Preserve required application workflows while removing unintended exposure.
- **Leaked-password protection (WARN):** Supabase Auth's compromised-password protection is disabled. Enable it through the Auth configuration after confirming the intended user-facing policy and communicating any sign-in/password-change impact.

The performance advisor also reported **76 unused-index INFO findings** at the same observation time. Treat these as workload-dependent review candidates only: low traffic, newly added indexes, and infrequently used operational paths can all appear unused. Do not drop indexes solely from this snapshot; validate query plans and representative workload first.

These are live-project observations, not code-level fixes. No database permissions, policies, Auth settings, indexes, or migrations were changed by this audit. Re-run advisors after remediation and record the resulting clean or explicitly accepted findings.

## Backup and recovery gates

- [x] Full-system Backup Center, scheduled/on-demand worker, encrypted off-site archive flow, manifest and checksum verification, and Storage restore tooling are implemented in source (PR #42).
- [x] Full custom-format PostgreSQL dump includes and validates Auth users/identities, Storage metadata and migration history; database and Storage restore scripts are guarded by target confirmation (PR #45).
- [x] Backup integrity tests, Node/Bash syntax checks and Deno Edge Function typecheck pass (PR #45 checks 44729717302 and 44729717264).
- [x] Production database deployment workflow now requires a fresh successful encrypted backup before migrations can run.
- [x] Supabase project `jajfdgknctzqypdtvmxo` is accessible and `ACTIVE_HEALTHY` (PostgreSQL 17, `eu-west-1`).
- [x] Private Cloudflare R2 bucket `careflow-system-backups` exists and the authenticated `backup-control` Edge Function is deployed and ACTIVE.
- [ ] Bucket-scoped worker/portal credentials, age encryption key, GitHub `production-backup` secrets and Supabase function secrets are configured. Do not place secret values in chat.
- [ ] First encrypted full-system backup completes and its manifest verifies.
- [ ] Restore rehearsal succeeds against a disposable replacement Supabase project, including database, Auth, Storage objects, Edge Functions and login/RLS smoke tests.

## Deployment gates

- [x] GitHub Actions CI passes on `development`.
- [x] Pull request to `main` passes the current full quality/security checks.
- [x] GitHub Pages build includes the SPA `404.html` fallback.
- [x] Pages deployment workflow is configured with the required Pages permissions and artifact/deploy actions.
- [x] HTTPS live smoke test passes after deployment; root, same-origin JS/CSS assets and SPA deep-link fallback are verified (main run 44727328070).
- [x] HTTP redirects to HTTPS; verified by main Pages run 44727328070 on 2026-11-20.
- [x] Supabase production project is accessible and healthy; confirmed project ref is `jajfdgknctzqypdtvmxo` (PostgreSQL 17, `eu-west-1`). No production migrations are authorized or applied by this verification.
- [ ] The production migration ledger is reconciled with the repository migration files and a restored backup passes a migration replay test.
- [ ] The `production-database` GitHub Environment has required reviewers and environment-scoped Supabase secrets configured.

> **Deployment boundary:** repository implementation and CI validation continue while production Supabase deployment is intentionally deferred. The application must not claim that pending migrations or Edge Functions are live until the controlled deployment workflow succeeds.

## Operational smoke test

After every production release:

1. Open the production application.
2. Sign in with a legitimate authorized account.
3. Confirm dashboard KPIs render.
4. Confirm online/offline status indicator behaves correctly.
5. Open Claims and verify claim/payment/WHT data.
6. Open Outstanding and confirm period status and calculated balances.
7. Open Advanced Analytics and verify filters update the visualizations.
8. Open Document Intake and verify review-before-commit behavior.
9. Verify an authorized admin can access user management.
10. Verify an unauthorized role cannot access privileged administration.

## Database update procedure

For schema changes, create a new timestamped migration in `supabase/migrations/`, test it against the intended Supabase environment, review RLS/index/function impact, then apply it through the controlled deployment process.

For normal records, use CareFlow's application workflows. Direct Table Editor changes should be limited to controlled administrative corrections and must preserve the same business rules used by the application.

## Current release gate

The repository is not production-certified. Main-branch CI, the quality gate and dependency security audit passed on 2026-11-20; the latest dependency audit reports zero vulnerabilities. PR #49 merged a per-file/rule/message ESLint regression gate, and PR #50 removed one warning; the current observed count is 719 warnings against a 720-warning baseline. The last verified GitHub Pages HTTPS smoke test and HTTP-to-HTTPS redirect were recorded in run 44727328070; the newest merged commit still needs a fresh live smoke test. Supabase project `jajfdgknctzqypdtvmxo` is accessible and ACTIVE_HEALTHY, Cloudflare R2 is enabled with private bucket `careflow-system-backups`, and `backup-control` is deployed. However, no worker/portal credentials or encryption key have been configured, no encrypted backup has completed, and no restore rehearsal has passed. The live migration ledger currently contains 74 entries while the repository has 116 local migration files and three duplicate timestamp groups; do not infer that the difference is simply unapplied migrations. No production schema migration or ledger repair has been performed. Organization-level tenant isolation, server-enforced claim lifecycle, settlement exception database integration, and first legitimate administrator bootstrap remain unverified. The connected project also has unresolved security-advisor findings: five authenticated-callable SECURITY DEFINER functions, an RLS-enabled `role_permissions` table without a client policy, and leaked-password protection disabled. Do not interpret a successful static-site deployment as proof that every backend workflow is live.

## Implementation verification update — 2026-11-21

This section records the latest implementation and live-schema checks. It does not supersede the deployment gates above.

### Verified pull-request implementation status

- [x] PR #48 online settlement-exception lifecycle: after adding the database contract test, CI (44924895215), CareFlow Quality Gate (44924895202), and Dependency Security Audit (44924895207) passed on head `e4aea3868074ef690eab0059576fe0818110e082`. These are repository checks only; no disposable-database execution has been completed.
- [x] PR #61 atomic monthly claim and rejection submission: CI, CareFlow Quality Gate, and Dependency Security Audit passed on head `aed5b08d04d3156e3d943e039922203f888edd82` (runs 44923023928, 44923023923, 44923023985). SQL/RLS integration testing remains outstanding.
- [x] PR #62 GitHub Pages favicon base-path correction: CI, CareFlow Quality Gate, and Dependency Security Audit passed on head `cae2e6118cf46701e212292e7888ab35e2e54838` (runs 44923920293, 44923920288, 44923920289).
- [ ] These pull requests remain unmerged drafts. Passing checks do not mean their changes are present in production.

### Settlement exception live-schema gap

A fresh read-only inspection of the connected Supabase project found `public.claims_settlement_periods`, but did not find `public.settlement_exceptions` or `public.settlement_exception_audit_events`. The repository contains the base table migration `20260908150000_settlement_exception_register.sql`; PR #48 adds the online atomic lifecycle RPC migration `20261120160000_settlement_exception_atomic_lifecycle.sql`.

The online register therefore remains unavailable against the inspected live schema until the migration sequence is reconciled, replayed and tested in a disposable database, then deployed through the approved backup-gated release process. Do not apply either migration directly to production as an ad hoc repair. The remote migration ledger currently reports 74 entries; its normalized version values mean that a missing original filename timestamp alone is not proof of drift. Reconcile by comparing migration names, schema state and repository history together.

### Remaining release blockers

- [ ] Disposable Supabase integration tests for settlement-exception permissions, facility isolation, idempotent detection, status transitions and immutable audit events.
- [ ] Disposable Supabase integration tests for PR #61 monthly claim/rejection RPC atomicity, financial invariants and RLS/grants.
- [ ] Full migration-history reconciliation (remote ledger: 74 entries; repository inventory: 116 migration files; duplicate timestamp groups remain documented).
- [ ] First encrypted full-system backup and verified restore rehearsal.
- [ ] Organization-tenancy foundation and data-ownership implementation, after approved initial organization mapping and backup/migration gates.
- [ ] End-to-end acceptance testing across claims, pre-authorizations, settlement, accounting, offline synchronization, permissions and reporting.
- [ ] Re-run live security advisors after remediation; review the five SECURITY DEFINER findings and role_permissions RLS policy gap, and enable leaked-password protection after confirming the intended auth policy.

No production database schema, data, migration ledger, Auth configuration, grants, policies or indexes were changed during this verification. The 76 unused-index notices remain informational and must not trigger index removal without workload evidence.

### Facility onboarding and individual claim-case prerequisites

- PR #53 (`feat/admin-facility-onboarding`) adds administrator-only facility onboarding and member-management RPCs. Its CI, CareFlow Quality Gate and Dependency Security Audit passed on the recorded head. The included `supabase/tests/facility_admin_onboarding.test.sql` is a read-only privilege/schema contract test and still must be run with `supabase test db` against a disposable project.
- PR #52 (`feat/individual-claim-case-lifecycle`) keeps the insurer-level monthly aggregate `claims` model separate from facility-scoped individual claim cases and immutable case events. Its CI, CareFlow Quality Gate and Dependency Security Audit passed on the recorded head. The included `supabase/tests/individual_claim_case_lifecycle.test.sql` is a schema/security contract test and still must be run against a disposable database.
- At the last recorded connected-project check, there were zero facilities and zero active facility memberships. Consequently, facility onboarding/bootstrap is a real operational prerequisite for testing and enabling individual claim cases and other facility-scoped workflows. No facility or membership was provisioned by this work.

### Settlement exception SQL contract test added

A read-only database contract test, `supabase/tests/settlement_exception_lifecycle.test.sql`, was added to the PR #48 branch at commit `e4aea3868074ef690eab0059576fe0818110e082`. It checks table presence, RLS enablement, authenticated read-only grants, anonymous RPC denial, authenticated RPC grants, SECURITY DEFINER/search-path configuration, facility SELECT policies, immutable audit trigger presence, and the active-exception uniqueness index. This improves regression coverage but does not prove row-level isolation or execute lifecycle transactions. PR #48's new head checks are pending; run this SQL test against a disposable database after the migration sequence is reconciled.

### Backup readiness detail

The backup runbook defines the required GitHub Environment secrets, age encryption recipient, private R2 credentials, Supabase database connection and Edge Function secrets. The current release-readiness record confirms these credentials/key are not yet configured, no encrypted backup has completed, and no restore rehearsal has passed. Treat this as an operational configuration gate, not a code-only task.


### Browser console triage — 2026-11-21

The latest user-reported production browser console confirms two release issues:

- **Settlement exception REST 404:** the browser requests `/rest/v1/settlement_exceptions`. The last read-only inspection of Supabase project `jajfdgknctzqypdtvmxo` found `public.claims_settlement_periods`, but not `public.settlement_exceptions` or `public.settlement_exception_audit_events`. This is consistent with PostgREST returning 404 for a relation that is absent from the exposed schema (or not exposed to the Data API). The known schema gap must be resolved through migration-history reconciliation, disposable-database replay and RLS/transaction integration tests, followed by the backup-gated deployment. Do not patch this by creating tables manually in production, disabling RLS, or exposing broader grants. Confirm the Data API schema exposure/grants as part of deployment verification.
- **Favicon 404 at the domain root:** the browser requests `https://kingpumpski.github.io/favicon.ico`, while the repository's Pages app is hosted at `/careflow-hub/`. Main's current `index.html` lacks an explicit favicon link. PR #62 adds `<link rel="icon" href="%BASE_URL%favicon.ico" sizes="any" />`, and the Vite Pages build sets `base: "/careflow-hub/"`. PR #62 remains an unmerged draft at head `cae2e6118cf46701e212292e7888ab35e2e54838`; its passing checks do not change the deployed site. The fix must be merged through the normal review process and Pages redeployed, then verify the browser requests `/careflow-hub/favicon.ico` and receives HTTP 200.
- **Asynchronous message-channel errors:** repeated `A listener indicated an asynchronous response ... message channel closed` messages are not currently tied to a CareFlow source location. Browser extensions commonly emit this class of message. Re-test in a clean Edge profile or with extensions disabled; treat as an application defect only if reproducible there and attributable to a CareFlow listener/message handler.

No production schema, Data API settings, Pages deployment, or other production configuration was changed in response to these console messages.



## Implementation verification update — 2026-11-22

This update supersedes earlier pull-request state descriptions above where they conflict. It records repository changes only; it does not certify live database workflows or replace the backup, migration, security, and operational release gates.

### Merged repository changes

The following pull requests are merged into `main`:

- [x] PR #55 — records the connected Supabase security-advisor findings and cautions against unreviewed RLS, SECURITY DEFINER, or index changes.
- [x] PR #56 — documents the organization-tenancy target model, ownership boundaries, migration phases and acceptance requirements. This is a design document, not tenant isolation implementation.
- [x] PR #58 — strengthens bulk import validation and diagnosis/catalog master-data integrity.
- [x] PR #59 — validates insurance-history imports and prevents conflicting monthly claim/payment writes.
- [x] PR #60 — validates procedure-template costs, duplicate names, imported values and arithmetic.
- [x] PR #62 — fixes the GitHub Pages favicon path using Vite's base URL.
- [x] PR #64 — saves related Settings values through a single upsert request, reports database write errors, and awaits the settings refresh.
- [x] PR #65 — aligns public document/social metadata with the configured Claims Informatics identity and retains the Pages-safe favicon reference.

The implementation PRs above passed their recorded CI, CareFlow Quality Gate and Dependency Security Audit checks before merge. These checks are repository validation; they do not establish that pending database migrations have been applied or that production workflows have passed interactive acceptance testing.

PR #63 was closed as superseded by PR #65. No code from PR #63 was separately merged.

### Remaining database-dependent pull requests

The following work remains unmerged and must not be deployed to production until migration reconciliation, backup/restore verification and disposable-database tests are complete:

- [ ] PR #48 — online settlement exception lifecycle and audit transactions.
- [ ] PR #52 — facility-scoped individual claim-case lifecycle.
- [ ] PR #53 — facility onboarding and membership administration.
- [ ] PR #57 — claim-case financial amount transition integrity.
- [ ] PR #61 — atomic monthly claim/rejection and financial ledger submission.

PR #52 depends on the facility model supplied by PR #53. Review and test the facility foundation first, then the individual claim-case workflow and its financial transition protections. PR #57 overlaps the claim-case lifecycle work and must be reconciled with PR #52 rather than merged as an independent migration without checking the shared migration and schema contracts.

### Still-open operational gates

- [ ] Configure and validate the GitHub `production-backup` environment and Supabase/R2/age secrets without disclosing them in source control or chat.
- [ ] Complete a real encrypted full-system backup and verify its published manifest and R2 read-back checksum.
- [ ] Restore the backup to a separate replacement project and verify PostgreSQL, Auth, Storage, source snapshot, login, RLS and Edge Functions.
- [ ] Reconcile the production migration ledger against all repository migrations and resolve the three duplicate timestamp groups without rewriting applied migration history.
- [ ] Run database contract and transaction tests for PRs #48, #52, #53, #57 and #61 against a disposable database.
- [ ] Review the five SECURITY DEFINER RPC findings individually, confirm the intended `role_permissions` access model, and enable leaked-password protection through the appropriate Auth configuration.
- [ ] Complete organization-level tenancy implementation and cross-tenant RLS tests; the merged PR #56 is design documentation only.
- [ ] Verify a legitimate first administrator and facility bootstrap path without assuming the last recorded zero-facility state has changed.
- [ ] Run current Pages deployment and interactive application acceptance tests after the latest merged commits, including large-table performance and offline/online transitions.

No production schema, data, migration ledger, RLS policy, database grant, Auth setting, index, or Supabase deployment was changed by the repository merges recorded in this update. The no-paid-Supabase-branch restriction remains in force.


### Fresh read-only production snapshot — 2026-11-22

A new read-only inspection of Supabase project `jajfdgknctzqypdtvmxo` confirmed:

- Project status: `ACTIVE_HEALTHY`; PostgreSQL 17.11; region `eu-west-1`.
- Production migration ledger: 74 rows.
- `public.facilities` and `public.facility_memberships` exist, but the facility count is 0 and active membership count is 0.
- `public.claim_cases` is absent.
- `public.settlement_exceptions` and `public.settlement_exception_audit_events` are absent.
- The security advisor still reports one RLS-enabled table without a policy (`public.role_permissions`), five authenticated-callable SECURITY DEFINER functions, and leaked-password protection disabled.

The observed table state confirms that the facility foundation is present but has not been bootstrapped with a facility or active member. It also confirms that individual claim cases and settlement exception tables are not deployed. These are observations only; no production data, schema, grants, policies or Auth settings were changed.


## Implementation verification update — 2026-11-22 (follow-up)

### Hybrid authentication startup hardening

- [x] PR #67 merged: hybrid mode no longer treats unknown Supabase reachability during an online startup as permission to create a synthetic offline administrator session.
- [x] The app now waits on the real Supabase session path while an online reachability probe is pending, enters offline mode after a confirmed failure, and probes again when the browser returns online.
- [x] Unit tests cover explicit mode configuration, pending reachability, offline fallback and successful recovery.
- [x] CI, CareFlow Quality Gate and Dependency Security Audit passed on PR head `99caa58cd11b3880b4c14d429cc3651d31c6b177` before merge.
- [ ] Shared-workstation and intentionally configured offline-mode access still require a broader security review. This fix narrows transient startup exposure; it does not certify all local IndexedDB data access boundaries.

### Monthly claim/rejection permission boundary

PR #61 remains a draft and is not merged. Its implementation was revised after a read-only review of the live role-permission matrix showed that claims officers and data-entry officers have `claims.write`, but not general `payments.write` or `ledger.write` permissions. The earlier three-permission requirement would therefore have excluded those intended claims roles from monthly aggregate submission.

The revised PR now:

- Adds a dedicated `claims.submit_monthly` permission for superusers, administrators, claims officers and data-entry officers.
- Keeps claims officers and data-entry officers without general payment or ledger write access.
- Keeps the exposed public RPC wrappers `SECURITY INVOKER` and delegates only the fixed system-generated financial postings to private `security_internal` `SECURITY DEFINER` helpers.
- Checks `auth.uid()`, `claims.write` and `claims.submit_monthly` inside those private helpers, and validates that the insurer is active.
- Adds unit tests for the role permission boundary and a SQL contract test for helper security, wrapper grants and role assignments.

The updated PR head `0e50bd6da2ee35a87d36a6396bef9a87eda6ccc0` passed CI, CareFlow Quality Gate and Dependency Security Audit. Its SQL contract test has not been executed against a disposable Supabase database, and the transactional commit/rollback behavior has not been integration-tested. Keep PR #61 in draft until those tests and migration-history gates are satisfied.

### Claim-case migration follow-up ordering

PR #57 is now explicitly stacked on PR #52 because both touch the same individual claim-case migration file `20261120170000_individual_claim_case_lifecycle.sql`. Its amount-transition correction must be incorporated into the PR #52 feature branch before that migration is applied anywhere. Do not merge or deploy PR #57 as an independent migration after PR #52's migration has been applied.

### Current live database status

The 2026-11-22 read-only inspection confirmed:

- Supabase project `jajfdgknctzqypdtvmxo` is `ACTIVE_HEALTHY`, PostgreSQL 17.11 in `eu-west-1`.
- The production migration ledger has 74 rows.
- `public.facilities` and `public.facility_memberships` exist, but there are zero facilities and zero active memberships.
- `public.claim_cases`, `public.settlement_exceptions` and `public.settlement_exception_audit_events` do not exist.
- The security advisor still reports the RLS-enabled `public.role_permissions` table without a client policy, five authenticated-callable SECURITY DEFINER functions and disabled leaked-password protection.

These are read-only observations. No production database migrations, RLS changes, grants, Auth settings or data changes were performed.


### Latest main deployment verification — 2026-11-22

After PR #67 merged, main commit `fa947c424a166fed461b0edc9d2d8359a3a2c7c7` completed all repository push checks successfully:

- CI run 44987168218 — passed (migration filename integrity, TypeScript, lint, tests, backup/recovery tests, script syntax and production build).
- CareFlow Quality Gate run 44987168216 — passed (TypeScript, lint, unit tests, backup tests, Edge Function typecheck and production build).
- Dependency Security Audit run 44987168187 — passed.
- GitHub Pages deployment run 44987168182 — build, SPA fallback, deploy and published-site/assets smoke test all passed.

This confirms the repository and static-site release pipeline for that exact main commit. It does not prove interactive browser behavior on every route or certify the pending Supabase database workflows.


## Current release candidate status — 2026-11-22 (latest)

This section supersedes earlier open-PR descriptions in this document.

### Merged repository changes
- PR #69: backup workflow now reports all missing configuration variable names safely and validates the approved project, PostgreSQL URI and TLS requirement. It does not create or configure secrets.
- PR #70: publishes the read-only 74-row production migration ledger and 116-file repository inventory, including the normalized-name comparison and all three duplicate timestamp groups.
- PR #67: hybrid authentication startup no longer creates a synthetic offline administrator while an online Supabase reachability probe is pending.
- PRs #55, #56, #58, #59, #60, #62, #64, #65, #66 and #68 remain merged as recorded in the earlier updates.

### Consolidated open database-dependent release candidates

- **PR #48 — settlement exception lifecycle.** Refactored to public SECURITY INVOKER wrappers and private `security_internal` SECURITY DEFINER helpers; requires payments permission and facility access; detection time is now server-generated. Repository checks are running. The base table migration `20260908150000_settlement_exception_register.sql` is not in the live production ledger, and the settlement exception tables are absent. Disposable-database tests remain mandatory.
- **PR #61 — atomic monthly claims and rejections.** Uses a dedicated `claims.submit_monthly` permission for claims and data-entry roles without granting general `payments.write` or `ledger.write`. CI, CareFlow Quality Gate and Dependency Security Audit passed on the current recorded head. Its SQL contract test and transaction commit/rollback behavior have not been run against a disposable database. The PR remains draft.
- **PR #72 — facility onboarding and individual claim cases.** Consolidates the former PRs #52, #53 and #57 into two ordered migrations: `20261120170000_individual_claim_case_lifecycle.sql` and `20261120173000_facility_admin_onboarding.sql`. It includes first-owner bootstrap, last-owner concurrency protection, facility-scoped claim cases, immutable case events, amount-transition guards, private mutation helpers and public invoker wrappers. CareFlow Quality Gate and Dependency Security Audit passed on the current recorded head; CI is still pending. SQL contract tests have not been executed against a disposable database.
- **PR #23 — RAP.** Remains isolated and disabled by default; it is not part of this release.

PRs #52, #53, #57 and #71 were closed as superseded by consolidated PR #72. No code from those PRs was separately merged.

### Latest main deployment verification

Main commit `ebe2f9165d33006b803b9993850f2ed1f6aa245d` passed CI, CareFlow Quality Gate and Dependency Security Audit. GitHub Pages deployment run `44987762702` completed the production build, SPA fallback verification, deployment and published-site/assets smoke test successfully.

This confirms the static-site release pipeline for that exact main commit. It does not replace interactive browser acceptance tests for all routes or database integration tests.

### Backup and recovery remains blocked

The last observed scheduled full-system backup run, `44888297258`, failed during configuration verification before age installation or backup generation. No archive or verified manifest was produced. PR #69 improves the next preflight's diagnostics, but the required GitHub `production-backup` environment secrets, private R2 bucket credentials and offline age key must still be configured and verified by the project owner. A successful encrypted backup and a replacement-project restore rehearsal remain mandatory.

### Production restrictions

- No production database migration or ledger repair has been performed.
- No production RLS, grants, indexes, Auth settings or data have been changed.
- No paid Supabase branch or replacement project has been created.
- The 74-row/116-file migration reconciliation, three duplicate timestamp groups, backup/restore gate and disposable-database integration tests remain release blockers.


## Consolidated candidate check results — 2026-11-22 (latest)

The following results supersede the earlier "running/pending" labels in the preceding section:

| Candidate | CI | Quality gate | Dependency audit | Database integration |
|---|---|---|---|---|
| PR #48 settlement exceptions | Passed — run 44988181981 | Passed — run 44988182130 | Passed — run 44988181973 | Not run; requires disposable DB |
| PR #61 monthly claims/rejections | Passed — run 44987135665 | Passed — run 44987135713 | Passed — run 44987135638 | Not run; requires disposable DB |
| PR #72 facility onboarding + claim cases | Passed — run 44987946790 | Passed — run 44987946783 | Passed — run 44987946763 | Not run; requires disposable DB |

All three candidates pass their repository-level automated checks on the recorded heads. This does not authorize migration deployment: none has passed a real disposable-database replay, RLS/permission test, concurrency test or production restore rehearsal.

### Current PR organization

- PR #48 — settlement exception lifecycle, open.
- PR #61 — atomic monthly claims and rejections, draft.
- PR #72 — combined facility onboarding and individual claim-case lifecycle, open.
- PR #23 — RAP, isolated and disabled by default.

PRs #52, #53, #57 and #71 were closed as superseded by PR #72. The consolidated candidate contains the facility onboarding and claim-case work once, with two ordered migrations. No duplicate migration implementation was merged.

### Remaining production gates

- The last scheduled backup run `44888297258` failed before archive generation. No verified full-system backup or restore rehearsal exists.
- The production ledger/repository snapshot records 74 ledger rows and 116 repository migration files; only 56 normalized names match directly, with 60 repository files and 18 ledger rows requiring manual source/schema mapping. Three duplicate migration timestamp groups remain.
- The SQL contract tests included in PRs #48, #61 and #72 have not been executed against a disposable Supabase database.
- No production migration, migration-ledger repair, RLS/grant/Auth configuration change, production data change, paid Supabase branch or replacement project has been performed.


### Monthly claims withholding-tax configuration safety — 2026-11-22

A read-only production query found no `system_settings` row with key `withholding_tax_rate`. The atomic monthly-claims migration therefore now fails closed when that setting is missing or blank; it no longer silently assumes 5%. An authorized administrator must enter the approved rate in CareFlow Settings before monthly claim submissions can proceed. The helper continues to reject rates outside 0–100. No production setting was inserted or changed.


## Consolidated implementation and release update — 2026-11-25

This entry supersedes older PR-status and deployment entries above where they conflict.

### Main branch and deployment

- Main commit: `1fc030e4a09540043039a2a0c92a53c1987d5a98`.
- PR #72 (facility onboarding and individual claim-case lifecycle) is merged.
- PRs #86–#88 (decimal-safe financial arithmetic and settlement/WHT corrections) are merged.
- PR #91 (decimal-safe settlement reporting, Backup Center type safety and backup CORS restriction) is merged.
- PR #92 (GitHub Pages HashRouter migration and authentication callback compatibility) is merged.
- PRs #89 and #90 were closed as superseded; no open PRs were present at the latest repository inventory.

The GitHub Pages deployment run `45637863039` completed successfully, including typecheck, lint, tests, production build, HashRouter verification, deployment and published-site smoke test. The current route format is `https://kingpumpski.github.io/careflow-hub/#/reports`. Clean-path legacy bookmarks can still receive the initial GitHub Pages 404 before their compatibility redirect.

### Latest automated checks on main

| Workflow | Run | Result |
|---|---:|---|
| CareFlow Quality Gate | 45637863079 | Passed |
| CI | 45637863129 | Passed |
| Dependency Security Audit | 45637863268 | Passed |
| Disposable PostgreSQL Migration Tests | 45637863077 | Passed |
| GitHub Pages deployment and smoke test | 45637863039 | Passed |

The disposable migration workflow runs all source SQL and SQL contract tests after temporarily assigning unique versions to the three documented duplicate source prefixes inside the disposable job. This is not a production migration repair and does not prove the live ledger/source crosswalk.

### Current implementation boundary

- Claims settlement now has decimal-safe calculations, separate provisional/actual WHT, approved-gross reconciliation, a remittance child ledger, receipt-month reporting and compensating reversals in source.
- Facility onboarding, individual claim-case lifecycle and settlement exception lifecycle code/migrations are in the repository and pass disposable migration replay.
- The production Supabase project has not received these source migrations as part of this work. The last documented live-schema observations still show important drift and missing newer tables.
- Organization-level tenancy remains a design proposal; facility membership is not equivalent to organization isolation.
- The encrypted full-system backup and replacement-project restore rehearsal remain unverified. Backup configuration requires owner-managed secrets and an offline age identity; no secret values should be entered in chat.

### Next release blockers

1. Recover and reconcile the authoritative production migration history and actual schema effects; do not infer from filenames or temporary replay normalization.
2. Complete a verified encrypted backup and restore rehearsal on a separate replacement project before any production schema changes.
3. Implement organization tenancy only through a reviewed end-to-end plan covering business records, RPCs, RLS, storage, realtime, audit, offline sync and cross-tenant negative tests.
4. Verify the exception/remittance workflows against realistic multi-role, concurrency, reversal and cross-month scenarios.
5. Complete a coordinated schema + Edge Function release only after the restored-copy rehearsal and explicit project-owner approval.

No production database writes, migrations, ledger repairs, Auth mutations, or Edge Function deployments were performed by this update.



## Consolidated implementation and production preflight — 2026-11-26

This section supersedes earlier PR and production-status statements above where they conflict.

### Repository changes merged

- PR #120 — corrected permission compatibility diagnostics and release preflight contracts; merge commit `4f83ed39dada046770ae10ac7e0dc8616cf014d4`.
- PR #121 — documented the exact Pre-Authorization finalizer source regression and production catalog mismatch; merge commit `4825d8a7fa231100b6ce749d3e6a9f25130d0141`.
- PR #122 — added a forward-only prepared-handoff correction and fixed its SQL regression test; merge commit `451eeca1930853ab00ee1d2fde9a507a6ec452e1`.

PR #122 passed all four required workflows on exact head `67a787c84559a7c2ec484bad7a53f4b16f83de71`:
- CI run `45837726695` — passed.
- CareFlow Quality Gate run `45837726720` — passed.
- Dependency Security Audit run `45837726728` — passed.
- Disposable PostgreSQL migration replay and SQL contract tests run `45837726780` — passed.

The disposable replay temporarily normalizes the three documented duplicate migration prefixes only inside its ephemeral test job. It does not modify repository migration history or the hosted database.

### Pre-Authorization finalizer correction

The new migration `20261126150000_restore_prepared_preauthorization_handoff_contract.sql` restores `public.preauthorization_submissions` as the canonical prepared email-handoff register, enforces a prepared-only status, and replaces the legacy queue write. The regression test now rejects both `public.preauth_submissions` (legacy insurer execution queue) and `public.pre_auth_submissions` (misspelled relation) in the finalizer.

The RPC records an immutable document revision and email package for officer review. It does not send email, claim delivery, submit to an insurer, or record insurer approval. It also avoids changing the parent request to an insurer-submitted state.

**Important:** the migration is merged into the repository but has not been applied to production. The live production preflight therefore still reports the old finalizer body until a separately authorized deployment is completed.

### Read-only production preflight — 2026-11-26

A fresh execution of `supabase/diagnostics/production-release-preflight.sql` against project `jajfdgknctzqypdtvmxo` returned:

- **20 BLOCKED**
- **2 REVIEW**
- **15 PASS**

The principal blockers remain:
- Settlement exception tables and lifecycle RPCs are absent.
- Remittance ledger and receipt-month view are absent.
- Claim-case tables and lifecycle RPCs are absent.
- `claims_settlement_periods.approved_gross_amount` and `actual_receipt_date` are absent.
- `preauthorization_submissions` is absent and the live finalizer still references the misspelled relation and legacy queue status.
- `claims_officer` still lacks `claims.settlement.read` and `claims.settlement.write`.

The permission schema itself is compatible with the deployed legacy column layout; that is not the blocker. The accounts-officer `payments.read/write` grants are present.

`facilities` and `facility_memberships` both exist but each contains zero rows. Facility onboarding therefore remains a required owner-controlled operational step before facility-scoped workflows can be exercised.

### Settlement and claim-case migration ledger cross-check

A read-only filter of the live migration ledger for settlement/claim-case names returned only:
- `20260908234726 / add_actual_withholding_tax_settlement_state`
- `20260909064811 / claims_settlement_period_model`
- `20260909135839 / index_claims_settlement_period_foreign_keys`

The newer repository migrations for settlement exceptions, remittance events/reversals, receipt-month reporting, scoped settlement permissions and individual claim cases are not represented by those ledger rows. This is direct evidence that the current newer feature schema is not deployed in the observed production catalog; do not infer application state from Git merge status.

### Release restrictions remain

- Issue #31 remains open: no verified encrypted full-system backup and no separate-project restore rehearsal.
- The complete semantic migration crosswalk remains unresolved.
- No production DDL, data changes, migration-ledger repairs, permission grants, Auth changes or Edge Function deployments were made.
- Do not run `supabase db push --linked` or apply the new migrations until the backup/restore and source-history gates are complete.


## Read-only release-gate refresh — 2026-11-27

This section records a fresh read-only check of the owner-confirmed Supabase project `jajfdgknctzqypdtvmxo`. It supersedes older production status snapshots above where dates or observations conflict.

### Live database state

- Migration ledger: **74 rows**; latest version `20260921160938`.
- `public.facilities`: **0 rows**; `public.facility_memberships`: **0 rows**.
- Missing relations: `public.settlement_exceptions`, `public.settlement_exception_audit_events`, `public.claims_settlement_remittances`, `public.claim_cases`, and canonical `public.preauthorization_submissions`.
- Legacy `public.preauth_submissions` remains present; misspelled `public.pre_auth_submissions` remains absent.
- `claims_settlement_periods` still lacks `approved_gross_amount` and `actual_receipt_date`.
- Scoped permission catalogue rows for `claims.settlement.read/write`: **0**; claims-officer scoped grants: **0**. Accounts-officer `payments.read/write` grants: **2** (both present).

The source migrations and repository fixes are not deployed merely because their PRs have merged. No production DDL, data, grants, migration ledger, Auth configuration or Edge Functions were changed during this check.

### Current security advisor

The 2026-11-27 Supabase Security Advisor reports:

- One INFO finding: `public.role_permissions` has RLS enabled and no policies. Preserve deny-by-default behavior; do not add a broad client-read policy to silence the warning.
- Five WARN findings for authenticated-callable SECURITY DEFINER functions: `current_user_has_any_role`, `current_user_has_permission`, `finalize_preauthorization_handoff`, `get_my_permissions`, and `user_has_facility_access`. All five have an empty `search_path`, authenticated EXECUTE and anon denied in the live catalog. The finalizer remains SECURITY DEFINER in production because PR #124 has not been deployed. Review each caller contract and authorization logic individually in a restored copy before any coordinated schema/function release.
- One WARN finding: leaked-password protection is disabled. This requires an owner-approved Auth setting change and user-impact review; it has not been changed.

The performance advisor reports 76 unused-index INFO findings. They are workload-dependent candidates only; do not drop indexes without workload, query-plan and schema reconciliation evidence.

### Repository changes merged after the prior snapshot

- PR #124: public Pre-Authorization finalizer wrapper hardening to SECURITY INVOKER and private helper ACL tightening.
- PR #125: production preflight aligned with the SECURITY INVOKER wrapper contract.
- PR #126: Pre-Authorization source/production drift record refreshed.

These merges do not apply SQL to production. The prepared-handoff migration remains pending production deployment.

### Release blockers, in safe order

1. Configure the owner-managed backup secrets and age recipient; run and verify the first encrypted full-system backup, including R2 read-back and manifest checks.
2. Download, decrypt and verify the archive offline; rehearse database, Auth and Storage restoration in a separate replacement project, then run login/RLS/application smoke tests.
3. Recover the authoritative historical migration SQL where possible and complete the semantic mapping of all 74 live ledger rows to the repository migration sequence. Resolve the three duplicate source version groups without rewriting applied history.
4. Replay and test the complete intended release against the restored copy, including settlement/remittance/reversal/receipt-month behavior, claim cases, scoped permissions and prepared-only Pre-Authorization handoff.
5. Re-run the read-only production preflight and Security Advisor; review each remaining finding and obtain explicit owner approval for a coordinated deployment.
6. Only then consider production migration and matching Edge Function deployment through the protected release workflow.

**Hard stop:** no `supabase db push --linked`, direct production DDL, migration-ledger repair, manual role grant, Auth change or Edge Function deployment before the backup/restore and migration-crosswalk gates pass.


## 2026-11-27 — production schema and optional-module decision

The 2026-11-27 read-only production audit confirms that the connected project remains on 74 migrations (latest `20260921160938`). The project is healthy, but the repository's later migrations have not been deployed. The following relations are absent: `preauthorization_submissions`, `claim_cases`, `claim_case_events`, `settlement_exceptions`, `settlement_exception_audit_events`, `claims_settlement_remittances`, and `claims_settlement_receipt_months`. The live settlement-period table also lacks `approved_gross_amount` and `actual_receipt_date`.

The legacy `preauth_submissions` table exists but is an insurer execution-queue legacy relation. The canonical prepared-only handoff relation is `preauthorization_submissions`; the two must never be conflated. The live public finalizer wrapper remains SECURITY DEFINER, while the merged source contract expects SECURITY INVOKER. The pre-authorization feature remains disabled until the complete deployed function/table/RLS/permission contract passes preflight.

Exact production counts from read-only SQL: `facilities` 0; `facility_memberships` 0; `user_roles` 1; `profiles` 1; `app_permissions` 15; `role_permissions` 59; `user_permission_overrides` 0. Organization and organization-membership tables do not exist. The module entitlement architecture is therefore not yet implementable as a tenant-authoritative runtime feature.

PR #129 (Statement of Account totals), PR #130 (payment-month reporting compatibility and route verification), and PR #131 (database capability release gates) have been merged. Their source changes do not alter production schema. PR #131's build-time variables are global release safeguards only; they are not a per-organization module entitlement mechanism.

**Product decision:** retain a single shared application/schema and make optional modules available to each onboarded organization through server-authoritative organization entitlements. Keep user permissions and facility memberships separate. Do not provision separate schemas per customer or enable all modules for all users by default.

**Pre-authorization scope:** internal document preparation, immutable PDF/version records, email drafting and internal officer handoff only. Insurer submission, acknowledgement, tracking and approval remain external-system activities and must not be represented as CareFlow outcomes.

The Security Advisor snapshot on 2026-11-27 reports: `role_permissions` has RLS but no client policy (preserve deny-by-default), five authenticated-callable SECURITY DEFINER functions requiring individual caller-contract review, and leaked-password protection disabled. No policy, function ACL, Auth setting or database object was changed during this audit.

No production SQL, DDL, data mutation, migration push, migration-ledger repair, Auth change or Edge Function deployment was performed.
