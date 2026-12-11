-- Serialize the low-volume department-permission control plane.
-- The mutex is acquired before lifecycle RPCs take row locks. A statement-level
-- BEFORE trigger acquires it before facility-membership status UPDATEs can lock
-- their target rows, including service-role/admin SQL paths.
--
-- This intentionally serializes only department permission lifecycle writes.
-- It does not affect reads, claims processing, settlement writes, or unrelated
-- facility operations. Revisit partitioning only after a design can preserve
-- the facility-membership trigger's pre-row-lock ordering.

CREATE OR REPLACE FUNCTION security_internal.lock_department_permission_lifecycle()
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  -- Reserved advisory-lock namespace for department permission lifecycle.
  -- Transaction-scoped: released automatically on commit or rollback.
  PERFORM pg_catalog.pg_advisory_xact_lock(1413696847, 1);
END;
$function$;

REVOKE ALL ON FUNCTION security_internal.lock_department_permission_lifecycle()
  FROM PUBLIC, anon, authenticated;

-- Rename the existing implementations so their complete, reviewed validation,
-- revocation, audit and notification behavior remains intact. The new entry
-- points below acquire the lifecycle mutex before delegating to those bodies.
ALTER FUNCTION security_internal.set_department_member(uuid,uuid,boolean,boolean,text)
  RENAME TO set_department_member_unlocked;
ALTER FUNCTION security_internal.set_department_delegable_permission(text,boolean,text)
  RENAME TO set_department_delegable_permission_unlocked;
ALTER FUNCTION security_internal.set_department_permission_delegation_authority(uuid,uuid,text,timestamptz,text)
  RENAME TO set_department_permission_delegation_authority_unlocked;
ALTER FUNCTION security_internal.revoke_department_permission_delegation_authority(uuid,text)
  RENAME TO revoke_department_permission_delegation_authority_unlocked;
ALTER FUNCTION security_internal.grant_department_permission(uuid,uuid,text,timestamptz,text)
  RENAME TO grant_department_permission_unlocked;
ALTER FUNCTION security_internal.revoke_department_permission_grant(uuid,text)
  RENAME TO revoke_department_permission_grant_unlocked;
ALTER FUNCTION security_internal.set_facility_department_active(uuid,boolean,text)
  RENAME TO set_facility_department_active_unlocked;
ALTER FUNCTION security_internal.deactivate_facility_member(uuid,text)
  RENAME TO deactivate_facility_member_unlocked;

-- The original bodies are callable only by their new SECURITY DEFINER wrappers.
REVOKE ALL ON FUNCTION security_internal.set_department_member_unlocked(uuid,uuid,boolean,boolean,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_department_delegable_permission_unlocked(text,boolean,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_department_permission_delegation_authority_unlocked(uuid,uuid,text,timestamptz,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.revoke_department_permission_delegation_authority_unlocked(uuid,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.grant_department_permission_unlocked(uuid,uuid,text,timestamptz,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.revoke_department_permission_grant_unlocked(uuid,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_facility_department_active_unlocked(uuid,boolean,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.deactivate_facility_member_unlocked(uuid,text)
  FROM PUBLIC, anon, authenticated;

CREATE FUNCTION security_internal.set_department_member(
  p_department_id uuid, p_user_id uuid, p_active boolean,
  p_is_supervisor boolean, p_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  RETURN security_internal.set_department_member_unlocked($1, $2, $3, $4, $5);
END;
$function$;

CREATE FUNCTION security_internal.set_department_delegable_permission(
  p_permission_key text, p_enabled boolean, p_reason text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  PERFORM security_internal.set_department_delegable_permission_unlocked($1, $2, $3);
END;
$function$;

CREATE FUNCTION security_internal.set_department_permission_delegation_authority(
  p_department_id uuid, p_supervisor_user_id uuid, p_permission_key text,
  p_expires_at timestamptz, p_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  RETURN security_internal.set_department_permission_delegation_authority_unlocked($1, $2, $3, $4, $5);
END;
$function$;

CREATE FUNCTION security_internal.revoke_department_permission_delegation_authority(
  p_authority_id uuid, p_reason text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  RETURN security_internal.revoke_department_permission_delegation_authority_unlocked($1, $2);
END;
$function$;

CREATE FUNCTION security_internal.grant_department_permission(
  p_department_id uuid, p_recipient_user_id uuid, p_permission_key text,
  p_expires_at timestamptz, p_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  RETURN security_internal.grant_department_permission_unlocked($1, $2, $3, $4, $5);
END;
$function$;

CREATE FUNCTION security_internal.revoke_department_permission_grant(
  p_grant_id uuid, p_reason text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  RETURN security_internal.revoke_department_permission_grant_unlocked($1, $2);
END;
$function$;

CREATE FUNCTION security_internal.set_facility_department_active(
  p_department_id uuid, p_active boolean, p_reason text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  RETURN security_internal.set_facility_department_active_unlocked($1, $2, $3);
END;
$function$;


-- Facility suspension previously locked the membership row inside its helper
-- before issuing UPDATE status, which would invert the statement-trigger order.
-- Wrap that helper too, so the mutex is always held before its first row lock.
CREATE FUNCTION security_internal.deactivate_facility_member(
  p_membership_id uuid, p_reason text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  RETURN security_internal.deactivate_facility_member_unlocked($1, $2);
END;
$function$;

REVOKE ALL ON FUNCTION security_internal.deactivate_facility_member(uuid,text)
  FROM PUBLIC, anon, authenticated;

-- The facility-membership row is otherwise locked before its AFTER ROW trigger
-- runs. Acquire the same mutex at BEFORE STATEMENT time so this path participates
-- in the same order as RPCs and cannot invert mutex/row-lock acquisition.
CREATE OR REPLACE FUNCTION security_internal.lock_department_lifecycle_before_facility_membership_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  PERFORM security_internal.lock_department_permission_lifecycle();
  RETURN NULL;
END;
$function$;

REVOKE ALL ON FUNCTION security_internal.lock_department_lifecycle_before_facility_membership_status()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS lock_department_lifecycle_before_facility_membership_status
  ON public.facility_memberships;
CREATE TRIGGER lock_department_lifecycle_before_facility_membership_status
BEFORE UPDATE OF status ON public.facility_memberships
FOR EACH STATEMENT
EXECUTE FUNCTION security_internal.lock_department_lifecycle_before_facility_membership_status();

-- Preserve the original internal RPC privilege boundary. The public wrappers
-- remain SECURITY INVOKER and authenticated-only; the internal entry points
-- enforce their own authorization as SECURITY DEFINER.
REVOKE ALL ON FUNCTION security_internal.set_department_member(uuid,uuid,boolean,boolean,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_department_delegable_permission(text,boolean,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_department_permission_delegation_authority(uuid,uuid,text,timestamptz,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.revoke_department_permission_delegation_authority(uuid,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.grant_department_permission(uuid,uuid,text,timestamptz,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.revoke_department_permission_grant(uuid,text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION security_internal.set_facility_department_active(uuid,boolean,text)
  FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION security_internal.set_department_member(uuid,uuid,boolean,boolean,text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.set_department_delegable_permission(text,boolean,text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.set_department_permission_delegation_authority(uuid,uuid,text,timestamptz,text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.revoke_department_permission_delegation_authority(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.grant_department_permission(uuid,uuid,text,timestamptz,text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.revoke_department_permission_grant(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION security_internal.set_facility_department_active(uuid,boolean,text) TO authenticated;
