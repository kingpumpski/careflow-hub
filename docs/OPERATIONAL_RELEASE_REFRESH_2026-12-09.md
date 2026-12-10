# CareFlow Hub production release refresh — 2026-12-09

**Repository baseline:** `main` after PR #283, merge commit `5e8310da5aaaa54317d0a9907e5f0bf5983ae40f`  
**Production Supabase project:** `jajfdgknctzqypdtvmxo`  
**Evidence:** read-only production catalog queries, migration listing, current source preflight SQL and Supabase security/performance/health advisor response  
**Release decision:** **BLOCKED — no production rollout authorized or performed**

This report records the current production boundary. It does not authorize production DDL/DML, grants, RLS changes, Auth/Storage/Edge Function changes, migration-ledger repair, deployments, backfills, facility creation or feature activation.

## 1. Repository and workflow state

- PR #281 merged: department supervisors can view only their own delegation-authority history; issuance/revocation controls remain system-superuser-only.
- Post-merge CI, CareFlow Quality Gate, dependency audit, disposable PostgreSQL migration replay and GitHub Pages deployment all passed.
- PR #283 merged the department notification recipient-scoping correction and multi-facility behavior test; post-merge CI, Quality Gate, Dependency Security Audit, disposable PostgreSQL migration replay and GitHub Pages build/deployment all passed.
- This documentation refresh is rebased onto the latest main baseline because the earlier PR #282 branch diverged.
- PR #128 remains open and untouched. Backup development remains paused.

## 2. Production migration and tenancy baseline

Read-only production inspection on 2026-12-09 returned:

| Check | Current result |
|---|---|
| Migration ledger rows | 74 |
| Latest ledger version | `20260921160938` |
| Latest ledger name | `fix_facility_policy_recursion_runtime` |
| Facilities | 0 |
| Facility memberships | 0 |
| Department relations (five expected tables) | 0 |
| Audit-to-notification trigger on `public.audit_logs` | Absent |
| Notification table columns | `id, user_id, title, message, read, created_at` |

The source migrations added since the production ledger head remain unreleased. The department delegation tables and notification metadata/trigger are not present in production. No facility test environment can be exercised against the current production schema.

## 3. Current production release preflight

The repository's current `supabase/diagnostics/production-release-preflight.sql` was executed read-only against the production project. It returned **134 checks**:

| Status | Checks |
|---|---:|
| BLOCKED | 111 |
| PASS | 19 |
| REVIEW | 4 |

The 111 blocked results include:
- Missing settlement/remittance/receipt-month and settlement-exception relations, columns and RPCs.
- Missing claim-case and diagnosis-draft relations/RPCs.
- Missing WHT certificate receipt/correction relations, RPCs and certificate-backed outstanding-view fields.
- Missing facility onboarding and facility/report-letterhead RPCs, facility letterhead settings relation, logo bucket and scoped Storage policies.
- Prepared pre-authorization handoff relation/status/security drift.
- Missing claims settlement permission catalogue/grant rows.
- Anonymous/PUBLIC table ACLs that do not meet the diagnostic's least-privilege contract on several existing operational tables.

The four REVIEW checks include inventory/manual review and present-but-not-fully-verified signatures/ledger metadata. Passing checks are limited to existing base relations, selected ACL boundaries and schema compatibility; they do not establish operational readiness.

## 4. Security advisor findings

The current Supabase advisor response reports:
- Leaked-password protection disabled (Auth configuration warning; owner-approved setting change and impact review required).
- Five authenticated-callable SECURITY DEFINER public functions: `current_user_has_any_role`, `current_user_has_permission`, `finalize_preauthorization_handoff`, `get_my_permissions`, and `user_has_facility_access`.

A fresh read-only ACL probe confirms all five have an empty `search_path`, authenticated EXECUTE, anon denied and no PUBLIC EXECUTE. Do not blanket-revoke them: their application/RLS callers require individual call-path review. The prepared-handoff wrapper's live SECURITY DEFINER mode remains a known source/production drift item; its private helper also needs the reviewed ACL correction.

## 5. Department delegation and notifications

The department delegation source foundation and follow-on history/visibility changes pass disposable migration replay and repository CI. However, production has none of the five department relations and no notification fan-out trigger, so this capability is not released.

PR #283 has corrected the source notification-routing defect with migration `20261209143934_department_notification_recipient_scoping.sql`: department audit events now include authoritative facility scope, and department-only events bypass generic facility-wide fan-out. A two-facility/three-department behavioral test verifies actual recipients and exclusions. This is source-only; production still has no department relations or notification fan-out trigger, so the feature remains unreleased.

Department grants also intentionally remain outside the global permission resolver. They must not be described as effective operational permissions until a separate context-aware resolver and its consumers are released and tested.

## 6. Release gates and next sequence

1. Department notification routing and multi-facility behavior tests are implemented and merged in PR #283; retain the production release gate.
2. Keep the department grants out of the global permission resolver until context-aware authorization is designed and verified.
3. Continue the exact-byte migration provenance crosswalk; do not rewrite historical migration files or ledger rows and do not resolve ambiguous matches by inference.
4. Build a reviewed forward-only release manifest from the actual production catalog.
5. Rehearse the exact bundle against a restored production copy. If a restored copy cannot be provisioned without a paid branch, record that limitation and do not substitute a blind production push.
6. Resolve the eight core operational tables' missing `facility_id` using a signed data-owner mapping. Never infer legacy ownership from insurer, company name, email domain, creator or timestamp.
7. Release facility tenancy and permission foundations before settlement, WHT certificates, letterhead persistence, prepared handoff or diagnosis-draft persistence.
8. Keep each feature independently gated until its own production catalog, security, behavior and cross-facility tests pass.
9. Require explicit owner approval for the exact production migration bundle, change window, verified backup/restore and rollback/forward-recovery plan.

## 7. Safety record

- This refresh used read-only production catalog, migration-list and advisor queries.
- No production DDL/DML, grants, RLS, Auth, Storage, Edge Function, data, migration-ledger or feature-flag changes were made.
- No facility or membership was created; no legacy data was backfilled.
- No paid Supabase branch was created.
- Backup development remains paused.
