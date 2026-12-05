-- Persist document-specific letterhead layouts inside the existing facility settings.
-- The organisation identity and shared letterhead defaults remain the parent profile.
-- This migration changes source only until separately reviewed and released.

CREATE OR REPLACE FUNCTION public.get_facility_letterhead_settings(p_facility_id UUID)
RETURNS TABLE (key TEXT, value TEXT)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_settings JSONB;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required to read facility letterhead settings.'
      USING ERRCODE = '42501';
  END IF;
  IF p_facility_id IS NULL OR NOT security_internal.user_has_facility_access(p_facility_id) THEN
    RAISE EXCEPTION 'Active membership in the selected facility is required.'
      USING ERRCODE = '42501';
  END IF;
  IF NOT (
    security_internal.current_user_has_permission('settings.manage')
    OR security_internal.current_user_has_permission('reports.read')
    OR security_internal.current_user_has_permission('ledger.read')
    OR security_internal.current_user_has_permission('claims.read')
    OR security_internal.current_user_has_permission('preauth.read')
  ) THEN
    RAISE EXCEPTION 'Document or settings access is required to read letterhead settings.'
      USING ERRCODE = '42501';
  END IF;

  SELECT COALESCE(f.settings->'letterhead', '{}'::JSONB)
    INTO v_settings
    FROM public.facilities f
   WHERE f.id = p_facility_id
     AND f.active = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The selected facility is unavailable.'
      USING ERRCODE = 'P0002';
  END IF;

  RETURN QUERY
  SELECT allowed.setting_key,
         COALESCE(NULLIF(v_settings->>allowed.setting_key, ''), global_setting.value)
    FROM unnest(ARRAY[
      'provider_name','provider_address','provider_phone','provider_email','logo_url',
      'letterhead_accent','letterhead_style','letterhead_footer_note',
      'letterhead_show_banking','banking_partners','document_letterhead_profiles'
    ]::TEXT[]) AS allowed(setting_key)
    LEFT JOIN public.system_settings global_setting
      ON global_setting.key = allowed.setting_key
     AND allowed.setting_key <> 'document_letterhead_profiles'
   WHERE COALESCE(NULLIF(v_settings->>allowed.setting_key, ''), global_setting.value) IS NOT NULL
   ORDER BY allowed.setting_key;
END;
$$;

