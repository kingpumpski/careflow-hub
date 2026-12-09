# Department-scoped permission delegation — implemented contract and release gates

Status: **repository implementation present; production capability unreleased**  
Repository baseline: `main` after PR #281 (merge commit `52ab591448287611198f6bc1252a5895a5384315`)  
Production project: `jajfdgknctzqypdtvmxo`

This document records the implemented source contract and the remaining release requirements. It does not authorize production DDL/DML, grants, RLS changes, Auth/Storage changes, migration-ledger edits, deployments, or feature activation.

## 1. Production boundary

The 2026-12-09 read-only production inspection still finds no department catalogue, department memberships, delegation authorities, permission grants, or audit-to-notification trigger. The production migration ledger still ends at `20260921160938`; the department migrations are source-only and have not been released.

Consequently, the Department Access feature must remain gated by its complete database capability preflight. A successful repository merge or disposable PostgreSQL replay is not evidence that production has the required schema or RPCs.

## 2. Implemented source authority model

The source migration `20261207144304_departmental_permission_delegation_foundation.sql` introduces:

- Facility-scoped departments with stable codes and active state.
- Department memberships tied by composite foreign keys to the matching facility membership and user.
- Explicit supervisor designation per department membership; application role or job title never implies supervisor status.
- A permission allowlist that defaults to disabled.
- Permission-specific delegation authorities issued and revoked by system superusers.
- Department-scoped permission grants issued by a designated supervisor only while the supervisor has active authority for that exact permission.
- Composite facility/department/user/authority foreign keys, active-grant uniqueness, bounded expiry and RLS with direct client table access revoked.
- Private SECURITY DEFINER helpers with an empty search path and explicit EXECUTE ACLs; public RPC wrappers remain SECURITY INVOKER and authenticated-only.

The grant path rejects self-grants, inactive or cross-scope recipients, system administrators as recipients, missing or expired authority, permissions no longer held by the supervisor, disabled delegation permissions, grants that outlive authority, and explicit global recipient denials. Grants are limited to 90 days and to the authority expiry.

Revocation, authority expiry/revocation, supervisor removal, department deactivation, permission disablement and facility membership suspension invalidate dependent grants/authorities and write audit events in the same transaction. The source SQL tests inspect these lifecycle contracts.

## 3. Deliberate effective-permission boundary

**Department grants are not currently merged into the global permission resolver.** The source migration deliberately leaves `current_user_has_permission(text)` and `get_my_permissions()` unchanged so a department grant cannot silently become an unscoped facility-wide or application-wide permission.

The Department Access UI and history RPCs manage and display scoped grants and authorities. They do not prove that every operational page or RPC consumes a department context. Do not represent a scoped grant as an effective operational permission until a separate context-aware resolver and its consumers are implemented and tested.

Any future resolver work must preserve global explicit-denial precedence, facility and department scope, supervisor authority validity, recipient membership validity, expiry/revocation, and the protected system/admin permission denylist. It must not change role assignments or global overrides.

## 4. Audit and notification delivery

Department mutation helpers write structured audit events to `public.audit_logs`. The audit-to-notification trigger is intended to create idempotent, summary-only notifications and to keep direct client execution of the trigger function revoked.

**Outstanding source correction identified 2026-12-09:** `write_department_audit_event` currently records the department ID and affected user but does not include the department's facility ID in `new_data`. The generic notification fan-out therefore cannot reliably route department events to the relevant department administrators. Its facility-wide recipient path is also too broad to reuse unchanged for department-only events.

The required forward-only correction must:
1. Resolve and include the department's facility ID in the audit event, without serializing sensitive permission or business data.
2. Route department grant/membership/authority events to the affected subject, actor, and only the active supervisors/administrators authorized for that department; do not broadcast these events to every facility member.
3. Keep authority-issuance/revocation notices scoped to the affected supervisor and relevant system administrator(s).
4. Preserve valid Auth-recipient checks, recipient-only RLS, source-audit-event idempotency, and transaction rollback if notification insertion fails.
5. Add behavioral SQL tests using distinct facilities/departments to prove that unrelated members and supervisors receive no notification, while the intended subject/actor/admin recipients do.
6. Verify safe message text and metadata; do not expose permission details to unrelated users.

Until this correction and its behavioral tests are merged and replayed, notification delivery for department delegation must be treated as incomplete even though the audit event is written.

## 5. Verification evidence and remaining test depth

The repository currently has SQL contracts for:
- Department table RLS and revoked direct client table privileges.
- Composite scope constraints and active grant/authority uniqueness.
- Authenticated-only public wrappers and private helper execution boundaries.
- Self-grant rejection and unauthenticated mutation rejection.
- Explicit delegation authority, permission possession, expiry and global-denial checks.
- Revocation and invalidation on supervisor removal, membership suspension, department deactivation, facility suspension and permission disablement.
- Audit-trigger installation and generic notification recipient isolation/idempotency/safe-payload requirements.
- Authority-history access limited to the system superuser or the supervisor who owns the authority record.

These tests include source-definition assertions. They do not substitute for behavioral fixture tests that create two facilities, multiple departments, supervisors, recipients and unrelated users, execute grant/revoke operations under each actor identity, and inspect actual audit and notification rows. That behavioral coverage is a release prerequisite.

## 6. Required rollout sequence

1. Keep the source migrations additive and forward-only; do not rewrite historical migrations or production ledger rows.
2. Complete the notification-routing correction and multi-facility behavioral tests.
3. Complete context-aware effective-permission design separately; keep department grants out of global permission resolution until then.
4. Replay the full source migration chain and SQL tests on disposable PostgreSQL; inspect ownership, SECURITY DEFINER modes, empty search paths, schema USAGE, role-effective EXECUTE, RLS and indexes.
5. Reconcile all 74 production migration-ledger rows against exact source provenance. Candidate-only and ambiguous matches must remain explicitly unresolved.
6. Rehearse the reviewed migration bundle against a restored production copy. Do not create a paid Supabase branch.
7. Confirm the production project identity and obtain explicit owner approval for the exact release bundle and change window.
8. Only then apply approved production migrations and verify the post-release catalog and behavior. Never use `supabase db push --linked` as a shortcut.

## 7. Safety invariants

- No inferred department membership from role, job title, email, profile metadata or historical claim ownership.
- No self-grant, cross-department grant, cross-facility grant or system/admin privilege delegation.
- No global permission override mutation by department supervisors.
- No direct client writes to delegation tables.
- No facility-wide broadcast for department-only events.
- No production DDL/DML, grants, RLS, Auth, Storage, Edge Function, migration-ledger or feature-flag changes without explicit approval.
- Backup development remains paused; PR #128 is outside this workstream.
