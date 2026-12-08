-- Department-scoped member directory.
-- Exposes only minimum profile fields through scope-checked RPCs.
-- No direct profile-table grants or membership changes are introduced.

CREATE OR REPLACE FUNCTION security_internal.get_facility_member_directory(p_facility_id uuid)
RETURNS TABLE (
  membership_id uuid,
  user_id uuid,
  full_name text,
  email text,
  membership_role text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'Authentication is required' USING ERRCODE = '42501';
  END IF;
  IF NOT security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role]) THEN
    RAISE EXCEPTION 'Only a system superuser may view the facility member directory' USING ERRCODE = '42501';
  END IF;
  IF p_facility_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.facilities f
    WHERE f.id = p_facility_id AND f.active = true
  ) THEN
    RAISE EXCEPTION 'An active facility is required';
  END IF;

  RETURN QUERY
  SELECT fm.id, fm.user_id, coalesce(nullif(trim(p.full_name), ''), p.email, fm.user_id::text),
         p.email, fm.role::text
  FROM public.facility_memberships fm
  JOIN public.profiles p ON p.id = fm.user_id
  WHERE fm.facility_id = p_facility_id AND fm.status = 'active'
  ORDER BY coalesce(nullif(trim(p.full_name), ''), p.email, fm.user_id::text), fm.user_id;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.get_department_member_directory(p_department_id uuid)
RETURNS TABLE (
  user_id uuid,
  full_name text,
  email text,
  active boolean,
  is_supervisor boolean,
  created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := (SELECT auth.uid());
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required' USING ERRCODE = '42501';
  END IF;
  IF p_department_id IS NULL OR NOT security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role])
     AND NOT EXISTS (
    SELECT 1
    FROM public.department_memberships actor_dm
    JOIN public.facility_memberships actor_fm
      ON actor_fm.id = actor_dm.facility_membership_id
     AND actor_fm.facility_id = actor_dm.facility_id
     AND actor_fm.user_id = actor_dm.user_id
    JOIN public.facility_departments d
      ON d.id = actor_dm.department_id
     AND d.facility_id = actor_dm.facility_id
    JOIN public.facilities f ON f.id = d.facility_id
    WHERE actor_dm.department_id = p_department_id
      AND actor_dm.user_id = v_actor
      AND actor_dm.active = true
      AND actor_dm.is_supervisor = true
      AND actor_fm.status = 'active'
      AND d.active = true
      AND f.active = true
  ) THEN
    RAISE EXCEPTION 'Only an active supervisor of this department may view its member directory' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT dm.user_id, coalesce(nullif(trim(p.full_name), ''), p.email, dm.user_id::text),
         p.email, dm.active AND fm.status = 'active', dm.is_supervisor, dm.created_at
  FROM public.department_memberships dm
  JOIN public.facility_memberships fm
    ON fm.id = dm.facility_membership_id
   AND fm.facility_id = dm.facility_id
   AND fm.user_id = dm.user_id
  JOIN public.profiles p ON p.id = dm.user_id
  WHERE dm.department_id = p_department_id
  ORDER BY coalesce(nullif(trim(p.full_name), ''), p.email, dm.user_id::text), dm.user_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_facility_member_directory(p_facility_id uuid)
RETURNS TABLE (
  membership_id uuid, user_id uuid, full_name text, email text, membership_role text
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$ SELECT * FROM security_internal.get_facility_member_directory($1); $$;

CREATE OR REPLACE FUNCTION public.get_department_member_directory(p_department_id uuid)
RETURNS TABLE (
  user_id uuid, full_name text, email text, active boolean,
  is_supervisor boolean, created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$ SELECT * FROM security_internal.get_department_member_directory($1); $$;

REVOKE ALL ON FUNCTION security_internal.get_facility_member_directory(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.get_department_member_directory(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_facility_member_directory(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_department_member_directory(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.get_facility_member_directory(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_department_member_directory(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_facility_member_directory(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_department_member_directory(uuid) TO authenticated;

COMMENT ON FUNCTION public.get_facility_member_directory(uuid) IS
  'System-superuser-only, active facility member directory exposing minimum profile identity fields.';
COMMENT ON FUNCTION public.get_department_member_directory(uuid) IS
  'Active supervisor-only directory for members of the exact department; no cross-department profile lookup.';
