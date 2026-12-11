-- Regression contracts for department permission expiry, revocation and lifecycle invalidation.
-- These checks complement the delegation foundation tests by pinning every
-- revocation path to both an authorization change and an audit event.

DO $test$
DECLARE
  v_definition text;
  v_config text[];
  v_security_definer boolean;
BEGIN
  SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
    INTO v_security_definer, v_config, v_definition
  FROM pg_catalog.pg_proc p
  WHERE p.oid = 'security_internal.has_department_permission(uuid,uuid,uuid,text)'::regprocedure;

  IF v_security_definer IS DISTINCT FROM true
     OR NOT coalesce(v_config @> ARRAY['search_path=""'], false)
     OR position('g.revoked_at IS NULL' IN v_definition) = 0
     OR position('g.expires_at > now()' IN v_definition) = 0
     OR position('a.revoked_at IS NULL' IN v_definition) = 0
     OR position('a.expires_at > now()' IN v_definition) = 0
     OR position('recipient.active = true' IN v_definition) = 0
     OR position('recipient_facility.status = ''active''' IN v_definition) = 0
     OR position('supervisor.active = true' IN v_definition) = 0
     OR position('supervisor.is_supervisor = true' IN v_definition) = 0
     OR position('supervisor_facility.status = ''active''' IN v_definition) = 0
     OR position('d.active = true' IN v_definition) = 0
     OR position('f.id = g.facility_id AND f.active = true' IN v_definition) = 0
     OR position('department_user_has_permission(a.supervisor_user_id, a.permission_key)' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Department permission predicate must fail closed on expired/revoked grants or authority, inactive membership, facility, department, or supervisor permission';
  END IF;

  SELECT pg_get_functiondef(
    'security_internal.revoke_department_permission_grant_unlocked(uuid,text)'::regprocedure
  ) INTO v_definition;
  IF position('revoked_at IS NOT NULL' IN v_definition) = 0
     OR position('dm.active = true' IN v_definition) = 0
     OR position('dm.is_supervisor = true' IN v_definition) = 0
     OR position('fm.status = ''active''' IN v_definition) = 0
     OR position('UPDATE public.department_permission_grants' IN v_definition) = 0
     OR position('write_department_audit_event' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Manual grant revocation must be idempotent, supervisor-scoped and audited';
  END IF;

  SELECT pg_get_functiondef(
    'security_internal.revoke_department_permission_delegation_authority_unlocked(uuid,text)'::regprocedure
  ) INTO v_definition;
  IF position('revoked_at IS NOT NULL' IN v_definition) = 0
     OR position('WHERE g.authority_id = p_authority_id AND g.revoked_at IS NULL' IN v_definition) = 0
     OR position('UPDATE public.department_permission_grants' IN v_definition) = 0
     OR position('UPDATE public.department_permission_delegation_authorities' IN v_definition) = 0
     OR position('write_department_audit_event' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Authority revocation must revoke its active grants and audit both changes';
  END IF;

  SELECT pg_get_functiondef(
    'security_internal.set_department_member_unlocked(uuid,uuid,boolean,boolean,text)'::regprocedure
  ) INTO v_definition;
  IF position('NOT p_active' IN v_definition) = 0
     OR position('v_was_supervisor AND NOT coalesce(p_is_supervisor, false)' IN v_definition) = 0
     OR position('Department membership deactivated' IN v_definition) = 0
     OR position('Department supervisor designation removed' IN v_definition) = 0
     OR position('UPDATE public.department_permission_grants' IN v_definition) = 0
     OR position('UPDATE public.department_permission_delegation_authorities' IN v_definition) = 0
     OR position('write_department_audit_event' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Membership deactivation and supervisor removal must revoke dependent grants/authorities and audit each change';
  END IF;

  SELECT pg_get_functiondef(
    'security_internal.set_facility_department_active_unlocked(uuid,boolean,text)'::regprocedure
  ) INTO v_definition;
  IF position('IF NOT p_active THEN' IN v_definition) = 0
     OR position('UPDATE public.department_permission_grants' IN v_definition) = 0
     OR position('UPDATE public.department_permission_delegation_authorities' IN v_definition) = 0
     OR position('UPDATE public.department_memberships' IN v_definition) = 0
     OR position('Department deactivated' IN v_definition) = 0
     OR position('write_department_audit_event' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Department deactivation must invalidate grants, authorities and memberships with audit records';
  END IF;

  SELECT p.prosecdef, p.proconfig, pg_get_functiondef(p.oid)
    INTO v_security_definer, v_config, v_definition
  FROM pg_catalog.pg_proc p
  WHERE p.oid = 'security_internal.sync_department_membership_on_facility_suspension()'::regprocedure;
  IF v_security_definer IS DISTINCT FROM true
     OR NOT coalesce(v_config @> ARRAY['search_path=""'], false)
     OR position('OLD.status = ''active'' AND NEW.status <> ''active''' IN v_definition) = 0
     OR position('recipient_membership_id = v_membership.id' IN v_definition) = 0
     OR position('supervisor_membership_id = v_membership.id' IN v_definition) = 0
     OR position('UPDATE public.department_permission_grants' IN v_definition) = 0
     OR position('UPDATE public.department_permission_delegation_authorities' IN v_definition) = 0
     OR position('UPDATE public.department_memberships' IN v_definition) = 0
     OR position('Facility membership deactivated' IN v_definition) = 0
     OR position('write_department_audit_event' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Facility suspension trigger must revoke recipient/supervisor grants, authorities and memberships and audit the cascade';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_trigger t
    WHERE t.tgrelid = 'public.facility_memberships'::regclass
      AND t.tgname = 'sync_department_membership_on_facility_suspension'
      AND NOT t.tgisinternal
      AND t.tgfoid = 'security_internal.sync_department_membership_on_facility_suspension()'::regprocedure
  ) THEN
    RAISE EXCEPTION 'Facility membership status changes must invoke the department access invalidation trigger';
  END IF;

  SELECT pg_get_functiondef(
    'security_internal.set_department_delegable_permission_unlocked(text,boolean,text)'::regprocedure
  ) INTO v_definition;
  IF position('IF NOT p_enabled THEN' IN v_definition) = 0
     OR position('revoke_delegation_disabled' IN v_definition) = 0
     OR position('revoke_permission_disabled' IN v_definition) = 0
     OR position('UPDATE public.department_permission_grants' IN v_definition) = 0
     OR position('UPDATE public.department_permission_delegation_authorities' IN v_definition) = 0
     OR position('write_department_audit_event' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Disabling a delegable permission must revoke all dependent grants and authorities and audit the changes';
  END IF;
END;
$test$;
