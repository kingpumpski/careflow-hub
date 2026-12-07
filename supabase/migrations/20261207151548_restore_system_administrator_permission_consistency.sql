-- Restore a single, role-authoritative administrator model across the
-- private permission helper, facility-access helper and browser permission RPC.
-- Forward-only repair; supports both observed deployed RBAC schema variants.
-- No role assignments, user overrides, facility memberships or business rows change.

DO $administrator_permission_consistency$
DECLARE
  v_role_grant_predicate text;
  v_override_column text;
  v_catalog_column text;
  v_override_grant_predicate text;
BEGIN
  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'role_permissions'
        AND column_name = 'granted'
    ) THEN 'rp.granted = true'
    ELSE 'true'
  END
  INTO v_role_grant_predicate;

  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'user_permission_overrides'
        AND column_name = 'allowed'
    ) THEN 'allowed'
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'user_permission_overrides'
        AND column_name = 'granted'
    ) THEN 'granted'
    ELSE NULL
  END
  INTO v_override_column;

  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'app_permissions'
        AND column_name = 'permission_key'
    ) THEN 'permission_key'
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'app_permissions'
        AND column_name = 'key'
    ) THEN 'key'
    ELSE NULL
  END
  INTO v_catalog_column;

  IF v_override_column IS NULL THEN
    RAISE EXCEPTION 'Unsupported user_permission_overrides schema: expected allowed or granted';
  END IF;
  IF v_catalog_column IS NULL THEN
    RAISE EXCEPTION 'Unsupported app_permissions schema: expected permission_key or key';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'role_permissions'
      AND column_name = 'permission_key'
  ) THEN
    RAISE EXCEPTION 'Unsupported role_permissions schema: expected permission_key';
  END IF;

  v_override_grant_predicate := format('uo.%I = true', v_override_column);

  EXECUTE format($ddl$
    CREATE OR REPLACE FUNCTION security_internal.current_user_has_permission(
      p_permission_key text
    )
    RETURNS boolean
    LANGUAGE sql
    STABLE
    SECURITY DEFINER
    SET search_path = ''
    AS $function$
      SELECT
        security_internal.current_user_has_any_role(
          ARRAY['superuser','admin']::public.app_role[]
        )
        OR EXISTS (
          SELECT 1
          FROM public.user_permission_overrides uo
          WHERE uo.user_id = (SELECT auth.uid())
            AND uo.permission_key = p_permission_key
            AND uo.%I = true
        )
        OR (
          NOT EXISTS (
            SELECT 1
            FROM public.user_permission_overrides uo
            WHERE uo.user_id = (SELECT auth.uid())
              AND uo.permission_key = p_permission_key
          )
          AND EXISTS (
            SELECT 1
            FROM public.user_roles ur
            JOIN public.role_permissions rp
              ON rp.role::text = ur.role::text
            WHERE ur.user_id = (SELECT auth.uid())
              AND rp.permission_key = p_permission_key
              AND %s
          )
        );
    $function$;
  $ddl$, v_override_column, v_role_grant_predicate);

  CREATE OR REPLACE FUNCTION security_internal.user_has_facility_access(
    p_facility_id uuid
  )
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path = ''
  AS $function$
    SELECT
      p_facility_id IS NOT NULL
      AND (
        security_internal.current_user_has_any_role(
          ARRAY['superuser','admin']::public.app_role[]
        )
        OR EXISTS (
          SELECT 1
          FROM public.facility_memberships fm
          WHERE fm.facility_id = p_facility_id
            AND fm.user_id = (SELECT auth.uid())
            AND fm.status = 'active'
        )
      );
  $function$;

  EXECUTE format($ddl$
    CREATE OR REPLACE FUNCTION public.get_my_permissions()
    RETURNS TABLE(permission_key text)
    LANGUAGE sql
    STABLE
    SECURITY DEFINER
    SET search_path = ''
    AS $function$
      SELECT ap.%I::text
      FROM public.app_permissions ap
      WHERE EXISTS (
        SELECT 1
        FROM public.user_roles admin_role
        WHERE admin_role.user_id = (SELECT auth.uid())
          AND admin_role.role::text IN ('superuser', 'admin')
      )
      UNION
      SELECT rp.permission_key::text
      FROM public.user_roles ur
      JOIN public.role_permissions rp
        ON rp.role::text = ur.role::text
      WHERE ur.user_id = (SELECT auth.uid())
        AND %s
        AND NOT EXISTS (
          SELECT 1 FROM public.user_roles admin_role
          WHERE admin_role.user_id = (SELECT auth.uid())
            AND admin_role.role::text IN ('superuser', 'admin')
        )
        AND NOT EXISTS (
          SELECT 1 FROM public.user_permission_overrides uo
          WHERE uo.user_id = (SELECT auth.uid())
            AND uo.permission_key = rp.permission_key
        )
      UNION
      SELECT uo.permission_key::text
      FROM public.user_permission_overrides uo
      WHERE uo.user_id = (SELECT auth.uid())
        AND %s
        AND NOT EXISTS (
          SELECT 1 FROM public.user_roles admin_role
          WHERE admin_role.user_id = (SELECT auth.uid())
            AND admin_role.role::text IN ('superuser', 'admin')
        );
    $function$;
  $ddl$, v_catalog_column, v_role_grant_predicate, v_override_grant_predicate);
END;
$administrator_permission_consistency$;

-- Keep the legacy public facility helper semantically identical to the private
-- helper used by RLS. CREATE OR REPLACE preserves its existing execution ACL.
CREATE OR REPLACE FUNCTION public.user_has_facility_access(p_facility_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT security_internal.user_has_facility_access(p_facility_id);
$function$;

-- Explicitly retain the intended authenticated RPC boundary. The private helper
-- is available to authenticated RLS evaluation but never to anon/PUBLIC.
REVOKE ALL ON FUNCTION security_internal.current_user_has_permission(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.current_user_has_permission(text)
  TO authenticated;

REVOKE ALL ON FUNCTION security_internal.user_has_facility_access(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.user_has_facility_access(uuid)
  TO authenticated;

REVOKE ALL ON FUNCTION public.get_my_permissions()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_permissions()
  TO authenticated;

COMMENT ON FUNCTION security_internal.current_user_has_permission(text) IS
  'Effective permission helper: superuser/admin roles bypass ordinary permission overrides; ordinary users retain explicit-denial precedence.';
COMMENT ON FUNCTION security_internal.user_has_facility_access(uuid) IS
  'Facility access helper: superuser/admin roles bypass facility membership; ordinary users require active membership.';
COMMENT ON FUNCTION public.user_has_facility_access(uuid) IS
  'Public legacy facility helper delegates to the same private, role-authoritative facility-access predicate.';
COMMENT ON FUNCTION public.get_my_permissions() IS
  'Returns the full permission catalogue to superuser/admin; ordinary users receive role permissions and allowed overrides minus explicit denials.';