CREATE OR REPLACE FUNCTION public.save_facility_letterhead_settings(
  p_facility_id UUID,
  p_settings JSONB
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_key TEXT;
  v_layout_key TEXT;
  v_profile JSONB;
  v_layout JSONB;
  v_profiles JSONB;
  v_document_type TEXT;
  v_seen_types TEXT[] := ARRAY[]::TEXT[];
  v_facility_settings JSONB;
  v_changed_keys JSONB;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required to save facility letterhead settings.'
      USING ERRCODE = '42501';
  END IF;
  IF p_facility_id IS NULL OR NOT security_internal.user_has_facility_access(p_facility_id) THEN
    RAISE EXCEPTION 'Active membership in the selected facility is required.'
      USING ERRCODE = '42501';
  END IF;
  IF NOT security_internal.current_user_has_permission('settings.manage') THEN
    RAISE EXCEPTION 'Settings management permission is required to change company letterhead.'
      USING ERRCODE = '42501';
  END IF;
  IF p_settings IS NULL OR jsonb_typeof(p_settings) <> 'object' THEN
    RAISE EXCEPTION 'Letterhead settings must be provided as a JSON object.'
      USING ERRCODE = '22023';
  END IF;

  FOR v_key IN SELECT jsonb_object_keys(p_settings)
  LOOP
    IF v_key <> ALL (ARRAY[
      'provider_name','provider_address','provider_phone','provider_email','logo_url',
      'letterhead_accent','letterhead_style','letterhead_footer_note',
      'letterhead_show_banking','banking_partners','document_letterhead_profiles'
    ]::TEXT[]) THEN
      RAISE EXCEPTION 'Unsupported letterhead setting: %', v_key USING ERRCODE = '22023';
    END IF;
    IF jsonb_typeof(p_settings->v_key) <> 'string' THEN
      RAISE EXCEPTION 'Letterhead setting % must be stored as a string.', v_key USING ERRCODE = '22023';
    END IF;
  END LOOP;

  IF length(COALESCE(p_settings->>'provider_name','')) > 200
     OR length(COALESCE(p_settings->>'provider_address','')) > 500
     OR length(COALESCE(p_settings->>'provider_phone','')) > 60
     OR length(COALESCE(p_settings->>'provider_email','')) > 254
     OR length(COALESCE(p_settings->>'logo_url','')) > 2048
     OR length(COALESCE(p_settings->>'letterhead_footer_note','')) > 500 THEN
    RAISE EXCEPTION 'A letterhead field exceeds its maximum allowed length.'
      USING ERRCODE = '22023';
  END IF;
  IF p_settings ? 'letterhead_accent'
     AND (p_settings->>'letterhead_accent') !~ '^#[0-9A-Fa-f]{6}$' THEN
    RAISE EXCEPTION 'Letterhead accent must be a six-digit hexadecimal colour.'
      USING ERRCODE = '22023';
  END IF;
  IF p_settings ? 'letterhead_style'
     AND p_settings->>'letterhead_style' NOT IN ('bar','rule','minimal') THEN
    RAISE EXCEPTION 'Unsupported letterhead style.' USING ERRCODE = '22023';
  END IF;
  IF p_settings ? 'letterhead_show_banking'
     AND p_settings->>'letterhead_show_banking' NOT IN ('true','false') THEN
    RAISE EXCEPTION 'Show banking must be true or false.' USING ERRCODE = '22023';
  END IF;

  IF p_settings ? 'banking_partners' THEN
    BEGIN
      v_profiles := (p_settings->>'banking_partners')::JSONB;
    EXCEPTION WHEN invalid_text_representation THEN
      RAISE EXCEPTION 'Banking partners must be valid JSON.' USING ERRCODE = '22023';
    END;
    IF jsonb_typeof(v_profiles) IS DISTINCT FROM 'array' THEN
      RAISE EXCEPTION 'Banking partners must be a JSON array.' USING ERRCODE = '22023';
    END IF;
    IF jsonb_array_length(v_profiles) > 10 THEN
      RAISE EXCEPTION 'Banking partners cannot contain more than ten entries.'
        USING ERRCODE = '22023';
    END IF;
  END IF;

  IF p_settings ? 'document_letterhead_profiles' THEN
    BEGIN
      v_profiles := (p_settings->>'document_letterhead_profiles')::JSONB;
    EXCEPTION WHEN invalid_text_representation THEN
      RAISE EXCEPTION 'Document letterhead profiles must contain valid JSON.'
        USING ERRCODE = '22023';
    END;

    IF jsonb_typeof(v_profiles) IS DISTINCT FROM 'array' THEN
      RAISE EXCEPTION 'Document letterhead profiles must be a JSON array.'
        USING ERRCODE = '22023';
    END IF;
    IF jsonb_array_length(v_profiles) > 5 THEN
      RAISE EXCEPTION 'Document letterhead profiles cannot contain more than five entries.'
        USING ERRCODE = '22023';
    END IF;

    FOR v_profile IN SELECT value FROM jsonb_array_elements(v_profiles)
    LOOP
      IF jsonb_typeof(v_profile) <> 'object' THEN
        RAISE EXCEPTION 'Each document letterhead profile must be an object.'
          USING ERRCODE = '22023';
      END IF;

      IF jsonb_typeof(v_profile->'document_type') IS DISTINCT FROM 'string' THEN
        RAISE EXCEPTION 'Each document profile requires a document_type.'
          USING ERRCODE = '22023';
      END IF;

      IF EXISTS (
        SELECT 1
          FROM jsonb_object_keys(v_profile) AS profile_key(key)
         WHERE profile_key.key <> ALL (ARRAY['document_type','label','layout']::TEXT[])
      ) THEN
        RAISE EXCEPTION 'Unsupported document letterhead profile field.'
          USING ERRCODE = '22023';
      END IF;
      v_document_type := v_profile->>'document_type';
      IF v_document_type <> ALL (ARRAY[
        'preauthorization','claims_schedule','statement_of_account','wht_tax_schedule','other_reports'
      ]::TEXT[]) THEN
        RAISE EXCEPTION 'Unsupported document letterhead type: %', v_document_type
          USING ERRCODE = '22023';
      END IF;
      IF v_document_type = ANY(v_seen_types) THEN
        RAISE EXCEPTION 'Duplicate document letterhead type: %', v_document_type
          USING ERRCODE = '22023';
      END IF;
      v_seen_types := array_append(v_seen_types, v_document_type);

      IF v_profile ? 'label' AND jsonb_typeof(v_profile->'label') <> 'string' THEN
        RAISE EXCEPTION 'Document profile labels must be strings.' USING ERRCODE = '22023';
      END IF;
      IF length(COALESCE(v_profile->>'label','')) > 60 THEN
        RAISE EXCEPTION 'Document profile labels cannot exceed 60 characters.'
          USING ERRCODE = '22023';
      END IF;
      IF v_profile ? 'layout' AND jsonb_typeof(v_profile->'layout') IS DISTINCT FROM 'object' THEN
        RAISE EXCEPTION 'Document profile layout must be an object.' USING ERRCODE = '22023';
      END IF;

      v_layout := COALESCE(v_profile->'layout', '{}'::JSONB);
      FOR v_layout_key IN SELECT jsonb_object_keys(v_layout)
      LOOP
        IF v_layout_key <> ALL (ARRAY[
          'logo_position','logo_width_mm','header_alignment','title_alignment',
          'title_position','header_spacing_mm','header_columns','footer_columns','show_separator'
        ]::TEXT[]) THEN
          RAISE EXCEPTION 'Unsupported document letterhead layout field: %', v_layout_key
            USING ERRCODE = '22023';
        END IF;
      END LOOP;

      IF v_layout ? 'logo_position'
         AND (jsonb_typeof(v_layout->'logo_position') <> 'string'
           OR v_layout->>'logo_position' NOT IN ('left','right','top-center')) THEN
        RAISE EXCEPTION 'Unsupported document profile logo position.' USING ERRCODE = '22023';
      END IF;
      IF v_layout ? 'logo_width_mm' THEN
        IF jsonb_typeof(v_layout->'logo_width_mm') IS DISTINCT FROM 'number' THEN
          RAISE EXCEPTION 'Document profile logo width must be numeric.' USING ERRCODE = '22023';
        END IF;
        IF (v_layout->>'logo_width_mm')::NUMERIC NOT BETWEEN 12 AND 50 THEN
          RAISE EXCEPTION 'Document profile logo width must be between 12 and 50 mm.'
            USING ERRCODE = '22023';
        END IF;
      END IF;
      IF v_layout ? 'header_alignment'
         AND (jsonb_typeof(v_layout->'header_alignment') <> 'string'
           OR v_layout->>'header_alignment' NOT IN ('left','center','right')) THEN
        RAISE EXCEPTION 'Unsupported document profile header alignment.' USING ERRCODE = '22023';
      END IF;
      IF v_layout ? 'title_alignment'
         AND (jsonb_typeof(v_layout->'title_alignment') <> 'string'
           OR v_layout->>'title_alignment' NOT IN ('left','center','right')) THEN
        RAISE EXCEPTION 'Unsupported document profile title alignment.' USING ERRCODE = '22023';
      END IF;
      IF v_layout ? 'title_position'
         AND (jsonb_typeof(v_layout->'title_position') <> 'string'
           OR v_layout->>'title_position' NOT IN ('below-header','above-header')) THEN
        RAISE EXCEPTION 'Unsupported document profile title position.' USING ERRCODE = '22023';
      END IF;
      IF v_layout ? 'header_spacing_mm' THEN
        IF jsonb_typeof(v_layout->'header_spacing_mm') IS DISTINCT FROM 'number' THEN
          RAISE EXCEPTION 'Document profile header spacing must be numeric.' USING ERRCODE = '22023';
        END IF;
        IF (v_layout->>'header_spacing_mm')::NUMERIC NOT BETWEEN 0 AND 30 THEN
          RAISE EXCEPTION 'Document profile header spacing must be between 0 and 30 mm.'
            USING ERRCODE = '22023';
        END IF;
      END IF;
      IF v_layout ? 'header_columns' THEN
        IF jsonb_typeof(v_layout->'header_columns') IS DISTINCT FROM 'number' THEN
          RAISE EXCEPTION 'Document profile header columns must be numeric.'
            USING ERRCODE = '22023';
        END IF;
        IF (v_layout->>'header_columns')::NUMERIC NOT IN (1,2,3) THEN
          RAISE EXCEPTION 'Document profile header columns must be 1, 2 or 3.'
            USING ERRCODE = '22023';
        END IF;
      END IF;
      IF v_layout ? 'footer_columns' THEN
        IF jsonb_typeof(v_layout->'footer_columns') IS DISTINCT FROM 'number' THEN
          RAISE EXCEPTION 'Document profile footer columns must be numeric.'
            USING ERRCODE = '22023';
        END IF;
        IF (v_layout->>'footer_columns')::NUMERIC NOT IN (1,2,3) THEN
          RAISE EXCEPTION 'Document profile footer columns must be 1, 2 or 3.'
            USING ERRCODE = '22023';
        END IF;
      END IF;
      IF v_layout ? 'show_separator'
         AND jsonb_typeof(v_layout->'show_separator') <> 'boolean' THEN
        RAISE EXCEPTION 'Document profile show_separator must be a boolean.'
          USING ERRCODE = '22023';
      END IF;
    END LOOP;
  END IF;

  -- Lock the facility row so concurrent saves cannot produce misleading audit snapshots.
  SELECT f.settings
    INTO v_facility_settings
    FROM public.facilities f
   WHERE f.id = p_facility_id
     AND f.active = true
   FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The selected facility is unavailable.' USING ERRCODE = 'P0002';
  END IF;

  -- Record only the names of changed settings. Never copy contact details,
  -- banking account numbers or raw profile payloads into the audit log.
  SELECT COALESCE(jsonb_agg(requested.key ORDER BY requested.key), '[]'::JSONB)
    INTO v_changed_keys
    FROM jsonb_object_keys(p_settings) AS requested(key)
   WHERE COALESCE(v_facility_settings->'letterhead', '{}'::JSONB)->requested.key
         IS DISTINCT FROM p_settings->requested.key;

  UPDATE public.facilities f
     SET settings = jsonb_set(
       COALESCE(f.settings, '{}'::JSONB),
       '{letterhead}',
       COALESCE(f.settings->'letterhead', '{}'::JSONB) || p_settings,
       true
     ),
     updated_at = now()
   WHERE f.id = p_facility_id
     AND f.active = true;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The selected facility is unavailable.' USING ERRCODE = 'P0002';
  END IF;

  -- The existing audit-to-notification trigger fans this safe event out to
  -- active members of the facility. Never copy setting values or unrelated data.
  IF jsonb_array_length(v_changed_keys) > 0 THEN
    INSERT INTO public.audit_logs (
      table_name, record_id, action, old_data, new_data, changed_by
    )
    VALUES (
      'facilities',
      p_facility_id::TEXT,
      'update_letterhead_settings',
      jsonb_build_object('facility_id', p_facility_id, 'changed_keys', v_changed_keys),
      jsonb_build_object('facility_id', p_facility_id, 'changed_keys', v_changed_keys),
      auth.uid()
    );
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.get_facility_letterhead_settings(UUID) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.save_facility_letterhead_settings(UUID, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_facility_letterhead_settings(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.save_facility_letterhead_settings(UUID, JSONB) TO authenticated;

COMMENT ON FUNCTION public.get_facility_letterhead_settings(UUID) IS
  'Returns only the approved company letterhead allowlist for a facility member, preferring facility branding over global defaults.';
COMMENT ON FUNCTION public.save_facility_letterhead_settings(UUID, JSONB) IS
  'Allows facility settings managers to update only the validated company letterhead allowlist inside facilities.settings; letterhead changes are audited by key only and routed to facility members.';
