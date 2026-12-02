-- Contract tests for facility-specific letterhead settings and logo storage.
DO $test$
DECLARE
  v_get regprocedure := 'public.get_facility_letterhead_settings(uuid)'::regprocedure;
  v_save regprocedure := 'public.save_facility_letterhead_settings(uuid,jsonb)'::regprocedure;
  v_get_definition TEXT;
  v_save_definition TEXT;
  v_bucket storage.buckets%ROWTYPE;
  v_policy pg_policies%ROWTYPE;
  v_policy_name TEXT;
BEGIN
  IF NOT has_function_privilege('authenticated', v_get, 'EXECUTE')
     OR has_function_privilege('anon', v_get, 'EXECUTE')
     OR NOT has_function_privilege('authenticated', v_save, 'EXECUTE')
     OR has_function_privilege('anon', v_save, 'EXECUTE') THEN
    RAISE EXCEPTION 'Facility letterhead RPCs must be executable by authenticated users only';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_proc
     WHERE oid = v_get
       AND prosecdef
       AND coalesce(proconfig @> ARRAY['search_path=""'], false)
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_proc
     WHERE oid = v_save
       AND prosecdef
       AND coalesce(proconfig @> ARRAY['search_path=""'], false)
  ) THEN
    RAISE EXCEPTION 'Facility letterhead RPCs must be SECURITY DEFINER with empty search_path';
  END IF;

  SELECT pg_get_functiondef(v_get) INTO v_get_definition;
  SELECT pg_get_functiondef(v_save) INTO v_save_definition;
  IF position('user_has_facility_access' IN v_get_definition) = 0
     OR position('settings.manage' IN v_get_definition) = 0
     OR position('reports.read' IN v_get_definition) = 0
     OR position('user_has_facility_access' IN v_save_definition) = 0
     OR position('settings.manage' IN v_save_definition) = 0
     OR position('jsonb_object_keys' IN v_save_definition) = 0
     OR position('provider_name' IN v_save_definition) = 0 THEN
    RAISE EXCEPTION 'Facility letterhead RPCs must enforce facility membership, document/settings permissions and an allowlisted settings payload';
  END IF;

  SELECT * INTO v_bucket FROM storage.buckets WHERE id = 'facility-logos';
  IF v_bucket.id IS NULL
     OR NOT v_bucket.public
     OR v_bucket.file_size_limit IS DISTINCT FROM 2097152
     OR v_bucket.allowed_mime_types IS DISTINCT FROM ARRAY['image/png','image/jpeg','image/webp']::text[] THEN
    RAISE EXCEPTION 'Facility logo bucket must be public, limited to 2 MiB and restricted to PNG/JPEG/WebP';
  END IF;

  SELECT * INTO v_policy FROM pg_policies
   WHERE schemaname = 'storage'
     AND tablename = 'objects'
     AND policyname = 'facility_logos_public_read';
  IF v_policy.policyname IS NULL
     OR v_policy.cmd <> 'SELECT'
     OR NOT ('public' = ANY(v_policy.roles))
     OR position('facility-logos' IN coalesce(v_policy.qual, '')) = 0 THEN
    RAISE EXCEPTION 'Public logo read policy must be restricted to the facility-logos bucket';
  END IF;

  FOREACH v_policy_name IN ARRAY ARRAY[
    'facility_logos_member_upload',
    'facility_logos_member_update',
    'facility_logos_member_delete'
  ]
  LOOP
    SELECT * INTO v_policy FROM pg_policies
     WHERE schemaname = 'storage'
       AND tablename = 'objects'
       AND policyname = v_policy_name;
    IF v_policy.policyname IS NULL
       OR NOT ('authenticated' = ANY(v_policy.roles))
       OR position('facility-logos' IN coalesce(v_policy.qual, '') || ' ' || coalesce(v_policy.with_check, '')) = 0
       OR position('user_has_active_facility_folder_access' IN coalesce(v_policy.qual, '') || ' ' || coalesce(v_policy.with_check, '')) = 0
       OR position('settings.manage' IN coalesce(v_policy.qual, '') || ' ' || coalesce(v_policy.with_check, '')) = 0
       OR position('user_has_active_facility_folder_access' IN coalesce(v_policy.qual, '') || ' ' || coalesce(v_policy.with_check, '')) = 0 THEN
      RAISE EXCEPTION 'Facility logo policy % must enforce bucket, facility path, membership and settings permission', v_policy_name;
    END IF;
  END LOOP;
