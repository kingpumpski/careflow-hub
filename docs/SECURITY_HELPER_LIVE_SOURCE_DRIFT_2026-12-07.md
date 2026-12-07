# Production permission-helper drift — read-only finding (2026-12-07)

**Project:** `jajfdgknctzqypdtvmxo`  
**Repository baseline:** main at `520c62927d7395afc78e3afba6a73e0307634c98` before this documentation-only PR  
**Inspection:** read-only PostgreSQL catalog/function-definition queries  
**Status:** release blocker for system-administrator consistency; no production changes made

## Finding

The live production definitions of the internal permission and facility helpers do not match the repository's documented system-administrator authority model.

The live public wrappers are SECURITY DEFINER functions with an empty search path. The relevant wrappers delegate as follows:

- `public.current_user_has_permission(text)` delegates to `security_internal.current_user_has_permission(text)`.
- `public.user_has_facility_access(uuid)` independently checks for superuser/admin roles OR active facility membership.
- `public.get_my_permissions()` returns role permissions and explicit allowed overrides, minus explicit denied overrides.

The live private helper definitions inspected on 2026-12-07 show:

1. `security_internal.current_user_has_permission(text)` checks an explicit allowed override, or a role permission when no override row exists. It does **not** contain the superuser/admin bypass.
2. `security_internal.user_has_facility_access(uuid)` checks only active facility membership. It does **not** contain the superuser/admin bypass.
3. `public.get_my_permissions()` does not return the full permission catalogue for superuser/admin roles.

This differs from the repository's intended model. In particular, source migrations `20260910090000_system_administrator_global_access.sql` and `20261124132000_harden_internal_permission_grants.sql` define the private permission helper with an explicit superuser/admin bypass. The earlier migration also repairs `get_my_permissions()` to return the complete catalogue for those roles and defines the private facility helper with the same global administrator bypass.

## Why this matters

A public authorization check and a private helper check can produce different results for the same authenticated administrator. Private SECURITY DEFINER workflows that call the internal helpers may therefore deny a legitimate system administrator who does not also hold a facility membership or an ordinary permission grant. The UI's permission list can likewise fail to represent the intended global administrator model.

This is not a reason to add ad hoc administrator grants, modify user records, or broaden RLS. The correct fix is to reconcile the live function definitions with the authoritative migration provenance and then validate the intended behavior in a restored disposable copy.

## Required safe remediation

1. Treat this as a confirmed live/source definition drift, not proof that a particular migration is safe to replay.
2. Reconcile the 74-row production migration ledger and deployed migration artifact before preparing a forward-only repair.
3. On a restored disposable production copy, verify all three resolver paths agree for superuser, admin, ordinary role-permission, explicit allowed override, explicit denied override and no-facility-membership cases.
4. Test private SECURITY DEFINER RPCs and representative RLS policies with those identities.
5. If a forward-only repair is required, make the internal helpers and `get_my_permissions()` consistent in one reviewed migration, with explicit grants, fixed search paths and SQL regression tests.
6. Do not deploy or apply the repair to production without separate explicit approval after provenance and restore gates pass.

## Evidence captured

The read-only catalog inspection returned the live function source, owner, SECURITY DEFINER flag, fixed `search_path`, and EXECUTE ACLs for the public and `security_internal` helper functions. The source comparison was made against the two repository migrations named above.

No production DDL/DML, role or permission changes, migration-ledger edits, Auth changes, Edge Function deployments or secrets changes were performed.

## Related release constraints

- Department delegation must remain disabled until its database authority model is implemented and verified.
- Production migration provenance remains unresolved; similar SQL or matching timestamps do not prove a migration was applied.
- Backup development remains paused and outside this remediation.
