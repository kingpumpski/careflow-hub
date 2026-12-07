-- Department-scoped permission delegation foundation.
-- Additive, fail-closed and facility-scoped. No legacy records are backfilled.
-- Department grants are exposed through scoped RPCs only; they are NOT folded
-- into the global permission resolver until a context-aware consumer is released.

CREATE TABLE public.facility_departments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id uuid NOT NULL REFERENCES public.facilities(id) ON DELETE RESTRICT,
  code text NOT NULL CHECK (code = lower(code) AND code ~ '^[a-z0-9][a-z0-9_-]{1,39}$'),
  name text NOT NULL CHECK (length(trim(name)) BETWEEN 2 AND 80),
  active boolean NOT NULL DEFAULT true,
  created_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (facility_id, code),
  UNIQUE (id, facility_id)
);

CREATE UNIQUE INDEX facility_memberships_id_facility_user_uq
  ON public.facility_memberships (id, facility_id, user_id);

CREATE TABLE public.department_memberships (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  department_id uuid NOT NULL,
  facility_id uuid NOT NULL,
  facility_membership_id uuid NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  active boolean NOT NULL DEFAULT true,
  is_supervisor boolean NOT NULL DEFAULT false,
  created_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  updated_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT department_memberships_department_scope_fk
    FOREIGN KEY (department_id, facility_id)
    REFERENCES public.facility_departments(id, facility_id) ON DELETE RESTRICT,
  CONSTRAINT department_memberships_facility_membership_fk
    FOREIGN KEY (facility_membership_id, facility_id, user_id)
    REFERENCES public.facility_memberships(id, facility_id, user_id) ON DELETE RESTRICT,
  CONSTRAINT department_memberships_inactive_supervisor_ck
    CHECK (active OR NOT is_supervisor),
  UNIQUE (department_id, user_id),
  UNIQUE (id, department_id, facility_id, user_id)
);

CREATE INDEX department_memberships_user_active_idx
  ON public.department_memberships (user_id, active, facility_id, department_id);

CREATE TABLE public.department_delegable_permissions (
  permission_key text PRIMARY KEY,
  enabled boolean NOT NULL DEFAULT false,
  configured_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  configured_at timestamptz NOT NULL DEFAULT now(),
  reason text NOT NULL CHECK (length(trim(reason)) BETWEEN 3 AND 300)
);

CREATE TABLE public.department_permission_delegation_authorities (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  department_id uuid NOT NULL,
  facility_id uuid NOT NULL,
  supervisor_membership_id uuid NOT NULL,
  supervisor_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  permission_key text NOT NULL REFERENCES public.department_delegable_permissions(permission_key) ON DELETE RESTRICT,
  granted_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  reason text NOT NULL CHECK (length(trim(reason)) BETWEEN 3 AND 300),
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  revoked_by uuid REFERENCES auth.users(id) ON DELETE RESTRICT,
  revoke_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT department_authority_department_scope_fk
    FOREIGN KEY (department_id, facility_id)
    REFERENCES public.facility_departments(id, facility_id) ON DELETE RESTRICT,
  CONSTRAINT department_authority_supervisor_membership_fk
    FOREIGN KEY (supervisor_membership_id, department_id, facility_id, supervisor_user_id)
    REFERENCES public.department_memberships(id, department_id, facility_id, user_id) ON DELETE RESTRICT,
  CONSTRAINT department_authority_expiry_ck CHECK (expires_at > created_at),
  CONSTRAINT department_authority_revocation_ck
    CHECK ((revoked_at IS NULL AND revoked_by IS NULL AND revoke_reason IS NULL)
        OR (revoked_at IS NOT NULL AND length(trim(coalesce(revoke_reason, ''))) BETWEEN 3 AND 300)),
  UNIQUE (id, department_id, facility_id, permission_key)
);

CREATE UNIQUE INDEX department_authority_one_active_scope_uq
  ON public.department_permission_delegation_authorities
    (department_id, supervisor_user_id, permission_key)
  WHERE revoked_at IS NULL;

CREATE TABLE public.department_permission_grants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  authority_id uuid NOT NULL,
  department_id uuid NOT NULL,
  facility_id uuid NOT NULL,
  recipient_membership_id uuid NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  permission_key text NOT NULL REFERENCES public.department_delegable_permissions(permission_key) ON DELETE RESTRICT,
  granted_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  reason text NOT NULL CHECK (length(trim(reason)) BETWEEN 3 AND 300),
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  revoked_at timestamptz,
  revoked_by uuid REFERENCES auth.users(id) ON DELETE RESTRICT,
  revoke_reason text,
  CONSTRAINT department_grant_authority_scope_fk
    FOREIGN KEY (authority_id, department_id, facility_id, permission_key)
    REFERENCES public.department_permission_delegation_authorities(id, department_id, facility_id, permission_key)
    ON DELETE RESTRICT,
  CONSTRAINT department_grant_department_scope_fk
    FOREIGN KEY (department_id, facility_id)
    REFERENCES public.facility_departments(id, facility_id) ON DELETE RESTRICT,
  CONSTRAINT department_grant_recipient_membership_fk
    FOREIGN KEY (recipient_membership_id, department_id, facility_id, user_id)
    REFERENCES public.department_memberships(id, department_id, facility_id, user_id) ON DELETE RESTRICT,
  CONSTRAINT department_grant_expiry_ck CHECK (expires_at > created_at),
  CONSTRAINT department_grant_revocation_ck
    CHECK ((revoked_at IS NULL AND revoked_by IS NULL AND revoke_reason IS NULL)
        OR (revoked_at IS NOT NULL AND length(trim(coalesce(revoke_reason, ''))) BETWEEN 3 AND 300)
  )
);

CREATE UNIQUE INDEX department_permission_grant_one_active_uq
  ON public.department_permission_grants (department_id, user_id, permission_key)
  WHERE revoked_at IS NULL;

CREATE INDEX department_permission_grants_user_scope_idx
  ON public.department_permission_grants (user_id, facility_id, department_id, permission_key, expires_at);

-- Bind permission references to the deployed catalog variant. Historical source
-- revisions used app_permissions.key; the live production catalog uses
-- app_permissions.permission_key. Fail rather than silently skip the FK.
DO $permission_catalog_fk$
DECLARE
  v_catalog_column text;
BEGIN
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='app_permissions' AND column_name='permission_key') THEN 'permission_key'
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='app_permissions' AND column_name='key') THEN 'key'
    ELSE NULL
  END INTO v_catalog_column;

  IF v_catalog_column IS NULL THEN
    RAISE EXCEPTION 'Unsupported app_permissions catalog: expected permission_key or key';
  END IF;

  EXECUTE format(
    'ALTER TABLE public.department_delegable_permissions ADD CONSTRAINT department_delegable_permission_catalog_fk FOREIGN KEY (permission_key) REFERENCES public.app_permissions (%I) ON DELETE RESTRICT',
    v_catalog_column
  );
END;
$permission_catalog_fk$;

ALTER TABLE public.facility_departments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.department_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.department_delegable_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.department_permission_delegation_authorities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.department_permission_grants ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.facility_departments,
  public.department_memberships,
  public.department_delegable_permissions,
  public.department_permission_delegation_authorities,
  public.department_permission_grants
