-- Department notification recipient-scoping regression contract.
-- Pins the dedicated branch that bypasses generic facility-wide fan-out.
DO $test$
DECLARE
  v_notify regprocedure := 'security_internal.notify_from_audit_log()'::regprocedure;
  v_writer regprocedure := 'security_internal.write_department_audit_event(text,text,text,uuid,uuid,text,text)'::regprocedure;
  v_notify_definition text;
  v_writer_definition text;
  v_notify_config text[];
  v_notify_is_definer boolean;
  v_department_branch text;
BEGIN
  SELECT p.proconfig, p.prosecdef, pg_get_functiondef(p.oid)
    INTO v_notify_config, v_notify_is_definer, v_notify_definition
    FROM pg_catalog.pg_proc p
   WHERE p.oid = v_notify;
  SELECT pg_get_functiondef(v_writer) INTO v_writer_definition;

  IF v_notify_is_definer IS DISTINCT FROM true
     OR NOT coalesce(v_notify_config @> ARRAY['search_path=""'], false)
     OR has_function_privilege('anon', v_notify, 'EXECUTE')
     OR has_function_privilege('authenticated', v_notify, 'EXECUTE') THEN
    RAISE EXCEPTION 'Department notification routing must remain a private SECURITY DEFINER trigger function with an empty search_path';
  END IF;

  IF position('SELECT d.facility_id' IN v_writer_definition) = 0
     OR position('''facility_id'', v_facility_id' IN v_writer_definition) = 0
     OR position('Department audit event requires an existing department and facility' IN v_writer_definition) = 0 THEN
    RAISE EXCEPTION 'Department audit events must resolve and persist their authoritative facility_id';
  END IF;

  IF position('department_permission_grants' IN v_notify_definition) = 0
     OR position('department_permission_delegation_authorities' IN v_notify_definition) = 0
     OR position('department_memberships' IN v_notify_definition) = 0
     OR position('v_department_id := v_department_text::uuid' IN v_notify_definition) = 0
     OR position('dm.department_id = v_department_id' IN v_notify_definition) = 0
     OR position('dm.facility_id = v_facility_id' IN v_notify_definition) = 0
     OR position('dm.active = true' IN v_notify_definition) = 0
     OR position('dm.is_supervisor = true' IN v_notify_definition) = 0
     OR position('fm.status = ''active''' IN v_notify_definition) = 0 THEN
    RAISE EXCEPTION 'Department events must resolve exact department/facility scope and active supervisor memberships';
  END IF;

  v_department_branch := substring(
    v_notify_definition
    FROM position('IF NEW.table_name = ANY' IN v_notify_definition)
    FOR position('v_facility_text :=' IN substring(v_notify_definition FROM position('IF NEW.table_name = ANY' IN v_notify_definition))) - 1
  );

  IF v_department_branch IS NULL
     OR position('SELECT v_target_user_id AS user_id' IN v_department_branch) = 0
     OR position('SELECT NEW.changed_by' IN v_department_branch) = 0
     OR position('ur.role::text IN (''superuser'', ''admin'')' IN v_department_branch) = 0
     OR position('JOIN auth.users u ON u.id = r.user_id' IN v_department_branch) = 0
     OR position('ON CONFLICT (user_id, source_audit_log_id)' IN v_department_branch) = 0
     OR position('DO NOTHING' IN v_department_branch) = 0
     OR position('SELECT fm.user_id' IN v_department_branch) > 0 THEN
    RAISE EXCEPTION 'Department notifications must target only subject, actor, exact-department supervisors and system administrators, with Auth validation and idempotency';
  END IF;

  IF position('''Department access activity''' IN v_department_branch) = 0
     OR position('A department access change was recorded by ' IN v_department_branch) = 0
     OR position('jsonb_build_object(''audit_action'', NEW.action, ''audit_log_id'', NEW.id)' IN v_department_branch) = 0
     OR position('v_permission_key' IN v_department_branch) > 0
     OR position('p_reason' IN v_department_branch) > 0 THEN
    RAISE EXCEPTION 'Department notification content must remain summary-only and must not expose permission details or reasons';
  END IF;

  IF position('RETURN NEW;' IN v_department_branch) = 0
     OR position('v_facility_id' IN v_department_branch) = 0 THEN
    RAISE EXCEPTION 'Department events must return before generic facility-wide notification routing';
  END IF;
END;
$test$;
