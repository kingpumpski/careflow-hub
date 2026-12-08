-- Add a complete, department-scoped audit view for permission grants.
-- This is additive: the existing grant RPC contract remains unchanged.

CREATE OR REPLACE FUNCTION security_internal.get_department_permission_grant_history(
  p_department_id uuid
)
RETURNS TABLE (
  id uuid,
  authority_id uuid,
  user_id uuid,
  permission_key text,
  granted_by uuid,
  reason text,
  created_at timestamptz,
  expires_at timestamptz,
  revoked_at timestamptz,
  revoked_by uuid,
  revoke_reason text,
  status text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := (SELECT auth.uid());
  v_is_superuser boolean;
BEGIN
  IF v_actor IS NULL OR p_department_id IS NULL THEN
    RAISE EXCEPTION 'Authentication and department id are required'
      USING ERRCODE = '42501';
  END IF;

  v_is_superuser := security_internal.current_user_has_any_role(
    ARRAY['superuser'::public.app_role]
  );

  -- Both administrators and supervisors may inspect only an active department
  -- in an active facility. Supervisors must have an active facility membership
  -- and explicit active supervisor membership in this exact department.
  IF NOT EXISTS (
    SELECT 1
    FROM public.facility_departments d
    JOIN public.facilities f ON f.id = d.facility_id
    WHERE d.id = p_department_id
      AND d.active = true
      AND f.active = true
  ) THEN
    RAISE EXCEPTION 'Active department not found'
      USING ERRCODE = '42501';
  END IF;

  IF NOT v_is_superuser AND NOT EXISTS (
    SELECT 1
    FROM public.department_memberships dm
    JOIN public.facility_memberships fm
      ON fm.id = dm.facility_membership_id
     AND fm.facility_id = dm.facility_id
     AND fm.user_id = dm.user_id
    JOIN public.facility_departments d
      ON d.id = dm.department_id
     AND d.facility_id = dm.facility_id
    JOIN public.facilities f ON f.id = dm.facility_id
    WHERE dm.department_id = p_department_id
      AND dm.user_id = v_actor
      AND dm.active = true
      AND dm.is_supervisor = true
      AND fm.status = 'active'
      AND d.active = true
      AND f.active = true
  ) THEN
    RAISE EXCEPTION 'Only a system superuser or active supervisor of this department may view permission grant history'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    g.id,
    g.authority_id,
    g.user_id,
    g.permission_key,
    g.granted_by,
    g.reason,
    g.created_at,
    g.expires_at,
    g.revoked_at,
    g.revoked_by,
    g.revoke_reason,
    CASE
      WHEN g.revoked_at IS NOT NULL THEN 'revoked'
      WHEN g.expires_at <= now() THEN 'expired'
      ELSE 'active'
    END::text
  FROM public.department_permission_grants g
  WHERE g.department_id = p_department_id
  ORDER BY g.created_at DESC, g.id DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_department_permission_grant_history(
  p_department_id uuid
)
RETURNS TABLE (
  id uuid,
  authority_id uuid,
  user_id uuid,
  permission_key text,
  granted_by uuid,
  reason text,
  created_at timestamptz,
  expires_at timestamptz,
  revoked_at timestamptz,
  revoked_by uuid,
  revoke_reason text,
  status text
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT *
  FROM security_internal.get_department_permission_grant_history($1);
$function$;

REVOKE ALL ON FUNCTION
  security_internal.get_department_permission_grant_history(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
  security_internal.get_department_permission_grant_history(uuid)
  TO authenticated;

REVOKE ALL ON FUNCTION
  public.get_department_permission_grant_history(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
  public.get_department_permission_grant_history(uuid)
  TO authenticated;

COMMENT ON FUNCTION public.get_department_permission_grant_history(uuid) IS
  'Returns complete grant and revocation history only to a system superuser or active supervisor of the exact active department.';
