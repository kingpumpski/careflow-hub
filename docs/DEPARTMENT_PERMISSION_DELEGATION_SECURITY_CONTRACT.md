# Department-scoped permission delegation — security contract

Status: design contract for the next database foundation migration  
Scope: source/repository design only; this document does not authorize production changes.

## Why this foundation is required

The production schema inspection on 2026-12-07 found no department catalogue, department memberships, supervisor/delegation relations, department fields on facility memberships, or scope/delegator/expiry fields on `user_permission_overrides`.

The existing `user_permission_overrides` table is a global per-user override mechanism. It is not a safe representation of departmental authority. Department supervisors must not be routed through the existing global `admin-user-action` workflow, and a job title or application role such as `claims_officer` must never imply supervisor authority.

## Target authority model

Department authority is a separate axis from application roles and facility membership:

1. A facility has explicitly configured departments.
2. A user must have an active facility membership and an active membership in the relevant department.
3. A department membership may be explicitly designated as a supervisor membership. Supervisor status is scoped to that department and facility.
4. Delegation authority is explicit and permission-specific. It is not inferred from supervisor status, an application role, possession of a broad management permission, or user-editable profile/JWT metadata.
5. A delegated permission is valid only while the recipient's facility and department memberships are active, the grant has not been revoked, and its expiry (if any) has not passed.

A user may belong to multiple departments. Do not add a single department identifier to `profiles` or infer department membership from email, role, job title, or historical claim ownership.

## Required database concepts

The migration should establish equivalent normalized relations (final names may follow existing repository conventions):

- **Facility departments** — department identity, facility foreign key, stable code/name, active state, timestamps; unique department code per facility.
- **Department memberships** — department, user, active state, explicit member/supervisor designation, actor and timestamps; no duplicate active membership for the same user/department.
- **Delegation authorities** — explicit actor, facility, department and permission key; grantor, reason, effective/expiry/revocation metadata. Only a system-authorized administrator may issue or revoke delegation authority.
- **Department permission grants** — recipient, facility, department, permission key, granting supervisor, reason, created/expiry/revocation metadata. This relation is distinct from `user_permission_overrides`.
- **Append-only delegation audit events** — actor, subject, scope, permission, action, reason, correlation identifier and timestamp. Do not copy secrets or unrelated profile data into audit metadata.

All exposed tables require RLS. Direct client INSERT/UPDATE/DELETE should be denied; mutations must use narrowly scoped transactional RPCs. Internal privileged helpers belong in a non-exposed schema, pin an empty search path, verify `auth.uid()`, and have explicit EXECUTE ACLs. Avoid adding public SECURITY DEFINER entry points unless the caller contract requires one and its ACL is tested.

## Non-negotiable authorization invariants

Every grant/revoke transaction must enforce all of the following in the database, not only in React or an Edge Function:

- Actor is authenticated and has an active facility membership and active membership in the target department.
- Actor is explicitly designated as a supervisor for that exact department and facility.
- Actor has an active, permission-specific delegation authority for the permission being granted. A permission catalogue entry is not delegable by default.
- Actor's delegation authority is limited to the same facility and department; no cross-department or cross-facility grant.
- Recipient is a different user and has active facility and department memberships in the same scope.
- Recipient cannot be assigned a system role or an administrative/system privilege through delegation.
- The permission key exists in the canonical `app_permissions.key` catalogue and is explicitly marked/authorized as delegable by the authority model.
- Grant expiry is bounded by the authority expiry and any configured maximum duration.
- Revocation requires authority in the same scope and records an immutable event; expired or revoked grants never contribute to effective permissions.
- A supervisor cannot create, renew, or modify their own permission grant or delegation authority.
- The last active facility owner/system administrator protections remain separate and unchanged.
- Explicit global denials continue to win over delegated grants; delegated grants must not silently erase or rewrite global overrides.
- Role changes and global overrides remain system-administrator operations and are not part of department delegation.

Use row locks or equivalent concurrency control when checking authority, memberships and active grants so a concurrent revocation/deactivation cannot race a grant into existence.

## Effective permission resolution

The authoritative server-side permission resolver must combine:

1. system role permissions and existing system-administrator rules;
2. existing global user overrides, preserving their current precedence;
3. active department grants whose facility membership, department membership, grantor authority and expiry are all still valid.

A global explicit denial must take precedence over a department grant. A department grant must never elevate a user to superuser/admin or grant a permission outside the explicit delegation allowlist. Update `get_my_permissions()` and `current_user_has_permission(text)` together, with tests proving they agree. Until that complete contract is deployed and verified, the existing resolver remains authoritative and department-granted permissions must not be surfaced in the UI.

## Transactional RPC contract

The migration should expose narrowly scoped operations for:

- creating/updating a facility department (system-administrator-only);
- adding/deactivating department members and explicitly assigning/removing supervisor designation (system-administrator-only);
- issuing/revoking a permission-specific delegation authority (system-administrator-only);
- granting/revoking a department permission (authorized supervisor only);
- listing effective grants within the actor's permitted department/facility scope.

Grant/revoke operations must atomically validate authority, write the grant state, append audit events, and create notifications for the affected recipient and relevant actor/department administrators. A failed audit or notification insert must roll back the mutation. Notifications must not reveal permission details to unrelated users.

## Required SQL contract tests

Tests must cover:

- unauthenticated caller and ordinary member denied;
- claims officer without supervisor designation denied;
- supervisor without explicit permission-specific delegation authority denied;
- actor cannot grant to self;
- recipient outside department or facility denied;
- cross-department and cross-facility attempts denied;
- inactive/suspended facility or department membership denied;
- unknown and non-delegable permission keys denied;
- admin/superuser/system-management permissions denied even if mistakenly listed as delegable;
- grant expiry cannot exceed delegation-authority expiry or maximum duration;
- revoked/expired authority prevents new grants and invalidates existing grants according to policy;
- global explicit denial wins over a department grant;
- supervisor cannot alter roles or global overrides;
- concurrent membership deactivation/revocation and grant cannot produce an unauthorized active grant;
- audit and notification rows are created atomically and contain no sensitive payload;
- direct table writes are denied and RLS prevents cross-scope reads;
- resolver and `current_user_has_permission` return consistent answers.

## Rollout and release gates

1. Generate the migration filename with the project's installed Supabase CLI (currently reported as 2.111.0); do not invent a timestamp or hand-create the migration file.
2. Implement schema, private helpers, RPCs, resolver integration and SQL contract tests in that generated migration/test pair.
3. Replay the complete migration sequence and tests against a disposable PostgreSQL database.
4. Review function ownership, SECURITY DEFINER status, search paths, schema USAGE and role-effective EXECUTE grants.
5. Run the repository permission/RLS diagnostics and full quality workflows.
6. Keep all department-delegation UI disabled until the database capability preflight confirms the entire contract.
7. Production deployment requires separate migration-history reconciliation, restored-copy rehearsal and explicit owner approval. Never run `supabase db push --linked` as part of this work.

## Current implementation boundary

This document is a source design contract only. It does not change production tables, grants, Auth settings, users, permissions, notifications, or migration history. The paused backup workstream remains out of scope.