END;
$test$;


-- Assert the policy boundary independently for each Storage operation. Combining
-- USING and WITH CHECK into one string can hide a missing UPDATE postcondition.
DO $storage_policy_boundaries$
DECLARE
  v_upload pg_policies%ROWTYPE;
  v_update pg_policies%ROWTYPE;
  v_delete pg_policies%ROWTYPE;
  v_public_read pg_policies%ROWTYPE;
  v_using text;
  v_check text;
BEGIN
  SELECT * INTO v_upload FROM pg_policies
   WHERE schemaname = 'storage' AND tablename = 'objects'
     AND policyname = 'facility_logos_member_upload';
  SELECT * INTO v_update FROM pg_policies
   WHERE schemaname = 'storage' AND tablename = 'objects'
     AND policyname = 'facility_logos_member_update';
  SELECT * INTO v_delete FROM pg_policies
   WHERE schemaname = 'storage' AND tablename = 'objects'
     AND policyname = 'facility_logos_member_delete';
  SELECT * INTO v_public_read FROM pg_policies
   WHERE schemaname = 'storage' AND tablename = 'objects'
     AND policyname = 'facility_logos_public_read';

  IF v_upload.cmd <> 'INSERT' OR v_update.cmd <> 'UPDATE'
     OR v_delete.cmd <> 'DELETE' OR v_public_read.cmd <> 'SELECT' THEN
    RAISE EXCEPTION 'Facility logo policies must use INSERT, UPDATE, DELETE and SELECT respectively';
  END IF;

  v_check := coalesce(v_upload.with_check, '');
  IF position('bucket_id' IN v_check) = 0
     OR position('facility-logos' IN v_check) = 0
     OR position('user_has_active_facility_folder_access' IN v_check) = 0
     OR position('user_has_active_facility_folder_access' IN v_check) = 0
     OR position('settings.manage' IN v_check) = 0 THEN
    RAISE EXCEPTION 'Logo upload must validate the destination facility folder, active membership and settings permission';
  END IF;

  v_using := coalesce(v_update.qual, '');
  v_check := coalesce(v_update.with_check, '');
  IF position('facility-logos' IN v_using) = 0
     OR position('user_has_active_facility_folder_access' IN v_using) = 0
     OR position('user_has_active_facility_folder_access' IN v_using) = 0
     OR position('settings.manage' IN v_using) = 0
     OR position('facility-logos' IN v_check) = 0
     OR position('user_has_active_facility_folder_access' IN v_check) = 0
     OR position('user_has_active_facility_folder_access' IN v_check) = 0
     OR position('settings.manage' IN v_check) = 0 THEN
    RAISE EXCEPTION 'Logo update must validate both the existing object and the resulting object path';
  END IF;

  v_using := coalesce(v_delete.qual, '');
  IF position('facility-logos' IN v_using) = 0
     OR position('user_has_active_facility_folder_access' IN v_using) = 0
     OR position('user_has_active_facility_folder_access' IN v_using) = 0
     OR position('settings.manage' IN v_using) = 0 THEN
    RAISE EXCEPTION 'Logo deletion must be restricted to the member facility folder';
  END IF;

  IF position('facility-logos' IN coalesce(v_public_read.qual, '')) = 0
     OR position('facility-logos' IN coalesce(v_public_read.with_check, '')) > 0 THEN
    RAISE EXCEPTION 'Public logo reads must be limited to the public logo bucket and must not create a write path';
  END IF;
END;
$storage_policy_boundaries$;
