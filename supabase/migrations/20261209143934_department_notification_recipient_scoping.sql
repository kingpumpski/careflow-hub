-- Forward-only correction for department-scoped audit and notification routing.
-- Department events must not use the generic facility-wide notification audience.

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
  v_facility_id uuid;
BEGIN
  IF p_department_id IS NOT NULL THEN
    SELECT d.facility_id
      INTO v_facility_id
      FROM public.facility_departments d
     WHERE d.id = p_department_id;
    IF v_facility_id IS NULL THEN
      RAISE EXCEPTION 'Department audit event requires an existing department and facility';
    END IF;
  END IF;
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
      'facility_id', v_facility_id,
      'permission_key', p_permission_key,
      'reason', p_reason
    )),
    v_actor
  );
END;
$function$;

CREATE OR REPLACE FUNCTION security_internal.notify_from_audit_log()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_payload jsonb := coalesce(NEW.new_data, NEW.old_data, '{}'::jsonb);
  v_facility_text text;
  v_facility_id uuid;
  v_target_text text;
  v_target_user_id uuid;
  v_actor_name text;
  v_entity_label text;
  v_action_label text;
  v_category text;
  v_action_url text;
  v_role_text text;
  v_department_text text;
  v_department_id uuid;
BEGIN

  -- Department events use a dedicated recipient set. Never reuse the generic
  -- facility-member fan-out for these sensitive access-control events.
  IF NEW.table_name = ANY (ARRAY[
    'facility_departments',
    'department_memberships',
    'department_delegable_permissions',
    'department_permission_delegation_authorities',
    'department_permission_grants'
  ]::text[]) THEN
    v_department_text := v_payload->>'department_id';
    IF v_department_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}  IF NEW.table_name IN (
    'notifications', 'audit_logs', 'preauth_versions',
    'preauthorization_versions', 'claim_case_events',
    'settlement_exception_audit_events', 'preauth_email_log',
    'claim_diagnosis_assistant'
  ) OR (NEW.table_name = 'facilities' AND NEW.action IN ('create', 'update_provisional_wht_rate'))
    OR (NEW.table_name = 'facility_memberships' AND NEW.action IN ('upsert', 'suspend')) THEN
    RETURN NEW;
  END IF;

  v_facility_text := coalesce(
    v_payload->>'facility_id',
    NEW.new_data->>'facility_id',
    NEW.old_data->>'facility_id',
    CASE WHEN NEW.table_name = 'facilities' THEN NEW.record_id END
  );
  IF v_facility_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_facility_id := v_facility_text::uuid;
  END IF;

  -- Pre-authorization child records inherit facility scope from their parent.
  IF v_facility_id IS NULL
     AND v_payload->>'preauth_id' ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     AND NEW.table_name IN (
       'preauth_items', 'preauth_submissions', 'preauth_email_log',
       'preauth_handoff_log', 'preauth_versions', 'preauthorization_versions'
     ) THEN
    SELECT p.facility_id INTO v_facility_id
      FROM public.pre_authorizations p
     WHERE p.id = (v_payload->>'preauth_id')::uuid;
  END IF;

  v_target_text := coalesce(
    v_payload->>'user_id',
    v_payload->>'created_by',
    v_payload->>'assigned_to',
    v_payload->>'owner_id',
    v_payload->>'approved_by',
    v_payload->>'recipient_id',
    v_payload->>'prepared_by',
    v_payload->>'submitted_by',
    v_payload->>'edited_by',
    CASE WHEN NEW.table_name = 'profiles' THEN NEW.record_id END
  );
  IF v_target_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_target_user_id := v_target_text::uuid;
  END IF;
  v_role_text := coalesce(v_payload->>'role', NEW.new_data->>'role', NEW.old_data->>'role');

  SELECT nullif(trim(p.full_name), '')
    INTO v_actor_name
    FROM public.profiles p
   WHERE p.id = NEW.changed_by;
  v_actor_name := coalesce(v_actor_name, 'A CareFlow user');

  v_entity_label := CASE NEW.table_name
    WHEN 'claims' THEN 'Claim'
    WHEN 'payments' THEN 'Payment'
    WHEN 'withholding_tax' THEN 'Withholding-tax record'
    WHEN 'claims_settlement_periods' THEN 'Settlement period'
    WHEN 'claims_settlement_remittances' THEN 'Settlement remittance'
    WHEN 'claims_settlement_receipt_months' THEN 'Settlement receipt month'
    WHEN 'settlement_exceptions' THEN 'Settlement exception'
    WHEN 'claim_cases' THEN 'Claim case'
    WHEN 'pre_authorizations' THEN 'Pre-authorization'
    WHEN 'preauthorization_submissions' THEN 'Prepared pre-authorization document'
    WHEN 'preauth_handoff_log' THEN 'Prepared document handoff'
    WHEN 'preauth_document_registry' THEN 'Prepared document'
    WHEN 'claim_diagnosis_drafts' THEN 'Claim diagnosis draft'
    WHEN 'patients' THEN 'Patient record'
    WHEN 'insurance_companies' THEN 'Insurance company'
    WHEN 'client_companies' THEN 'Client company'
    WHEN 'doctors' THEN 'Doctor record'
    WHEN 'procedures' THEN 'Procedure'
    WHEN 'ledger_entries' THEN 'Ledger entry'
    WHEN 'facilities' THEN 'Facility'
    WHEN 'facility_memberships' THEN 'Facility membership'
    WHEN 'user_roles' THEN 'User access role'
    WHEN 'user_permission_overrides' THEN 'User permission'
    WHEN 'app_permissions' THEN 'Permission catalogue entry'
    WHEN 'role_permissions' THEN 'Role permission'
    WHEN 'profiles' THEN 'User profile'
    WHEN 'chat_messages' THEN 'Chat message'
    WHEN 'system_settings' THEN 'System setting'
    ELSE initcap(replace(NEW.table_name, '_', ' '))
  END;

  v_action_label := CASE
    WHEN NEW.action ILIKE '%insert%' OR NEW.action ILIKE '%create%' THEN 'created'
    WHEN NEW.action ILIKE '%delete%' OR NEW.action ILIKE '%remove%' THEN 'removed'
    WHEN NEW.action ILIKE '%suspend%' THEN 'suspended'
    WHEN NEW.action ILIKE '%reverse%' THEN 'reversed'
    ELSE 'updated'
  END;

  v_category := CASE
    WHEN NEW.table_name IN (
      'claims', 'claim_cases', 'settlement_exceptions', 'pre_authorizations',
      'preauthorization_submissions', 'preauth_handoff_log', 'claim_diagnosis_drafts'
    ) THEN 'claims'
    WHEN NEW.table_name IN (
      'payments', 'withholding_tax', 'claims_settlement_periods',
      'claims_settlement_remittances', 'claims_settlement_receipt_months', 'ledger_entries'
    ) THEN 'finance'
    WHEN NEW.table_name = 'chat_messages' THEN 'communication'
    WHEN NEW.table_name IN (
      'facilities', 'facility_memberships', 'system_settings', 'user_roles',
      'user_permission_overrides', 'app_permissions', 'role_permissions', 'profiles'
    ) THEN 'administration'
    ELSE 'activity'
  END;

  v_action_url := CASE
    WHEN NEW.table_name = 'claims' THEN '/claims'
    WHEN NEW.table_name = 'claim_cases' THEN '/claims/cases'
    WHEN NEW.table_name IN (
      'payments', 'claims_settlement_periods', 'claims_settlement_remittances',
      'claims_settlement_receipt_months', 'settlement_exceptions'
    ) THEN '/claims/settlements'
    WHEN NEW.table_name = 'withholding_tax' THEN '/withholding-tax'
    WHEN NEW.table_name IN (
      'pre_authorizations', 'preauthorization_submissions', 'preauth_submissions',
      'preauth_items', 'preauth_document_registry', 'preauth_handoff_log'
    ) THEN '/pre-auth'
    WHEN NEW.table_name = 'claim_diagnosis_drafts' THEN '/claims/diagnosis-assistant'
    WHEN NEW.table_name IN ('patients', 'client_companies', 'preauth_client_suggestions') THEN '/clients'
    WHEN NEW.table_name = 'doctors' THEN '/doctors'
    WHEN NEW.table_name = 'procedures' THEN '/procedures'
    WHEN NEW.table_name = 'diagnosis_codes' THEN '/diagnosis-codes'
    WHEN NEW.table_name = 'preauth_catalog_items' THEN '/catalog'
    WHEN NEW.table_name = 'procedure_templates' THEN '/templates'
    WHEN NEW.table_name = 'preauth_insurer_tariffs' THEN '/insurance'
    WHEN NEW.table_name = 'insurance_companies' THEN '/insurance'
    WHEN NEW.table_name = 'ledger_entries' THEN '/ledger'
    WHEN NEW.table_name IN ('facilities', 'facility_memberships') THEN '/facilities'
    WHEN NEW.table_name IN ('user_roles', 'user_permission_overrides', 'app_permissions', 'role_permissions') THEN '/users'
    WHEN NEW.table_name = 'profiles' THEN '/profile'
    WHEN NEW.table_name = 'chat_messages' THEN '/chat'
    WHEN NEW.table_name = 'system_settings' THEN '/settings'
    ELSE '/audit-trail'
  END;

  WITH recipients AS (
    SELECT fm.user_id
      FROM public.facility_memberships fm
     WHERE v_facility_id IS NOT NULL
       AND fm.facility_id = v_facility_id
       AND fm.status = 'active'
       AND NEW.table_name <> 'facility_memberships'
    UNION
    SELECT v_target_user_id WHERE v_target_user_id IS NOT NULL
    UNION
    SELECT ur.user_id
      FROM public.user_roles ur
     WHERE v_facility_id IS NULL
       AND (
         (NEW.table_name IN (
           'claims', 'claim_cases', 'settlement_exceptions', 'pre_authorizations',
           'preauthorization_submissions', 'preauth_handoff_log',
           'claim_diagnosis_drafts', 'patients', 'preauth_items',
           'preauth_document_registry'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','claims_officer','auditor']))
         OR
         (NEW.table_name IN (
           'payments', 'withholding_tax', 'claims_settlement_periods',
           'claims_settlement_remittances', 'claims_settlement_receipt_months', 'ledger_entries'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','accounts_officer','auditor']))
         OR
         (NEW.table_name IN (
           'insurance_companies', 'client_companies', 'doctors', 'procedures',
           'diagnosis_codes', 'preauth_catalog_items', 'preauth_insurer_tariffs',
           'procedure_templates'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','claims_officer','data_entry_officer']))
         OR
         (NEW.table_name IN (
           'system_settings', 'user_roles', 'user_permission_overrides',
           'app_permissions', 'profiles'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin']))
         OR
         (NEW.table_name = 'role_permissions' AND ur.role::text = v_role_text)
       )
    UNION
    SELECT NEW.changed_by WHERE NEW.changed_by IS NOT NULL
  )
  INSERT INTO public.notifications (
    user_id, title, message, read, created_at, category, entity_type,
    entity_id, facility_id, actor_id, action_url, metadata, source_audit_log_id
  )
  SELECT
    r.user_id,
    v_entity_label || ' ' || initcap(v_action_label),
    v_entity_label || ' was ' || v_action_label || ' by ' || v_actor_name || '.',
    false,
    coalesce(NEW.changed_at, now()),
    v_category,
    NEW.table_name,
    NEW.record_id,
    v_facility_id,
    NEW.changed_by,
    CASE
      WHEN NEW.table_name = 'facility_memberships' AND r.user_id = v_target_user_id THEN '/notifications'
      WHEN NEW.table_name IN ('user_roles', 'user_permission_overrides', 'profiles') AND r.user_id = v_target_user_id THEN '/profile'
      WHEN NEW.table_name = 'profiles' AND r.user_id <> v_target_user_id THEN '/users'
      WHEN NEW.table_name = 'facilities' AND r.user_id <> NEW.changed_by THEN '/notifications'
      ELSE v_action_url
    END,
    jsonb_build_object('audit_action', NEW.action, 'audit_log_id', NEW.id),
    NEW.id
  FROM recipients r
  JOIN auth.users u ON u.id = r.user_id
  WHERE r.user_id IS NOT NULL
  ON CONFLICT (user_id, source_audit_log_id)
    WHERE source_audit_log_id IS NOT NULL
  DO NOTHING;

  RETURN NEW;
END;
$function$; THEN
      v_department_id := v_department_text::uuid;
      SELECT d.facility_id
        INTO v_facility_id
        FROM public.facility_departments d
       WHERE d.id = v_department_id;
    END IF;

    v_target_text := v_payload->>'user_id';
    IF v_target_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}  IF NEW.table_name IN (
    'notifications', 'audit_logs', 'preauth_versions',
    'preauthorization_versions', 'claim_case_events',
    'settlement_exception_audit_events', 'preauth_email_log',
    'claim_diagnosis_assistant'
  ) OR (NEW.table_name = 'facilities' AND NEW.action IN ('create', 'update_provisional_wht_rate'))
    OR (NEW.table_name = 'facility_memberships' AND NEW.action IN ('upsert', 'suspend')) THEN
    RETURN NEW;
  END IF;

  v_facility_text := coalesce(
    v_payload->>'facility_id',
    NEW.new_data->>'facility_id',
    NEW.old_data->>'facility_id',
    CASE WHEN NEW.table_name = 'facilities' THEN NEW.record_id END
  );
  IF v_facility_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_facility_id := v_facility_text::uuid;
  END IF;

  -- Pre-authorization child records inherit facility scope from their parent.
  IF v_facility_id IS NULL
     AND v_payload->>'preauth_id' ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     AND NEW.table_name IN (
       'preauth_items', 'preauth_submissions', 'preauth_email_log',
       'preauth_handoff_log', 'preauth_versions', 'preauthorization_versions'
     ) THEN
    SELECT p.facility_id INTO v_facility_id
      FROM public.pre_authorizations p
     WHERE p.id = (v_payload->>'preauth_id')::uuid;
  END IF;

  v_target_text := coalesce(
    v_payload->>'user_id',
    v_payload->>'created_by',
    v_payload->>'assigned_to',
    v_payload->>'owner_id',
    v_payload->>'approved_by',
    v_payload->>'recipient_id',
    v_payload->>'prepared_by',
    v_payload->>'submitted_by',
    v_payload->>'edited_by',
    CASE WHEN NEW.table_name = 'profiles' THEN NEW.record_id END
  );
  IF v_target_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_target_user_id := v_target_text::uuid;
  END IF;
  v_role_text := coalesce(v_payload->>'role', NEW.new_data->>'role', NEW.old_data->>'role');

  SELECT nullif(trim(p.full_name), '')
    INTO v_actor_name
    FROM public.profiles p
   WHERE p.id = NEW.changed_by;
  v_actor_name := coalesce(v_actor_name, 'A CareFlow user');

  v_entity_label := CASE NEW.table_name
    WHEN 'claims' THEN 'Claim'
    WHEN 'payments' THEN 'Payment'
    WHEN 'withholding_tax' THEN 'Withholding-tax record'
    WHEN 'claims_settlement_periods' THEN 'Settlement period'
    WHEN 'claims_settlement_remittances' THEN 'Settlement remittance'
    WHEN 'claims_settlement_receipt_months' THEN 'Settlement receipt month'
    WHEN 'settlement_exceptions' THEN 'Settlement exception'
    WHEN 'claim_cases' THEN 'Claim case'
    WHEN 'pre_authorizations' THEN 'Pre-authorization'
    WHEN 'preauthorization_submissions' THEN 'Prepared pre-authorization document'
    WHEN 'preauth_handoff_log' THEN 'Prepared document handoff'
    WHEN 'preauth_document_registry' THEN 'Prepared document'
    WHEN 'claim_diagnosis_drafts' THEN 'Claim diagnosis draft'
    WHEN 'patients' THEN 'Patient record'
    WHEN 'insurance_companies' THEN 'Insurance company'
    WHEN 'client_companies' THEN 'Client company'
    WHEN 'doctors' THEN 'Doctor record'
    WHEN 'procedures' THEN 'Procedure'
    WHEN 'ledger_entries' THEN 'Ledger entry'
    WHEN 'facilities' THEN 'Facility'
    WHEN 'facility_memberships' THEN 'Facility membership'
    WHEN 'user_roles' THEN 'User access role'
    WHEN 'user_permission_overrides' THEN 'User permission'
    WHEN 'app_permissions' THEN 'Permission catalogue entry'
    WHEN 'role_permissions' THEN 'Role permission'
    WHEN 'profiles' THEN 'User profile'
    WHEN 'chat_messages' THEN 'Chat message'
    WHEN 'system_settings' THEN 'System setting'
    ELSE initcap(replace(NEW.table_name, '_', ' '))
  END;

  v_action_label := CASE
    WHEN NEW.action ILIKE '%insert%' OR NEW.action ILIKE '%create%' THEN 'created'
    WHEN NEW.action ILIKE '%delete%' OR NEW.action ILIKE '%remove%' THEN 'removed'
    WHEN NEW.action ILIKE '%suspend%' THEN 'suspended'
    WHEN NEW.action ILIKE '%reverse%' THEN 'reversed'
    ELSE 'updated'
  END;

  v_category := CASE
    WHEN NEW.table_name IN (
      'claims', 'claim_cases', 'settlement_exceptions', 'pre_authorizations',
      'preauthorization_submissions', 'preauth_handoff_log', 'claim_diagnosis_drafts'
    ) THEN 'claims'
    WHEN NEW.table_name IN (
      'payments', 'withholding_tax', 'claims_settlement_periods',
      'claims_settlement_remittances', 'claims_settlement_receipt_months', 'ledger_entries'
    ) THEN 'finance'
    WHEN NEW.table_name = 'chat_messages' THEN 'communication'
    WHEN NEW.table_name IN (
      'facilities', 'facility_memberships', 'system_settings', 'user_roles',
      'user_permission_overrides', 'app_permissions', 'role_permissions', 'profiles'
    ) THEN 'administration'
    ELSE 'activity'
  END;

  v_action_url := CASE
    WHEN NEW.table_name = 'claims' THEN '/claims'
    WHEN NEW.table_name = 'claim_cases' THEN '/claims/cases'
    WHEN NEW.table_name IN (
      'payments', 'claims_settlement_periods', 'claims_settlement_remittances',
      'claims_settlement_receipt_months', 'settlement_exceptions'
    ) THEN '/claims/settlements'
    WHEN NEW.table_name = 'withholding_tax' THEN '/withholding-tax'
    WHEN NEW.table_name IN (
      'pre_authorizations', 'preauthorization_submissions', 'preauth_submissions',
      'preauth_items', 'preauth_document_registry', 'preauth_handoff_log'
    ) THEN '/pre-auth'
    WHEN NEW.table_name = 'claim_diagnosis_drafts' THEN '/claims/diagnosis-assistant'
    WHEN NEW.table_name IN ('patients', 'client_companies', 'preauth_client_suggestions') THEN '/clients'
    WHEN NEW.table_name = 'doctors' THEN '/doctors'
    WHEN NEW.table_name = 'procedures' THEN '/procedures'
    WHEN NEW.table_name = 'diagnosis_codes' THEN '/diagnosis-codes'
    WHEN NEW.table_name = 'preauth_catalog_items' THEN '/catalog'
    WHEN NEW.table_name = 'procedure_templates' THEN '/templates'
    WHEN NEW.table_name = 'preauth_insurer_tariffs' THEN '/insurance'
    WHEN NEW.table_name = 'insurance_companies' THEN '/insurance'
    WHEN NEW.table_name = 'ledger_entries' THEN '/ledger'
    WHEN NEW.table_name IN ('facilities', 'facility_memberships') THEN '/facilities'
    WHEN NEW.table_name IN ('user_roles', 'user_permission_overrides', 'app_permissions', 'role_permissions') THEN '/users'
    WHEN NEW.table_name = 'profiles' THEN '/profile'
    WHEN NEW.table_name = 'chat_messages' THEN '/chat'
    WHEN NEW.table_name = 'system_settings' THEN '/settings'
    ELSE '/audit-trail'
  END;

  WITH recipients AS (
    SELECT fm.user_id
      FROM public.facility_memberships fm
     WHERE v_facility_id IS NOT NULL
       AND fm.facility_id = v_facility_id
       AND fm.status = 'active'
       AND NEW.table_name <> 'facility_memberships'
    UNION
    SELECT v_target_user_id WHERE v_target_user_id IS NOT NULL
    UNION
    SELECT ur.user_id
      FROM public.user_roles ur
     WHERE v_facility_id IS NULL
       AND (
         (NEW.table_name IN (
           'claims', 'claim_cases', 'settlement_exceptions', 'pre_authorizations',
           'preauthorization_submissions', 'preauth_handoff_log',
           'claim_diagnosis_drafts', 'patients', 'preauth_items',
           'preauth_document_registry'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','claims_officer','auditor']))
         OR
         (NEW.table_name IN (
           'payments', 'withholding_tax', 'claims_settlement_periods',
           'claims_settlement_remittances', 'claims_settlement_receipt_months', 'ledger_entries'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','accounts_officer','auditor']))
         OR
         (NEW.table_name IN (
           'insurance_companies', 'client_companies', 'doctors', 'procedures',
           'diagnosis_codes', 'preauth_catalog_items', 'preauth_insurer_tariffs',
           'procedure_templates'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','claims_officer','data_entry_officer']))
         OR
         (NEW.table_name IN (
           'system_settings', 'user_roles', 'user_permission_overrides',
           'app_permissions', 'profiles'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin']))
         OR
         (NEW.table_name = 'role_permissions' AND ur.role::text = v_role_text)
       )
    UNION
    SELECT NEW.changed_by WHERE NEW.changed_by IS NOT NULL
  )
  INSERT INTO public.notifications (
    user_id, title, message, read, created_at, category, entity_type,
    entity_id, facility_id, actor_id, action_url, metadata, source_audit_log_id
  )
  SELECT
    r.user_id,
    v_entity_label || ' ' || initcap(v_action_label),
    v_entity_label || ' was ' || v_action_label || ' by ' || v_actor_name || '.',
    false,
    coalesce(NEW.changed_at, now()),
    v_category,
    NEW.table_name,
    NEW.record_id,
    v_facility_id,
    NEW.changed_by,
    CASE
      WHEN NEW.table_name = 'facility_memberships' AND r.user_id = v_target_user_id THEN '/notifications'
      WHEN NEW.table_name IN ('user_roles', 'user_permission_overrides', 'profiles') AND r.user_id = v_target_user_id THEN '/profile'
      WHEN NEW.table_name = 'profiles' AND r.user_id <> v_target_user_id THEN '/users'
      WHEN NEW.table_name = 'facilities' AND r.user_id <> NEW.changed_by THEN '/notifications'
      ELSE v_action_url
    END,
    jsonb_build_object('audit_action', NEW.action, 'audit_log_id', NEW.id),
    NEW.id
  FROM recipients r
  JOIN auth.users u ON u.id = r.user_id
  WHERE r.user_id IS NOT NULL
  ON CONFLICT (user_id, source_audit_log_id)
    WHERE source_audit_log_id IS NOT NULL
  DO NOTHING;

  RETURN NEW;
END;
$function$; THEN
      v_target_user_id := v_target_text::uuid;
    END IF;

    SELECT nullif(trim(p.full_name), '')
      INTO v_actor_name
      FROM public.profiles p
     WHERE p.id = NEW.changed_by;
    v_actor_name := coalesce(v_actor_name, 'CareFlow automation');

    WITH recipients AS (
      -- Explicit subject and actor.
      SELECT v_target_user_id AS user_id
       WHERE v_target_user_id IS NOT NULL
      UNION
      SELECT NEW.changed_by
       WHERE NEW.changed_by IS NOT NULL
      UNION
      -- Only active supervisors of this exact department with active facility
      -- memberships. No other department or facility member is eligible.
      SELECT dm.user_id
        FROM public.department_memberships dm
        JOIN public.facility_memberships fm
          ON fm.id = dm.facility_membership_id
         AND fm.facility_id = dm.facility_id
         AND fm.user_id = dm.user_id
       WHERE v_department_id IS NOT NULL
         AND dm.department_id = v_department_id
         AND dm.facility_id = v_facility_id
         AND dm.active = true
         AND dm.is_supervisor = true
         AND fm.status = 'active'
      UNION
      -- System administrators are included as the oversight audience.
      SELECT ur.user_id
        FROM public.user_roles ur
       WHERE ur.role::text IN ('superuser', 'admin')
    )
    INSERT INTO public.notifications (
      user_id, title, message, read, created_at, category, entity_type,
      entity_id, facility_id, actor_id, action_url, metadata, source_audit_log_id
    )
    SELECT
      r.user_id,
      'Department access activity',
      'A department access change was recorded by ' || v_actor_name || '.',
      false,
      coalesce(NEW.changed_at, now()),
      'administration',
      NEW.table_name,
      NEW.record_id,
      v_facility_id,
      NEW.changed_by,
      '/department-access',
      jsonb_build_object('audit_action', NEW.action, 'audit_log_id', NEW.id),
      NEW.id
    FROM recipients r
    JOIN auth.users u ON u.id = r.user_id
    WHERE r.user_id IS NOT NULL
    ON CONFLICT (user_id, source_audit_log_id)
      WHERE source_audit_log_id IS NOT NULL
    DO NOTHING;

    RETURN NEW;
  END IF;
  IF NEW.table_name IN (
    'notifications', 'audit_logs', 'preauth_versions',
    'preauthorization_versions', 'claim_case_events',
    'settlement_exception_audit_events', 'preauth_email_log',
    'claim_diagnosis_assistant'
  ) OR (NEW.table_name = 'facilities' AND NEW.action IN ('create', 'update_provisional_wht_rate'))
    OR (NEW.table_name = 'facility_memberships' AND NEW.action IN ('upsert', 'suspend')) THEN
    RETURN NEW;
  END IF;

  v_facility_text := coalesce(
    v_payload->>'facility_id',
    NEW.new_data->>'facility_id',
    NEW.old_data->>'facility_id',
    CASE WHEN NEW.table_name = 'facilities' THEN NEW.record_id END
  );
  IF v_facility_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_facility_id := v_facility_text::uuid;
  END IF;

  -- Pre-authorization child records inherit facility scope from their parent.
  IF v_facility_id IS NULL
     AND v_payload->>'preauth_id' ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
     AND NEW.table_name IN (
       'preauth_items', 'preauth_submissions', 'preauth_email_log',
       'preauth_handoff_log', 'preauth_versions', 'preauthorization_versions'
     ) THEN
    SELECT p.facility_id INTO v_facility_id
      FROM public.pre_authorizations p
     WHERE p.id = (v_payload->>'preauth_id')::uuid;
  END IF;

  v_target_text := coalesce(
    v_payload->>'user_id',
    v_payload->>'created_by',
    v_payload->>'assigned_to',
    v_payload->>'owner_id',
    v_payload->>'approved_by',
    v_payload->>'recipient_id',
    v_payload->>'prepared_by',
    v_payload->>'submitted_by',
    v_payload->>'edited_by',
    CASE WHEN NEW.table_name = 'profiles' THEN NEW.record_id END
  );
  IF v_target_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_target_user_id := v_target_text::uuid;
  END IF;
  v_role_text := coalesce(v_payload->>'role', NEW.new_data->>'role', NEW.old_data->>'role');

  SELECT nullif(trim(p.full_name), '')
    INTO v_actor_name
    FROM public.profiles p
   WHERE p.id = NEW.changed_by;
  v_actor_name := coalesce(v_actor_name, 'A CareFlow user');

  v_entity_label := CASE NEW.table_name
    WHEN 'claims' THEN 'Claim'
    WHEN 'payments' THEN 'Payment'
    WHEN 'withholding_tax' THEN 'Withholding-tax record'
    WHEN 'claims_settlement_periods' THEN 'Settlement period'
    WHEN 'claims_settlement_remittances' THEN 'Settlement remittance'
    WHEN 'claims_settlement_receipt_months' THEN 'Settlement receipt month'
    WHEN 'settlement_exceptions' THEN 'Settlement exception'
    WHEN 'claim_cases' THEN 'Claim case'
    WHEN 'pre_authorizations' THEN 'Pre-authorization'
    WHEN 'preauthorization_submissions' THEN 'Prepared pre-authorization document'
    WHEN 'preauth_handoff_log' THEN 'Prepared document handoff'
    WHEN 'preauth_document_registry' THEN 'Prepared document'
    WHEN 'claim_diagnosis_drafts' THEN 'Claim diagnosis draft'
    WHEN 'patients' THEN 'Patient record'
    WHEN 'insurance_companies' THEN 'Insurance company'
    WHEN 'client_companies' THEN 'Client company'
    WHEN 'doctors' THEN 'Doctor record'
    WHEN 'procedures' THEN 'Procedure'
    WHEN 'ledger_entries' THEN 'Ledger entry'
    WHEN 'facilities' THEN 'Facility'
    WHEN 'facility_memberships' THEN 'Facility membership'
    WHEN 'user_roles' THEN 'User access role'
    WHEN 'user_permission_overrides' THEN 'User permission'
    WHEN 'app_permissions' THEN 'Permission catalogue entry'
    WHEN 'role_permissions' THEN 'Role permission'
    WHEN 'profiles' THEN 'User profile'
    WHEN 'chat_messages' THEN 'Chat message'
    WHEN 'system_settings' THEN 'System setting'
    ELSE initcap(replace(NEW.table_name, '_', ' '))
  END;

  v_action_label := CASE
    WHEN NEW.action ILIKE '%insert%' OR NEW.action ILIKE '%create%' THEN 'created'
    WHEN NEW.action ILIKE '%delete%' OR NEW.action ILIKE '%remove%' THEN 'removed'
    WHEN NEW.action ILIKE '%suspend%' THEN 'suspended'
    WHEN NEW.action ILIKE '%reverse%' THEN 'reversed'
    ELSE 'updated'
  END;

  v_category := CASE
    WHEN NEW.table_name IN (
      'claims', 'claim_cases', 'settlement_exceptions', 'pre_authorizations',
      'preauthorization_submissions', 'preauth_handoff_log', 'claim_diagnosis_drafts'
    ) THEN 'claims'
    WHEN NEW.table_name IN (
      'payments', 'withholding_tax', 'claims_settlement_periods',
      'claims_settlement_remittances', 'claims_settlement_receipt_months', 'ledger_entries'
    ) THEN 'finance'
    WHEN NEW.table_name = 'chat_messages' THEN 'communication'
    WHEN NEW.table_name IN (
      'facilities', 'facility_memberships', 'system_settings', 'user_roles',
      'user_permission_overrides', 'app_permissions', 'role_permissions', 'profiles'
    ) THEN 'administration'
    ELSE 'activity'
  END;

  v_action_url := CASE
    WHEN NEW.table_name = 'claims' THEN '/claims'
    WHEN NEW.table_name = 'claim_cases' THEN '/claims/cases'
    WHEN NEW.table_name IN (
      'payments', 'claims_settlement_periods', 'claims_settlement_remittances',
      'claims_settlement_receipt_months', 'settlement_exceptions'
    ) THEN '/claims/settlements'
    WHEN NEW.table_name = 'withholding_tax' THEN '/withholding-tax'
    WHEN NEW.table_name IN (
      'pre_authorizations', 'preauthorization_submissions', 'preauth_submissions',
      'preauth_items', 'preauth_document_registry', 'preauth_handoff_log'
    ) THEN '/pre-auth'
    WHEN NEW.table_name = 'claim_diagnosis_drafts' THEN '/claims/diagnosis-assistant'
    WHEN NEW.table_name IN ('patients', 'client_companies', 'preauth_client_suggestions') THEN '/clients'
    WHEN NEW.table_name = 'doctors' THEN '/doctors'
    WHEN NEW.table_name = 'procedures' THEN '/procedures'
    WHEN NEW.table_name = 'diagnosis_codes' THEN '/diagnosis-codes'
    WHEN NEW.table_name = 'preauth_catalog_items' THEN '/catalog'
    WHEN NEW.table_name = 'procedure_templates' THEN '/templates'
    WHEN NEW.table_name = 'preauth_insurer_tariffs' THEN '/insurance'
    WHEN NEW.table_name = 'insurance_companies' THEN '/insurance'
    WHEN NEW.table_name = 'ledger_entries' THEN '/ledger'
    WHEN NEW.table_name IN ('facilities', 'facility_memberships') THEN '/facilities'
    WHEN NEW.table_name IN ('user_roles', 'user_permission_overrides', 'app_permissions', 'role_permissions') THEN '/users'
    WHEN NEW.table_name = 'profiles' THEN '/profile'
    WHEN NEW.table_name = 'chat_messages' THEN '/chat'
    WHEN NEW.table_name = 'system_settings' THEN '/settings'
    ELSE '/audit-trail'
  END;

  WITH recipients AS (
    SELECT fm.user_id
      FROM public.facility_memberships fm
     WHERE v_facility_id IS NOT NULL
       AND fm.facility_id = v_facility_id
       AND fm.status = 'active'
       AND NEW.table_name <> 'facility_memberships'
    UNION
    SELECT v_target_user_id WHERE v_target_user_id IS NOT NULL
    UNION
    SELECT ur.user_id
      FROM public.user_roles ur
     WHERE v_facility_id IS NULL
       AND (
         (NEW.table_name IN (
           'claims', 'claim_cases', 'settlement_exceptions', 'pre_authorizations',
           'preauthorization_submissions', 'preauth_handoff_log',
           'claim_diagnosis_drafts', 'patients', 'preauth_items',
           'preauth_document_registry'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','claims_officer','auditor']))
         OR
         (NEW.table_name IN (
           'payments', 'withholding_tax', 'claims_settlement_periods',
           'claims_settlement_remittances', 'claims_settlement_receipt_months', 'ledger_entries'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','accounts_officer','auditor']))
         OR
         (NEW.table_name IN (
           'insurance_companies', 'client_companies', 'doctors', 'procedures',
           'diagnosis_codes', 'preauth_catalog_items', 'preauth_insurer_tariffs',
           'procedure_templates'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin','claims_officer','data_entry_officer']))
         OR
         (NEW.table_name IN (
           'system_settings', 'user_roles', 'user_permission_overrides',
           'app_permissions', 'profiles'
         ) AND ur.role::text = ANY(ARRAY['superuser','admin']))
         OR
         (NEW.table_name = 'role_permissions' AND ur.role::text = v_role_text)
       )
    UNION
    SELECT NEW.changed_by WHERE NEW.changed_by IS NOT NULL
  )
  INSERT INTO public.notifications (
    user_id, title, message, read, created_at, category, entity_type,
    entity_id, facility_id, actor_id, action_url, metadata, source_audit_log_id
  )
  SELECT
    r.user_id,
    v_entity_label || ' ' || initcap(v_action_label),
    v_entity_label || ' was ' || v_action_label || ' by ' || v_actor_name || '.',
    false,
    coalesce(NEW.changed_at, now()),
    v_category,
    NEW.table_name,
    NEW.record_id,
    v_facility_id,
    NEW.changed_by,
    CASE
      WHEN NEW.table_name = 'facility_memberships' AND r.user_id = v_target_user_id THEN '/notifications'
      WHEN NEW.table_name IN ('user_roles', 'user_permission_overrides', 'profiles') AND r.user_id = v_target_user_id THEN '/profile'
      WHEN NEW.table_name = 'profiles' AND r.user_id <> v_target_user_id THEN '/users'
      WHEN NEW.table_name = 'facilities' AND r.user_id <> NEW.changed_by THEN '/notifications'
      ELSE v_action_url
    END,
    jsonb_build_object('audit_action', NEW.action, 'audit_log_id', NEW.id),
    NEW.id
  FROM recipients r
  JOIN auth.users u ON u.id = r.user_id
  WHERE r.user_id IS NOT NULL
  ON CONFLICT (user_id, source_audit_log_id)
    WHERE source_audit_log_id IS NOT NULL
  DO NOTHING;

  RETURN NEW;
END;
$function$;

COMMENT ON FUNCTION security_internal.write_department_audit_event(text,text,text,uuid,uuid,text,text) IS
  'Writes a redacted department audit event with its authoritative facility scope for recipient routing.';
COMMENT ON FUNCTION security_internal.notify_from_audit_log() IS
  'Routes department audit events only to the subject, actor, exact-department active supervisors and system administrators; other events retain the generic routing contract.';