FROM PUBLIC, anon, authenticated;

GRANT USAGE ON SCHEMA security_internal TO authenticated;

CREATE OR REPLACE FUNCTION security_internal.department_permission_catalog_contains(p_permission_key text)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_catalog_column text;
  v_exists boolean;
BEGIN
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='app_permissions' AND column_name='permission_key') THEN 'permission_key'
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='app_permissions' AND column_name='key') THEN 'key'
    ELSE NULL
  END INTO v_catalog_column;
  IF v_catalog_column IS NULL THEN
    RETURN false;
  END IF;
  EXECUTE format('SELECT EXISTS (SELECT 1 FROM public.app_permissions WHERE %I = $1)', v_catalog_column)
    INTO v_exists USING p_permission_key;
  RETURN coalesce(v_exists, false);
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.department_user_has_permission(
  p_user_id uuid,
  p_permission_key text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_override_column text;
  v_role_grant_predicate text;
  v_has_override boolean;
  v_override_allowed boolean;
  v_has_role_permission boolean;
BEGIN
  IF p_user_id IS NULL OR nullif(trim(p_permission_key), '') IS NULL THEN
    RETURN false;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.user_roles ur
    WHERE ur.user_id = p_user_id AND ur.role::text IN ('superuser', 'admin')
  ) THEN
    RETURN true;
  END IF;

  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='allowed') THEN 'allowed'
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='granted') THEN 'granted'
    ELSE NULL
  END INTO v_override_column;

  IF v_override_column IS NULL THEN
    RAISE EXCEPTION 'Unsupported user_permission_overrides schema';
  END IF;

  EXECUTE format(
    'SELECT EXISTS (SELECT 1 FROM public.user_permission_overrides WHERE user_id = $1 AND permission_key = $2), coalesce((SELECT %I FROM public.user_permission_overrides WHERE user_id = $1 AND permission_key = $2 LIMIT 1), false)',
    v_override_column
  )
  INTO v_has_override, v_override_allowed
  USING p_user_id, p_permission_key;

  IF v_has_override THEN
    RETURN v_override_allowed;
  END IF;

  v_role_grant_predicate := CASE
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='role_permissions' AND column_name='granted')
      THEN 'rp.granted = true'
    ELSE 'true'
  END;

  EXECUTE format(
    'SELECT EXISTS (
       SELECT 1
       FROM public.user_roles ur
       JOIN public.role_permissions rp ON rp.role::text = ur.role::text
       WHERE ur.user_id = $1 AND rp.permission_key = $2 AND %s
     )',
    v_role_grant_predicate
  )
  INTO v_has_role_permission
  USING p_user_id, p_permission_key;

  RETURN coalesce(v_has_role_permission, false);
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.department_user_has_explicit_denial(
  p_user_id uuid,
  p_permission_key text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_override_column text;
  v_denied boolean;
BEGIN
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='allowed') THEN 'allowed'
    WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='granted') THEN 'granted'
    ELSE NULL
  END INTO v_override_column;
  IF v_override_column IS NULL THEN
    RAISE EXCEPTION 'Unsupported user_permission_overrides schema';
  END IF;

  EXECUTE format(
    'SELECT EXISTS (SELECT 1 FROM public.user_permission_overrides WHERE user_id = $1 AND permission_key = $2 AND %I = false)',
    v_override_column
  )
  INTO v_denied USING p_user_id, p_permission_key;
  RETURN coalesce(v_denied, false);
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.assert_department_superuser()
RETURNS uuid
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
  IF NOT security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role]) THEN
    RAISE EXCEPTION 'Only a system superuser can administer departments and delegation authorities' USING ERRCODE = '42501';
  END IF;
  RETURN v_actor;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.write_department_audit_event(
  p_table_name text,
  p_record_id text,
  p_action text,
  p_subject_user_id uuid,
  p_department_id uuid,
  p_permission_key text,
  p_reason text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := (SELECT auth.uid());
BEGIN
  -- Authenticated RPCs always have an actor. A service-role facility suspension
  -- can reach this trigger without auth.uid(); in that case keep changed_by NULL
  -- and notify the affected subject rather than falsely attributing the action.
  INSERT INTO public.audit_logs (table_name, record_id, action, new_data, changed_by)
  VALUES (
    p_table_name,
    p_record_id,
    p_action,
    jsonb_strip_nulls(jsonb_build_object(
      'user_id', coalesce(p_subject_user_id, v_actor),
      'department_id', p_department_id,
      'permission_key', p_permission_key,
      'reason', p_reason
    )),
    v_actor
  );
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.create_facility_department(
  p_facility_id uuid,
  p_code text,
  p_name text,
  p_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := security_internal.assert_department_superuser();
  v_department_id uuid;
BEGIN
  IF p_facility_id IS NULL OR nullif(trim(p_code), '') IS NULL
     OR nullif(trim(p_name), '') IS NULL
     OR length(trim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'Facility, department code, name and a 3-300 character reason are required';
  END IF;

  PERFORM 1 FROM public.facilities f
  WHERE f.id = p_facility_id AND f.active = true
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'An active facility is required';
  END IF;

  INSERT INTO public.facility_departments (facility_id, code, name, created_by)
  VALUES (p_facility_id, lower(trim(p_code)), trim(p_name), v_actor)
  RETURNING id INTO v_department_id;

  PERFORM security_internal.write_department_audit_event(
    'facility_departments', v_department_id::text, 'create', v_actor,
    v_department_id, NULL, trim(p_reason)
  );
  RETURN v_department_id;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.set_department_member(
  p_department_id uuid,
  p_user_id uuid,
  p_active boolean,
  p_is_supervisor boolean,
  p_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := security_internal.assert_department_superuser();
  v_facility_id uuid;
  v_facility_membership_id uuid;
  v_membership_id uuid;
  v_was_supervisor boolean := false;
  v_grant record;
  v_authority record;
BEGIN
  IF p_department_id IS NULL OR p_user_id IS NULL OR p_active IS NULL
     OR (NOT p_active AND coalesce(p_is_supervisor, false))
     OR length(trim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'Department, user, valid membership state and a 3-300 character reason are required';
  END IF;

  SELECT d.facility_id INTO v_facility_id
  FROM public.facility_departments d
  WHERE d.id = p_department_id AND d.active = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active department not found';
  END IF;

  PERFORM 1 FROM public.facilities f
  WHERE f.id = v_facility_id AND f.active = true
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Facility is inactive';
  END IF;

  PERFORM 1 FROM public.facility_departments d
  WHERE d.id = p_department_id AND d.facility_id = v_facility_id AND d.active = true
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Department is inactive';
  END IF;

  SELECT fm.id INTO v_facility_membership_id
  FROM public.facility_memberships fm
  WHERE fm.facility_id = v_facility_id
    AND fm.user_id = p_user_id
    AND fm.status = 'active'
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The user must have active membership in this facility';
  END IF;

  SELECT dm.is_supervisor INTO v_was_supervisor
  FROM public.department_memberships dm
  WHERE dm.department_id = p_department_id AND dm.user_id = p_user_id
  FOR UPDATE;
  v_was_supervisor := coalesce(v_was_supervisor, false);

  INSERT INTO public.department_memberships (
    department_id, facility_id, facility_membership_id, user_id,
    active, is_supervisor, created_by, updated_by
  )
  VALUES (
    p_department_id, v_facility_id, v_facility_membership_id, p_user_id,
    p_active, coalesce(p_is_supervisor, false), v_actor, v_actor
  )
  ON CONFLICT (department_id, user_id)
  DO UPDATE SET
    facility_membership_id = EXCLUDED.facility_membership_id,
    active = EXCLUDED.active,
    is_supervisor = EXCLUDED.is_supervisor,
    updated_by = EXCLUDED.updated_by,
    updated_at = now()
  RETURNING id INTO v_membership_id;

  IF NOT p_active OR (v_was_supervisor AND NOT coalesce(p_is_supervisor, false)) THEN
    FOR v_grant IN
      SELECT g.id, g.user_id, g.department_id, g.permission_key
      FROM public.department_permission_grants g
      WHERE g.department_id = p_department_id
        AND g.revoked_at IS NULL
        AND ((NOT p_active AND g.recipient_membership_id = v_membership_id)
          OR g.authority_id IN (
            SELECT a.id FROM public.department_permission_delegation_authorities a
            WHERE a.supervisor_membership_id = v_membership_id AND a.revoked_at IS NULL
          ))
      FOR UPDATE
    LOOP
      UPDATE public.department_permission_grants
         SET revoked_at = now(), revoked_by = v_actor,
             revoke_reason = CASE WHEN NOT p_active
               THEN 'Department membership deactivated'
               ELSE 'Department supervisor designation removed' END
       WHERE id = v_grant.id;
      PERFORM security_internal.write_department_audit_event(
        'department_permission_grants', v_grant.id::text,
        CASE WHEN NOT p_active THEN 'revoke_membership_deactivated' ELSE 'revoke_supervisor_designation_removed' END,
        v_grant.user_id, v_grant.department_id, v_grant.permission_key,
        CASE WHEN NOT p_active
          THEN 'Department membership deactivated'
          ELSE 'Department supervisor designation removed' END
      );
    END LOOP;

    FOR v_authority IN
      SELECT a.id, a.supervisor_user_id, a.department_id, a.permission_key
      FROM public.department_permission_delegation_authorities a
      WHERE a.supervisor_membership_id = v_membership_id
        AND a.revoked_at IS NULL
      FOR UPDATE
    LOOP
      UPDATE public.department_permission_delegation_authorities
         SET revoked_at = now(), revoked_by = v_actor,
             revoke_reason = CASE WHEN NOT p_active
               THEN 'Department supervisor membership deactivated'
               ELSE 'Department supervisor designation removed' END
       WHERE id = v_authority.id;
      PERFORM security_internal.write_department_audit_event(
        'department_permission_delegation_authorities', v_authority.id::text,
        CASE WHEN NOT p_active THEN 'revoke_supervisor_membership_deactivated' ELSE 'revoke_supervisor_designation_removed' END,
        v_authority.supervisor_user_id, v_authority.department_id,
        v_authority.permission_key,
        CASE WHEN NOT p_active
          THEN 'Department supervisor membership deactivated'
          ELSE 'Department supervisor designation removed' END
      );
    END LOOP;
  END IF;

  PERFORM security_internal.write_department_audit_event(
    'department_memberships', v_membership_id::text,
    CASE WHEN p_active THEN 'activate_or_update' ELSE 'deactivate' END,
    p_user_id, p_department_id, NULL, trim(p_reason)
  );
  RETURN v_membership_id;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.set_department_delegable_permission(
  p_permission_key text,
  p_enabled boolean,
  p_reason text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := security_internal.assert_department_superuser();
  v_grant record;
  v_authority record;
BEGIN
  IF nullif(trim(p_permission_key), '') IS NULL OR p_enabled IS NULL
     OR length(trim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'Permission key, enabled state and a 3-300 character reason are required';
  END IF;
  IF NOT security_internal.department_permission_catalog_contains(p_permission_key) THEN
    RAISE EXCEPTION 'Unknown permission key';
  END IF;

  IF p_enabled AND (
    p_permission_key IN ('users.manage', 'settings.manage', 'audit.read', 'masterdata.write', 'ledger.write', 'payments.write')
    OR p_permission_key ~ '^(admin|system|roles|permissions|facility|users|settings|audit|department|tenant|organization|auth|identity)\.'
  ) THEN
    RAISE EXCEPTION 'This permission is protected and cannot be delegated by a department supervisor' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.department_delegable_permissions (
    permission_key, enabled, configured_by, configured_at, reason
  )
  VALUES (p_permission_key, p_enabled, v_actor, now(), trim(p_reason))
  ON CONFLICT (permission_key)
  DO UPDATE SET enabled = EXCLUDED.enabled, configured_by = EXCLUDED.configured_by,
                configured_at = now(), reason = EXCLUDED.reason;

  IF NOT p_enabled THEN
    FOR v_grant IN
      SELECT g.id, g.user_id, g.department_id, g.permission_key
      FROM public.department_permission_grants g
      WHERE g.permission_key = p_permission_key AND g.revoked_at IS NULL
      FOR UPDATE
    LOOP
      UPDATE public.department_permission_grants
         SET revoked_at = now(), revoked_by = v_actor,
             revoke_reason = 'Permission delegation disabled by system administrator'
       WHERE id = v_grant.id;
      PERFORM security_internal.write_department_audit_event(
        'department_permission_grants', v_grant.id::text, 'revoke_delegation_disabled',
        v_grant.user_id, v_grant.department_id, v_grant.permission_key, trim(p_reason)
      );
    END LOOP;

    FOR v_authority IN
      SELECT a.id, a.supervisor_user_id, a.department_id, a.permission_key
      FROM public.department_permission_delegation_authorities a
      WHERE a.permission_key = p_permission_key AND a.revoked_at IS NULL
      FOR UPDATE
    LOOP
      UPDATE public.department_permission_delegation_authorities
         SET revoked_at = now(), revoked_by = v_actor,
             revoke_reason = 'Permission delegation disabled by system administrator'
       WHERE id = v_authority.id;
      PERFORM security_internal.write_department_audit_event(
        'department_permission_delegation_authorities', v_authority.id::text,
        'revoke_permission_disabled', v_authority.supervisor_user_id,
        v_authority.department_id, v_authority.permission_key,
        'Permission delegation disabled by system administrator'
      );
    END LOOP;
  END IF;

  PERFORM security_internal.write_department_audit_event(
    'department_delegable_permissions', p_permission_key,
    CASE WHEN p_enabled THEN 'enable' ELSE 'disable' END,
    v_actor, NULL, p_permission_key, trim(p_reason)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.set_department_permission_delegation_authority(
  p_department_id uuid,
  p_supervisor_user_id uuid,
  p_permission_key text,
  p_expires_at timestamptz,
  p_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := security_internal.assert_department_superuser();
  v_facility_id uuid;
  v_membership_id uuid;
  v_authority_id uuid;
  v_old record;
  v_old_grant record;
BEGIN
  IF p_department_id IS NULL OR p_supervisor_user_id IS NULL
     OR nullif(trim(p_permission_key), '') IS NULL
     OR p_expires_at IS NULL OR p_expires_at <= now()
     OR p_expires_at > now() + interval '365 days'
     OR length(trim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'A valid department, supervisor, permission, expiry (within 365 days) and reason are required';
  END IF;

  SELECT d.facility_id INTO v_facility_id
  FROM public.facility_departments d
  WHERE d.id = p_department_id AND d.active = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active department not found';
  END IF;

  PERFORM 1 FROM public.facilities f
  WHERE f.id = v_facility_id AND f.active = true
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Facility is inactive';
  END IF;

  SELECT dm.id INTO v_membership_id
  FROM public.department_memberships dm
  JOIN public.facility_memberships fm
    ON fm.id = dm.facility_membership_id
   AND fm.facility_id = dm.facility_id
   AND fm.user_id = dm.user_id
  WHERE dm.department_id = p_department_id
    AND dm.user_id = p_supervisor_user_id
    AND dm.active = true
    AND dm.is_supervisor = true
    AND fm.status = 'active'
  FOR UPDATE OF dm, fm;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The designated supervisor must have active membership in this department and facility';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.department_delegable_permissions dp
    WHERE dp.permission_key = p_permission_key AND dp.enabled = true
  ) THEN
    RAISE EXCEPTION 'Permission is not enabled for department delegation';
  END IF;
  IF NOT security_internal.department_user_has_permission(p_supervisor_user_id, p_permission_key) THEN
    RAISE EXCEPTION 'The supervisor must currently hold the permission they are authorized to delegate' USING ERRCODE = '42501';
  END IF;

  FOR v_old IN
    SELECT a.id
    FROM public.department_permission_delegation_authorities a
    WHERE a.department_id = p_department_id
      AND a.supervisor_user_id = p_supervisor_user_id
      AND a.permission_key = p_permission_key
      AND a.revoked_at IS NULL
    FOR UPDATE
  LOOP
    FOR v_old_grant IN
      SELECT g.id, g.user_id, g.department_id, g.permission_key
      FROM public.department_permission_grants g
      WHERE g.authority_id = v_old.id AND g.revoked_at IS NULL
      FOR UPDATE
    LOOP
      UPDATE public.department_permission_grants
         SET revoked_at = now(), revoked_by = v_actor,
             revoke_reason = 'Delegation authority replaced by system administrator'
       WHERE id = v_old_grant.id;
      PERFORM security_internal.write_department_audit_event(
        'department_permission_grants', v_old_grant.id::text,
        'revoke_authority_replaced', v_old_grant.user_id,
        v_old_grant.department_id, v_old_grant.permission_key,
        'Delegation authority replaced by system administrator'
      );
    END LOOP;
    UPDATE public.department_permission_delegation_authorities
       SET revoked_at = now(), revoked_by = v_actor,
           revoke_reason = 'Replaced by system administrator'
     WHERE id = v_old.id;
    PERFORM security_internal.write_department_audit_event(
      'department_permission_delegation_authorities', v_old.id::text,
      'revoke_replaced', p_supervisor_user_id, p_department_id,
      p_permission_key, 'Replaced by system administrator'
    );
  END LOOP;

  INSERT INTO public.department_permission_delegation_authorities (
    department_id, facility_id, supervisor_membership_id, supervisor_user_id,
    permission_key, granted_by, reason, expires_at
  )
  VALUES (
    p_department_id, v_facility_id, v_membership_id, p_supervisor_user_id,
    p_permission_key, v_actor, trim(p_reason), p_expires_at
  )
  RETURNING id INTO v_authority_id;

  PERFORM security_internal.write_department_audit_event(
    'department_permission_delegation_authorities', v_authority_id::text, 'grant_authority',
    p_supervisor_user_id, p_department_id, p_permission_key, trim(p_reason)
  );
  RETURN v_authority_id;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.revoke_department_permission_delegation_authority(
  p_authority_id uuid,
  p_reason text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := security_internal.assert_department_superuser();
  v_authority public.department_permission_delegation_authorities%ROWTYPE;
  v_grant record;
BEGIN
  IF p_authority_id IS NULL OR length(trim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'Authority id and a 3-300 character reason are required';
  END IF;

  SELECT * INTO v_authority
  FROM public.department_permission_delegation_authorities
  WHERE id = p_authority_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Delegation authority not found';
  END IF;
  IF v_authority.revoked_at IS NOT NULL THEN
    RETURN true;
  END IF;

  FOR v_grant IN
    SELECT g.id, g.user_id, g.department_id, g.permission_key
    FROM public.department_permission_grants g
    WHERE g.authority_id = p_authority_id AND g.revoked_at IS NULL
    FOR UPDATE
  LOOP
    UPDATE public.department_permission_grants
       SET revoked_at = now(), revoked_by = v_actor, revoke_reason = trim(p_reason)
     WHERE id = v_grant.id;
    PERFORM security_internal.write_department_audit_event(
      'department_permission_grants', v_grant.id::text, 'revoke_authority',
      v_grant.user_id, v_grant.department_id, v_grant.permission_key, trim(p_reason)
    );
  END LOOP;

  UPDATE public.department_permission_delegation_authorities
     SET revoked_at = now(), revoked_by = v_actor, revoke_reason = trim(p_reason)
   WHERE id = p_authority_id;

  PERFORM security_internal.write_department_audit_event(
    'department_permission_delegation_authorities', p_authority_id::text, 'revoke_authority',
    v_authority.supervisor_user_id, v_authority.department_id,
    v_authority.permission_key, trim(p_reason)
  );
  RETURN true;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.grant_department_permission(
  p_department_id uuid,
  p_recipient_user_id uuid,
  p_permission_key text,
  p_expires_at timestamptz,
  p_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := (SELECT auth.uid());
  v_facility_id uuid;
  v_supervisor_membership_id uuid;
  v_recipient_membership_id uuid;
  v_authority public.department_permission_delegation_authorities%ROWTYPE;
  v_grant_id uuid;
  v_old record;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required' USING ERRCODE = '42501';
  END IF;
  IF p_department_id IS NULL OR p_recipient_user_id IS NULL
     OR p_recipient_user_id = v_actor
     OR nullif(trim(p_permission_key), '') IS NULL
     OR p_expires_at IS NULL OR p_expires_at <= now()
     OR p_expires_at > now() + interval '90 days'
     OR length(trim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'A different recipient, valid permission, expiry (within 90 days) and reason are required';
  END IF;

  SELECT d.facility_id INTO v_facility_id
  FROM public.facility_departments d
  WHERE d.id = p_department_id AND d.active = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active department not found';
  END IF;

  PERFORM 1 FROM public.facilities f
  WHERE f.id = v_facility_id AND f.active = true
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Facility is inactive';
  END IF;

  SELECT dm.id INTO v_supervisor_membership_id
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
  FOR UPDATE OF dm, fm;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Only an active designated supervisor of this department may grant permissions' USING ERRCODE = '42501';
  END IF;

  SELECT dm.id INTO v_recipient_membership_id
  FROM public.department_memberships dm
  JOIN public.facility_memberships fm
    ON fm.id = dm.facility_membership_id
   AND fm.facility_id = dm.facility_id
   AND fm.user_id = dm.user_id
  WHERE dm.department_id = p_department_id
    AND dm.user_id = p_recipient_user_id
    AND dm.active = true
    AND fm.status = 'active'
  FOR UPDATE OF dm, fm;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The recipient must be an active member of the same department and facility';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.user_roles ur
    WHERE ur.user_id = p_recipient_user_id AND ur.role::text IN ('superuser', 'admin')
  ) THEN
    RAISE EXCEPTION 'Department delegation cannot assign permissions to system administrators' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_authority
  FROM public.department_permission_delegation_authorities a
  WHERE a.department_id = p_department_id
    AND a.facility_id = v_facility_id
    AND a.supervisor_membership_id = v_supervisor_membership_id
    AND a.supervisor_user_id = v_actor
    AND a.permission_key = p_permission_key
    AND a.revoked_at IS NULL
    AND a.expires_at > now()
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'No active permission-specific delegation authority exists for this supervisor' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.department_delegable_permissions dp
    WHERE dp.permission_key = p_permission_key AND dp.enabled = true
  ) OR NOT security_internal.department_user_has_permission(v_actor, p_permission_key) THEN
    RAISE EXCEPTION 'The permission is no longer delegable or the supervisor no longer holds it' USING ERRCODE = '42501';
  END IF;

  IF p_expires_at > v_authority.expires_at THEN
    RAISE EXCEPTION 'A delegated grant cannot outlive its delegation authority';
  END IF;
  IF security_internal.department_user_has_explicit_denial(p_recipient_user_id, p_permission_key) THEN
    RAISE EXCEPTION 'An explicit global permission denial cannot be overridden by department delegation' USING ERRCODE = '42501';
  END IF;

  FOR v_old IN
    SELECT g.id, g.user_id
    FROM public.department_permission_grants g
    WHERE g.department_id = p_department_id
      AND g.user_id = p_recipient_user_id
      AND g.permission_key = p_permission_key
      AND g.revoked_at IS NULL
      AND g.expires_at <= now()
    FOR UPDATE
  LOOP
    UPDATE public.department_permission_grants
       SET revoked_at = now(), revoked_by = v_actor,
           revoke_reason = 'Expired grant closed before renewal'
     WHERE id = v_old.id;
    PERFORM security_internal.write_department_audit_event(
      'department_permission_grants', v_old.id::text, 'expire',
      v_old.user_id, p_department_id, p_permission_key, 'Expired grant closed before renewal'
    );
  END LOOP;

  INSERT INTO public.department_permission_grants (
    authority_id, department_id, facility_id, recipient_membership_id,
    user_id, permission_key, granted_by, reason, expires_at
  )
  VALUES (
    v_authority.id, p_department_id, v_facility_id, v_recipient_membership_id,
    p_recipient_user_id, p_permission_key, v_actor, trim(p_reason), p_expires_at
  )
  RETURNING id INTO v_grant_id;

  PERFORM security_internal.write_department_audit_event(
    'department_permission_grants', v_grant_id::text, 'grant',
    p_recipient_user_id, p_department_id, p_permission_key, trim(p_reason)
  );
  RETURN v_grant_id;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.revoke_department_permission_grant(
  p_grant_id uuid,
  p_reason text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := (SELECT auth.uid());
  v_grant public.department_permission_grants%ROWTYPE;
  v_is_superuser boolean;
BEGIN
  IF v_actor IS NULL THEN
    RAISE EXCEPTION 'Authentication is required' USING ERRCODE = '42501';
  END IF;
  IF p_grant_id IS NULL OR length(trim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'Grant id and a 3-300 character reason are required';
  END IF;

  SELECT * INTO v_grant
  FROM public.department_permission_grants
  WHERE id = p_grant_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Department permission grant not found';
  END IF;
  IF v_grant.revoked_at IS NOT NULL THEN
    RETURN true;
  END IF;

  v_is_superuser := security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role]);
  IF NOT v_is_superuser AND NOT EXISTS (
    SELECT 1
    FROM public.department_memberships dm
    JOIN public.facility_memberships fm
      ON fm.id = dm.facility_membership_id
     AND fm.facility_id = dm.facility_id
     AND fm.user_id = dm.user_id
    WHERE dm.department_id = v_grant.department_id
      AND dm.user_id = v_actor
      AND dm.active = true
      AND dm.is_supervisor = true
      AND fm.status = 'active'
  ) THEN
    RAISE EXCEPTION 'Only a system superuser or active supervisor of this department may revoke the grant' USING ERRCODE = '42501';
  END IF;

  UPDATE public.department_permission_grants
     SET revoked_at = now(), revoked_by = v_actor, revoke_reason = trim(p_reason)
   WHERE id = p_grant_id;

  PERFORM security_internal.write_department_audit_event(
    'department_permission_grants', p_grant_id::text, 'revoke',
    v_grant.user_id, v_grant.department_id, v_grant.permission_key, trim(p_reason)
  );
  RETURN true;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.has_department_permission(
  p_user_id uuid,
  p_facility_id uuid,
  p_department_id uuid,
  p_permission_key text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT
    p_user_id = (SELECT auth.uid())
    AND p_user_id IS NOT NULL
    AND p_facility_id IS NOT NULL
    AND p_department_id IS NOT NULL
    AND p_permission_key IS NOT NULL
    AND NOT security_internal.department_user_has_explicit_denial(p_user_id, p_permission_key)
    AND EXISTS (
      SELECT 1
      FROM public.department_permission_grants g
      JOIN public.department_permission_delegation_authorities a
        ON a.id = g.authority_id
       AND a.department_id = g.department_id
       AND a.facility_id = g.facility_id
       AND a.permission_key = g.permission_key
      JOIN public.department_delegable_permissions dp
        ON dp.permission_key = g.permission_key AND dp.enabled = true
      JOIN public.department_memberships recipient
        ON recipient.id = g.recipient_membership_id
       AND recipient.department_id = g.department_id
       AND recipient.facility_id = g.facility_id
       AND recipient.user_id = g.user_id
       AND recipient.active = true
      JOIN public.facility_memberships recipient_facility
        ON recipient_facility.id = recipient.facility_membership_id
       AND recipient_facility.facility_id = recipient.facility_id
       AND recipient_facility.user_id = recipient.user_id
       AND recipient_facility.status = 'active'
      JOIN public.department_memberships supervisor
        ON supervisor.id = a.supervisor_membership_id
       AND supervisor.department_id = a.department_id
       AND supervisor.facility_id = a.facility_id
       AND supervisor.user_id = a.supervisor_user_id
       AND supervisor.active = true
       AND supervisor.is_supervisor = true
      JOIN public.facility_memberships supervisor_facility
        ON supervisor_facility.id = supervisor.facility_membership_id
       AND supervisor_facility.facility_id = supervisor.facility_id
       AND supervisor_facility.user_id = supervisor.user_id
       AND supervisor_facility.status = 'active'
      JOIN public.facility_departments d
        ON d.id = g.department_id
       AND d.facility_id = g.facility_id
       AND d.active = true
      JOIN public.facilities f
        ON f.id = g.facility_id AND f.active = true
      WHERE g.user_id = p_user_id
        AND NOT EXISTS (
          SELECT 1 FROM public.user_roles recipient_roles
          WHERE recipient_roles.user_id = p_user_id
            AND recipient_roles.role::text IN ('superuser', 'admin')
        )
        AND g.facility_id = p_facility_id
        AND g.department_id = p_department_id
        AND g.permission_key = p_permission_key
        AND g.revoked_at IS NULL
        AND g.expires_at > now()
        AND a.revoked_at IS NULL
        AND a.expires_at > now()
        AND security_internal.department_user_has_permission(a.supervisor_user_id, a.permission_key)
    );
$function$;

CREATE OR REPLACE FUNCTION security_internal.get_my_department_memberships()
RETURNS TABLE (
  facility_id uuid,
  facility_name text,
  department_id uuid,
  department_code text,
  department_name text,
  is_supervisor boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT d.facility_id, f.name, d.id, d.code, d.name, dm.is_supervisor
  FROM public.department_memberships dm
  JOIN public.facility_departments d ON d.id = dm.department_id AND d.facility_id = dm.facility_id
  JOIN public.facilities f ON f.id = d.facility_id
  JOIN public.facility_memberships fm
    ON fm.id = dm.facility_membership_id
   AND fm.facility_id = dm.facility_id
   AND fm.user_id = dm.user_id
  WHERE dm.user_id = (SELECT auth.uid())
    AND dm.active = true
    AND d.active = true
    AND f.active = true
    AND fm.status = 'active'
  ORDER BY f.name, d.name;
$function$;

CREATE OR REPLACE FUNCTION security_internal.get_my_department_permissions()
RETURNS TABLE (
  facility_id uuid,
  department_id uuid,
  permission_key text,
  expires_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT g.facility_id, g.department_id, g.permission_key, g.expires_at
  FROM public.department_permission_grants g
  WHERE g.user_id = (SELECT auth.uid())
    AND security_internal.has_department_permission(
      g.user_id, g.facility_id, g.department_id, g.permission_key
    )
  ORDER BY g.expires_at, g.permission_key;
$function$;

CREATE OR REPLACE FUNCTION security_internal.get_department_members(p_department_id uuid)
RETURNS TABLE (user_id uuid, active boolean, is_supervisor boolean, created_at timestamptz)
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
  IF NOT security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role])
     AND NOT EXISTS (
       SELECT 1 FROM public.department_memberships dm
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
    RAISE EXCEPTION 'Only a system superuser or active department supervisor may view department membership' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT dm.user_id, dm.active, dm.is_supervisor, dm.created_at
  FROM public.department_memberships dm
  WHERE dm.department_id = p_department_id
  ORDER BY dm.created_at, dm.user_id;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.get_department_permission_grants(p_department_id uuid)
RETURNS TABLE (
  id uuid,
  user_id uuid,
  permission_key text,
  granted_by uuid,
  created_at timestamptz,
  expires_at timestamptz,
  revoked_at timestamptz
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
  IF NOT security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role])
     AND NOT EXISTS (
       SELECT 1 FROM public.department_memberships dm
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
    RAISE EXCEPTION 'Only a system superuser or active department supervisor may view department permission grants' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT g.id, g.user_id, g.permission_key, g.granted_by,
         g.created_at, g.expires_at, g.revoked_at
  FROM public.department_permission_grants g
  WHERE g.department_id = p_department_id
  ORDER BY g.created_at DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.set_facility_department_active(
  p_department_id uuid,
  p_active boolean,
  p_reason text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor uuid := security_internal.assert_department_superuser();
  v_facility_id uuid;
  v_department public.facility_departments%ROWTYPE;
  v_grant record;
  v_authority record;
  v_membership record;
BEGIN
  IF p_department_id IS NULL OR p_active IS NULL
     OR length(trim(coalesce(p_reason, ''))) NOT BETWEEN 3 AND 300 THEN
    RAISE EXCEPTION 'Department, active state and a 3-300 character reason are required';
  END IF;

  SELECT d.facility_id INTO v_facility_id
  FROM public.facility_departments d
  WHERE d.id = p_department_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Department not found';
  END IF;

  PERFORM 1 FROM public.facilities f
  WHERE f.id = v_facility_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Facility not found';
  END IF;

  SELECT * INTO v_department
  FROM public.facility_departments d
  WHERE d.id = p_department_id AND d.facility_id = v_facility_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Department not found';
  END IF;

  IF p_active AND NOT EXISTS (
    SELECT 1 FROM public.facilities f
    WHERE f.id = v_facility_id AND f.active = true
  ) THEN
    RAISE EXCEPTION 'An inactive facility cannot have an active department';
  END IF;

  IF v_department.active = p_active THEN
    RETURN true;
  END IF;

  IF NOT p_active THEN
    FOR v_grant IN
      SELECT g.id, g.user_id, g.department_id, g.permission_key
      FROM public.department_permission_grants g
      WHERE g.department_id = p_department_id AND g.revoked_at IS NULL
      FOR UPDATE
    LOOP
      UPDATE public.department_permission_grants
         SET revoked_at = now(), revoked_by = v_actor,
             revoke_reason = 'Department deactivated'
       WHERE id = v_grant.id;
      PERFORM security_internal.write_department_audit_event(
        'department_permission_grants', v_grant.id::text, 'revoke_department_deactivated',
        v_grant.user_id, v_grant.department_id, v_grant.permission_key,
        'Department deactivated'
      );
    END LOOP;

    FOR v_authority IN
      SELECT a.id, a.supervisor_user_id, a.department_id, a.permission_key
      FROM public.department_permission_delegation_authorities a
      WHERE a.department_id = p_department_id AND a.revoked_at IS NULL
      FOR UPDATE
    LOOP
      UPDATE public.department_permission_delegation_authorities
         SET revoked_at = now(), revoked_by = v_actor,
             revoke_reason = 'Department deactivated'
       WHERE id = v_authority.id;
      PERFORM security_internal.write_department_audit_event(
        'department_permission_delegation_authorities', v_authority.id::text,
        'revoke_department_deactivated', v_authority.supervisor_user_id,
        v_authority.department_id, v_authority.permission_key,
        'Department deactivated'
      );
    END LOOP;

    FOR v_membership IN
      SELECT dm.id, dm.user_id, dm.department_id
      FROM public.department_memberships dm
      WHERE dm.department_id = p_department_id AND dm.active = true
      FOR UPDATE
    LOOP
      UPDATE public.department_memberships
         SET active = false, is_supervisor = false,
             updated_by = v_actor, updated_at = now()
       WHERE id = v_membership.id;
      PERFORM security_internal.write_department_audit_event(
        'department_memberships', v_membership.id::text,
        'deactivate_department', v_membership.user_id,
        v_membership.department_id, NULL, 'Department deactivated'
      );
    END LOOP;
  END IF;

  UPDATE public.facility_departments
     SET active = p_active, updated_at = now()
   WHERE id = p_department_id;

  PERFORM security_internal.write_department_audit_event(
    'facility_departments', p_department_id::text,
    CASE WHEN p_active THEN 'activate' ELSE 'deactivate' END,
    v_actor, p_department_id, NULL, trim(p_reason)
  );
  RETURN true;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.get_facility_departments(p_facility_id uuid)
RETURNS TABLE (
  id uuid,
  facility_id uuid,
  code text,
  name text,
  active boolean,
  created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.assert_department_superuser();
  IF p_facility_id IS NULL THEN
    RAISE EXCEPTION 'Facility id is required';
  END IF;

  RETURN QUERY
  SELECT d.id, d.facility_id, d.code, d.name, d.active, d.created_at
  FROM public.facility_departments d
  WHERE d.facility_id = p_facility_id
  ORDER BY d.name, d.code;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.get_department_delegable_permissions()
RETURNS TABLE (
  permission_key text,
  enabled boolean,
  configured_by uuid,
  configured_at timestamptz,
  reason text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.assert_department_superuser();
  RETURN QUERY
  SELECT dp.permission_key, dp.enabled, dp.configured_by, dp.configured_at, dp.reason
  FROM public.department_delegable_permissions dp
  ORDER BY dp.permission_key;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.get_department_permission_delegation_authorities(
  p_department_id uuid
)
RETURNS TABLE (
  id uuid,
  supervisor_user_id uuid,
  permission_key text,
  granted_by uuid,
  reason text,
  created_at timestamptz,
  expires_at timestamptz,
  revoked_at timestamptz,
  revoke_reason text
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
    RAISE EXCEPTION 'Authentication and department id are required' USING ERRCODE = '42501';
  END IF;

  v_is_superuser := security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role]);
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
     AND d.active = true
    JOIN public.facilities f
      ON f.id = dm.facility_id AND f.active = true
    WHERE dm.department_id = p_department_id
      AND dm.user_id = v_actor
      AND dm.active = true
      AND dm.is_supervisor = true
      AND fm.status = 'active'
  ) THEN
    RAISE EXCEPTION 'Only a system superuser or active supervisor of this department may view delegation authorities' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT a.id, a.supervisor_user_id, a.permission_key, a.granted_by,
         a.reason, a.created_at, a.expires_at, a.revoked_at, a.revoke_reason
  FROM public.department_permission_delegation_authorities a
  WHERE a.department_id = p_department_id
    AND (v_is_superuser OR a.supervisor_user_id = v_actor)
  ORDER BY a.created_at DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.sync_department_membership_on_facility_suspension()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_membership record;
  v_grant record;
  v_authority record;
  v_actor uuid := (SELECT auth.uid());
BEGIN
  IF OLD.status = 'active' AND NEW.status <> 'active' THEN
    FOR v_membership IN
      SELECT dm.id, dm.user_id, dm.department_id
      FROM public.department_memberships dm
      WHERE dm.facility_membership_id = NEW.id
        AND dm.active = true
      FOR UPDATE
    LOOP
      FOR v_grant IN
        SELECT g.id, g.user_id, g.department_id, g.permission_key
        FROM public.department_permission_grants g
        WHERE g.revoked_at IS NULL
          AND (
            g.recipient_membership_id = v_membership.id
            OR g.authority_id IN (
              SELECT a.id
              FROM public.department_permission_delegation_authorities a
              WHERE a.supervisor_membership_id = v_membership.id
                AND a.revoked_at IS NULL
            )
          )
        FOR UPDATE
      LOOP
        UPDATE public.department_permission_grants
           SET revoked_at = now(),
               revoked_by = v_actor,
               revoke_reason = 'Facility membership deactivated'
         WHERE id = v_grant.id;
        PERFORM security_internal.write_department_audit_event(
          'department_permission_grants', v_grant.id::text, 'revoke_facility_membership',
          v_grant.user_id, v_grant.department_id, v_grant.permission_key,
          'Facility membership deactivated'
        );
      END LOOP;

      FOR v_authority IN
        SELECT a.id, a.supervisor_user_id, a.department_id, a.permission_key
        FROM public.department_permission_delegation_authorities a
        WHERE a.supervisor_membership_id = v_membership.id
          AND a.revoked_at IS NULL
        FOR UPDATE
      LOOP
        UPDATE public.department_permission_delegation_authorities
           SET revoked_at = now(), revoked_by = v_actor,
               revoke_reason = 'Facility membership deactivated'
         WHERE id = v_authority.id;
        PERFORM security_internal.write_department_audit_event(
          'department_permission_delegation_authorities', v_authority.id::text,
          'revoke_facility_membership', v_authority.supervisor_user_id,
          v_authority.department_id, v_authority.permission_key,
          'Facility membership deactivated'
        );
      END LOOP;

      UPDATE public.department_memberships
         SET active = false, is_supervisor = false,
             updated_by = v_actor, updated_at = now()
       WHERE id = v_membership.id;

      PERFORM security_internal.write_department_audit_event(
        'department_memberships', v_membership.id::text, 'deactivate_facility_membership',
        v_membership.user_id, v_membership.department_id, NULL,
        'Facility membership deactivated'
      );
    END LOOP;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS sync_department_membership_on_facility_suspension ON public.facility_memberships;
CREATE TRIGGER sync_department_membership_on_facility_suspension
AFTER UPDATE OF status ON public.facility_memberships
FOR EACH ROW
EXECUTE FUNCTION security_internal.sync_department_membership_on_facility_suspension();

-- Public RPC wrappers are SECURITY INVOKER. Privileged logic stays in the
-- non-exposed security_internal schema and verifies auth.uid() on every call.
CREATE OR REPLACE FUNCTION public.set_facility_department_active(
  p_department_id uuid, p_active boolean, p_reason text
)
RETURNS boolean LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $wrapper$ SELECT security_internal.set_facility_department_active($1, $2, $3); $wrapper$;

CREATE OR REPLACE FUNCTION public.get_facility_departments(p_facility_id uuid)
RETURNS TABLE (
  id uuid, facility_id uuid, code text, name text, active boolean, created_at timestamptz
)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $wrapper$ SELECT * FROM security_internal.get_facility_departments($1); $wrapper$;

CREATE OR REPLACE FUNCTION public.get_department_delegable_permissions()
RETURNS TABLE (
  permission_key text, enabled boolean, configured_by uuid, configured_at timestamptz, reason text
)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $wrapper$ SELECT * FROM security_internal.get_department_delegable_permissions(); $wrapper$;

CREATE OR REPLACE FUNCTION public.get_department_permission_delegation_authorities(p_department_id uuid)
RETURNS TABLE (
  id uuid, supervisor_user_id uuid, permission_key text, granted_by uuid, reason text,
  created_at timestamptz, expires_at timestamptz, revoked_at timestamptz, revoke_reason text
)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $wrapper$ SELECT * FROM security_internal.get_department_permission_delegation_authorities($1); $wrapper$;

CREATE OR REPLACE FUNCTION public.create_facility_department(
  p_facility_id uuid, p_code text, p_name text, p_reason text
)
RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $$ SELECT security_internal.create_facility_department($1, $2, $3, $4); $$;

CREATE OR REPLACE FUNCTION public.set_department_member(
  p_department_id uuid, p_user_id uuid, p_active boolean,
  p_is_supervisor boolean, p_reason text
)
RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $$ SELECT security_internal.set_department_member($1, $2, $3, $4, $5); $$;

CREATE OR REPLACE FUNCTION public.set_department_delegable_permission(
  p_permission_key text, p_enabled boolean, p_reason text
)
RETURNS void LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $$ SELECT security_internal.set_department_delegable_permission($1, $2, $3); $$;

CREATE OR REPLACE FUNCTION public.set_department_permission_delegation_authority(
  p_department_id uuid, p_supervisor_user_id uuid, p_permission_key text,
  p_expires_at timestamptz, p_reason text
)
RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $$ SELECT security_internal.set_department_permission_delegation_authority($1, $2, $3, $4, $5); $$;

CREATE OR REPLACE FUNCTION public.revoke_department_permission_delegation_authority(
  p_authority_id uuid, p_reason text
)
RETURNS boolean LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $$ SELECT security_internal.revoke_department_permission_delegation_authority($1, $2); $$;

CREATE OR REPLACE FUNCTION public.grant_department_permission(
  p_department_id uuid, p_recipient_user_id uuid, p_permission_key text,
  p_expires_at timestamptz, p_reason text
)
RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $$ SELECT security_internal.grant_department_permission($1, $2, $3, $4, $5); $$;

CREATE OR REPLACE FUNCTION public.revoke_department_permission_grant(
  p_grant_id uuid, p_reason text
)
RETURNS boolean LANGUAGE sql SECURITY INVOKER SET search_path = ''
AS $$ SELECT security_internal.revoke_department_permission_grant($1, $2); $$;

CREATE OR REPLACE FUNCTION public.get_my_department_memberships()
RETURNS TABLE (
  facility_id uuid, facility_name text, department_id uuid,
  department_code text, department_name text, is_supervisor boolean
)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $$ SELECT * FROM security_internal.get_my_department_memberships(); $$;

CREATE OR REPLACE FUNCTION public.get_my_department_permissions()
RETURNS TABLE (
  facility_id uuid, department_id uuid, permission_key text, expires_at timestamptz
)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $$ SELECT * FROM security_internal.get_my_department_permissions(); $$;

CREATE OR REPLACE FUNCTION public.get_department_members(p_department_id uuid)
RETURNS TABLE (user_id uuid, active boolean, is_supervisor boolean, created_at timestamptz)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $$ SELECT * FROM security_internal.get_department_members($1); $$;

CREATE OR REPLACE FUNCTION public.get_department_permission_grants(p_department_id uuid)
RETURNS TABLE (
  id uuid, user_id uuid, permission_key text, granted_by uuid,
  created_at timestamptz, expires_at timestamptz, revoked_at timestamptz
)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $$ SELECT * FROM security_internal.get_department_permission_grants($1); $$;

-- The RPC wrappers are the only client entry points. Internal helpers required
-- by those wrappers are executable by authenticated callers but remain in a
-- non-exposed schema; all helpers enforce their own authorization.
REVOKE ALL ON FUNCTION security_internal.department_permission_catalog_contains(text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.department_user_has_permission(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.department_user_has_explicit_denial(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.assert_department_superuser() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.write_department_audit_event(text, text, text, uuid, uuid, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.has_department_permission(uuid, uuid, uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION security_internal.sync_department_membership_on_facility_suspension() FROM PUBLIC, anon, authenticated;

-- PostgreSQL grants EXECUTE on new functions to PUBLIC by default. Revoke
-- those defaults explicitly before granting only the authenticated RPC callers.
REVOKE ALL ON FUNCTION security_internal.create_facility_department(uuid, text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_department_member(uuid, uuid, boolean, boolean, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_department_delegable_permission(text, boolean, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_department_permission_delegation_authority(uuid, uuid, text, timestamptz, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.revoke_department_permission_delegation_authority(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.grant_department_permission(uuid, uuid, text, timestamptz, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.revoke_department_permission_grant(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.get_my_department_memberships() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.get_my_department_permissions() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.get_department_members(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.get_department_permission_grants(uuid) FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION security_internal.set_facility_department_active(uuid, boolean, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.get_facility_departments(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.get_department_delegable_permissions() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.get_department_permission_delegation_authorities(uuid) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION security_internal.set_facility_department_active(uuid, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_facility_departments(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_department_delegable_permissions() TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_department_permission_delegation_authorities(uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION security_internal.create_facility_department(uuid, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.set_department_member(uuid, uuid, boolean, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.set_department_delegable_permission(text, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.set_department_permission_delegation_authority(uuid, uuid, text, timestamptz, text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.revoke_department_permission_delegation_authority(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.grant_department_permission(uuid, uuid, text, timestamptz, text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.revoke_department_permission_grant(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_my_department_memberships() TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_my_department_permissions() TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_department_members(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.get_department_permission_grants(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.has_department_permission(uuid, uuid, uuid, text) TO authenticated;

REVOKE ALL ON FUNCTION public.set_facility_department_active(uuid, boolean, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_facility_departments(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_department_delegable_permissions() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_department_permission_delegation_authorities(uuid) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.set_facility_department_active(uuid, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_facility_departments(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_department_delegable_permissions() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_department_permission_delegation_authorities(uuid) TO authenticated;

REVOKE ALL ON FUNCTION public.create_facility_department(uuid, text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.set_department_member(uuid, uuid, boolean, boolean, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.set_department_delegable_permission(text, boolean, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.set_department_permission_delegation_authority(uuid, uuid, text, timestamptz, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.revoke_department_permission_delegation_authority(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.grant_department_permission(uuid, uuid, text, timestamptz, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.revoke_department_permission_grant(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_my_department_memberships() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_my_department_permissions() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_department_members(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_department_permission_grants(uuid) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.create_facility_department(uuid, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_department_member(uuid, uuid, boolean, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_department_delegable_permission(text, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_department_permission_delegation_authority(uuid, uuid, text, timestamptz, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.revoke_department_permission_delegation_authority(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.grant_department_permission(uuid, uuid, text, timestamptz, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.revoke_department_permission_grant(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_department_memberships() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_department_permissions() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_department_members(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_department_permission_grants(uuid) TO authenticated;

COMMENT ON TABLE public.facility_departments IS
  'Facility-scoped department catalogue. Created and administered only by system superusers.';
COMMENT ON TABLE public.department_memberships IS
  'Explicit facility- and department-scoped membership. Supervisor status is explicit and never inferred from application role.';
COMMENT ON TABLE public.department_delegable_permissions IS
  'System-superuser-controlled allowlist. Empty by default; protected system and administrative permissions cannot be delegated.';
COMMENT ON TABLE public.department_permission_delegation_authorities IS
  'Permission-specific, time-bounded authority issued by a system superuser to a designated department supervisor.';
COMMENT ON TABLE public.department_permission_grants IS
  'Time-bounded department permission grants. A grant is effective only in its exact facility and department scope.';
COMMENT ON FUNCTION security_internal.has_department_permission(uuid, uuid, uuid, text) IS
  'Context-aware department permission predicate for future facility/department RLS integration; does not alter global permissions.';
