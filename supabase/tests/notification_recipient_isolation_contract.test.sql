-- Notification recipient isolation and safe-payload regression contracts.
DO $test$
DECLARE
  v_notify regprocedure := 'security_internal.notify_from_audit_log()'::regprocedure;
  v_definition text;
  v_config text[];
BEGIN
  SELECT p.proconfig, pg_get_functiondef(p.oid)
    INTO v_config, v_definition
  FROM pg_catalog.pg_proc p
  WHERE p.oid = v_notify;

  IF NOT (SELECT prosecdef FROM pg_catalog.pg_proc WHERE oid = v_notify)
     OR NOT coalesce(v_config @> ARRAY['search_path=""'], false)
     OR has_function_privilege('anon', v_notify, 'EXECUTE')
     OR has_function_privilege('authenticated', v_notify, 'EXECUTE') THEN
    RAISE EXCEPTION 'Notification fan-out must be a private SECURITY DEFINER function with a pinned empty search_path';
  END IF;

  -- Facility-scoped operational events go only to active members of that same
  -- facility, plus an explicitly identified subject and the actor.
  IF position('v_facility_id IS NOT NULL' IN v_definition) = 0
     OR position('fm.facility_id = v_facility_id' IN v_definition) = 0
     OR position('fm.status = ''active''' IN v_definition) = 0
     OR position('SELECT v_target_user_id WHERE v_target_user_id IS NOT NULL' IN v_definition) = 0
     OR position('SELECT NEW.changed_by WHERE NEW.changed_by IS NOT NULL' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Facility notifications must be scoped to active same-facility members, subject and actor';
  END IF;

  -- Membership changes are intentionally excluded from facility-wide fan-out:
  -- notify the changed member and actor only.
  IF position('NEW.table_name <> ''facility_memberships''' IN v_definition) = 0
     OR position('v_payload->>''user_id''' IN v_definition) = 0
     OR position('v_payload->>''recipient_id''' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Facility membership notifications must target the affected account and actor without broadcasting to the whole facility';
  END IF;

  -- Facility-less legacy events use the explicit operational role map; they
  -- must not cause a facility-scoped event to fan out across platform roles.
  IF position('WHERE v_facility_id IS NULL' IN v_definition) = 0
     OR position('ur.role::text = ANY(ARRAY[' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Global notification fallback must be explicit and separate from facility-scoped routing';
  END IF;

  IF position('JOIN auth.users u ON u.id = r.user_id' IN v_definition) = 0
     OR position('ON CONFLICT (user_id, source_audit_log_id)' IN v_definition) = 0
     OR position('DO NOTHING' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Notification recipients must be valid auth users and audit-event delivery must be idempotent';
  END IF;

  -- The message and metadata are intentionally summary-only: never serialize
  -- source row JSON, clinical notes, claim amounts or patient details.
  IF position('v_entity_label || '' was '' || v_action_label || '' by '' || v_actor_name || ''.''' IN v_definition) = 0
     OR position('jsonb_build_object(''audit_action'', NEW.action, ''audit_log_id'', NEW.id)' IN v_definition) = 0
     OR position('NEW.new_data, NEW.old_data' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Notification payload must remain a safe summary tied to its source audit event';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid = 'public.audit_logs'::regclass
      AND tgname = 'notify_from_audit_log_insert'
      AND NOT tgisinternal
      AND tgfoid = v_notify
  ) THEN
    RAISE EXCEPTION 'Audit log inserts must invoke the notification fan-out function';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'notifications'
      AND policyname = 'notifications_update_own'
      AND cmd = 'UPDATE'
      AND qual ILIKE '%auth.uid()%user_id%'
      AND with_check ILIKE '%auth.uid()%user_id%'
  ) THEN
    RAISE EXCEPTION 'Notification updates must remain limited to the recipient account';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname = 'public'
      AND indexname = 'notifications_user_audit_event_unique'
  ) THEN
    RAISE EXCEPTION 'Notification audit-event idempotency index is required';
  END IF;
END;
$test$;
