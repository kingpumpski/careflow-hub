# Department-scoped permission delegation — implemented contract and release gates

Status: **repository implementation present; production capability unreleased**  
Repository baseline: `main` after PR #283 (merge commit `5e8310da5aaaa54317d0a9907e5f0bf5983ae40f`)  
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

**Source correction completed in PR #283:** the forward-only migration `20261209143934_department_notification_recipient_scoping.sql` now resolves the department's authoritative facility and includes it in the audit payload. Department events bypass the generic facility-wide fan-out and notify only the affected subject, actor, active supervisors of the exact department with active facility membership, and system administrators. Auth-recipient validation, recipient-only RLS, source-audit idempotency and summary-only notification content are preserved.

The PR also adds a multi-facility behavioral SQL test proving that a subject, actor and supervisor of the exact department receive the event, while an ordinary member, another department's supervisor and another facility's supervisor do not. The full migration chain and SQL contract/behavior tests passed on disposable PostgreSQL; CI, Quality Gate and Dependency Security Audit passed before merge.

**Production remains unreleased:** this source correction does not create the production tables, notification metadata columns or trigger in the live database. Department Access remains gated by the complete production capability preflight.

## 5. Verification evidence and remaining test depth

The repository currently has SQL contracts for:
- Department table RLS and revoked direct client table privileges.
- Composite scope constraints and active grant/authority uniqueness.
- Authenticated-only public wrappers and private helper execution boundaries.
- Self-grant rejection and unauthenticated mutation rejection.
- Explicit delegation authority, permission possession, expiry and global-denial checks.
- Revocation and invalidation on supervisor removal, membership suspension, department deactivation, facility suspension and permission disablement.
- Audit-trigger installation, generic notification recipient isolation/idempotency/safe-payload requirements, and department-specific multi-facility recipient behavior.
- Authority-history access limited to the system superuser or the supervisor who owns the authority record.

The notification behavior test creates two facilities and three departments, then inspects actual notification rows for the subject, actor, exact-department supervisor and unrelated users. Other department lifecycle and authorization contracts still include source-definition assertions; broader actor-by-actor grant/revoke race and rollback testing remains a release prerequisite.

## 6. Required rollout sequence

1. Keep the source migrations additive and forward-only; do not rewrite historical migrations or production ledger rows.
2. Notification routing and multi-facility recipient isolation are implemented and merged in PR #283; keep this source-only until the production capability preflight passes.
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
