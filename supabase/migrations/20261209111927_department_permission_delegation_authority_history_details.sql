-- Add a complete, department-scoped audit view for delegation authorities.
-- Keep the existing authority-list RPC contract unchanged for other consumers.

CREATE OR REPLACE FUNCTION security_internal.get_department_permission_delegation_authority_history(
  p_department_id uuid
)
RETURNS TABLE (
  id uuid,
  supervisor_user_id uuid,
  supervisor_membership_id uuid,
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

  -- Do not disclose historical records for inactive or foreign departments,
  -- including to a system superuser.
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
    WHERE dm.department_id = p_department_id
      AND dm.user_id = v_actor
      AND dm.active = true
      AND dm.is_supervisor = true
      AND fm.status = 'active'
  ) THEN
    RAISE EXCEPTION 'Only a system superuser or active supervisor of this department may view delegation authority history'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    a.id,
    a.supervisor_user_id,
    a.supervisor_membership_id,
    a.permission_key,
    a.granted_by,
    a.reason,
    a.created_at,
    a.expires_at,
    a.revoked_at,
    a.revoked_by,
    a.revoke_reason,
    CASE
      WHEN a.revoked_at IS NOT NULL THEN 'revoked'
      WHEN a.expires_at <= now() THEN 'expired'
      ELSE 'active'
    END::text
  FROM public.department_permission_delegation_authorities a
  WHERE a.department_id = p_department_id
    AND (v_is_superuser OR a.supervisor_user_id = v_actor)
  ORDER BY a.created_at DESC, a.id DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_department_permission_delegation_authority_history(
  p_department_id uuid
)
RETURNS TABLE (
  id uuid,
  supervisor_user_id uuid,
  supervisor_membership_id uuid,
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
  FROM security_internal.get_department_permission_delegation_authority_history($1);
$function$;

REVOKE ALL ON FUNCTION
  security_internal.get_department_permission_delegation_authority_history(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
  security_internal.get_department_permission_delegation_authority_history(uuid)
  TO authenticated;

REVOKE ALL ON FUNCTION
  public.get_department_permission_delegation_authority_history(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
  public.get_department_permission_delegation_authority_history(uuid)
  TO authenticated;

COMMENT ON FUNCTION public.get_department_permission_delegation_authority_history(uuid) IS
  'Returns complete delegation authority history only to a system superuser or the active supervisor who owns the authority in the exact active department.';
