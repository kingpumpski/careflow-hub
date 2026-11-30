-- Read-only audit of privileged pre-authorization/RBAC functions.
-- Run against the target database before enabling prepared handoff or relying
-- on SECURITY DEFINER helpers. This script performs no DDL, DML or ACL changes.

WITH target_functions AS (
  SELECT
    p.oid,
    n.nspname,
    p.proname,
    pg_get_function_identity_arguments(p.oid) AS identity_arguments,
    p.proowner,
    p.prosecdef,
    p.proconfig,
    p.proacl,
    pg_get_functiondef(p.oid) AS definition
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE (n.nspname = 'public' AND p.proname IN (
    'current_user_has_any_role',
    'current_user_has_permission',
    'get_my_permissions',
    'user_has_facility_access',
    'finalize_preauthorization_handoff'
  ))
  OR (n.nspname = 'security_internal' AND p.proname IN (
    'current_user_has_any_role',
    'current_user_has_permission',
    'user_has_facility_access',
    'finalize_preauthorization_handoff'
  ))
),
function_acl AS (
  SELECT
    f.oid,
    bool_or(a.grantee = 0 AND a.privilege_type = 'EXECUTE') AS public_execute_acl,
    bool_or(a.grantee = (SELECT oid FROM pg_roles WHERE rolname = 'anon')
      AND a.privilege_type = 'EXECUTE') AS anon_execute_acl
  FROM target_functions f
  CROSS JOIN LATERAL aclexplode(
    COALESCE(f.proacl, acldefault('f', f.proowner))
  ) a
  GROUP BY f.oid
)
SELECT
  f.nspname AS schema_name,
  f.proname AS function_name,
  f.identity_arguments,
  pg_get_userbyid(f.proowner) AS owner_name,
  f.prosecdef AS security_definer,
  COALESCE(array_to_string(f.proconfig, '; '), '<unset>') AS function_config,
  COALESCE(a.public_execute_acl, false) AS public_execute_acl,
  COALESCE(a.anon_execute_acl, false) AS anon_execute_acl,
  has_function_privilege('anon', f.oid, 'EXECUTE') AS anon_effective_execute,
  has_function_privilege('authenticated', f.oid, 'EXECUTE') AS authenticated_effective_execute,
  has_function_privilege('service_role', f.oid, 'EXECUTE') AS service_role_effective_execute,
  (f.proconfig IS NOT NULL AND EXISTS (
    SELECT 1 FROM unnest(f.proconfig) setting
    WHERE setting = 'search_path=""'
  )) AS explicit_empty_search_path,
  CASE
    WHEN f.prosecdef AND (
      has_function_privilege('anon', f.oid, 'EXECUTE')
      OR COALESCE(a.public_execute_acl, false)
      OR NOT (f.proconfig IS NOT NULL AND EXISTS (
        SELECT 1 FROM unnest(f.proconfig) setting
        WHERE setting = 'search_path=""'
      ))
    ) THEN 'BLOCKED_REVIEW_SECURITY_DEFINER_ACL_OR_SEARCH_PATH'
    WHEN f.prosecdef THEN 'REVIEW_SECURITY_DEFINER_BODY_AND_CALLERS'
    ELSE 'SECURITY_INVOKER'
  END AS assessment,
  (f.definition ILIKE '%pre_auth_submissions%') AS references_legacy_misspelled_relation,
  (f.definition ILIKE '%preauth_submissions%') AS references_legacy_queue_relation
FROM target_functions f
LEFT JOIN function_acl a ON a.oid = f.oid
ORDER BY f.nspname, f.proname, f.identity_arguments;

-- Relation contract used by the live prepared-handoff helper.
SELECT
  to_regclass('public.preauth_submissions') IS NOT NULL AS legacy_preauth_submissions_exists,
  to_regclass('public.pre_auth_submissions') IS NOT NULL AS misspelled_pre_auth_submissions_exists,
  to_regclass('public.preauthorization_submissions') IS NOT NULL AS canonical_prepared_submissions_exists;
