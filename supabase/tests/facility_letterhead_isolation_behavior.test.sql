-- Behavioral tests for facility-scoped letterhead settings RPCs.
-- Runs only in disposable PostgreSQL migration replay; all fixtures roll back.
-- A separate system superuser provisions both facilities; facility users remain
-- ordinary scoped members so global-admin bypass cannot mask isolation defects.
BEGIN;

DO $setup$
DECLARE
  v_user_a UUID := '8a7b1c2d-3e4f-4051-8123-400000000001';
  v_user_b UUID := '8a7b1c2d-3e4f-4051-8123-400000000002';
  v_admin UUID := '8a7b1c2d-3e4f-4051-8123-400000000003';
  v_facility_a UUID;
  v_facility_b UUID;
BEGIN
  INSERT INTO auth.users(
    id,aud,role,email,encrypted_password,email_confirmed_at,
    raw_app_meta_data,raw_user_meta_data,created_at,updated_at
  ) VALUES
    (v_user_a,'authenticated','authenticated','letterhead-a@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (v_user_b,'authenticated','authenticated','letterhead-b@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (v_admin,'authenticated','authenticated','letterhead-admin@example.invalid','test-hash',now(),'{}','{}',now(),now())
  ON CONFLICT (id) DO NOTHING;

  -- Ordinary facility users must not have the global superuser/admin bypass.
  UPDATE public.user_roles SET role='claims_officer'::public.app_role
   WHERE user_id IN (v_user_a,v_user_b);
  UPDATE public.user_roles SET role='superuser'::public.app_role
   WHERE user_id = v_admin;

  PERFORM set_config('request.jwt.claim.sub',v_admin::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_admin,'role','authenticated')::text,true);

  SELECT x.facility_id INTO v_facility_a
    FROM public.create_facility_with_owner(
      'LTRHD-A','Letterhead Isolation A','GH','Africa/Accra','GHS','DD/MM/YYYY'
    ) x;
  SELECT x.facility_id INTO v_facility_b
    FROM public.create_facility_with_owner(
      'LTRHD-B','Letterhead Isolation B','GH','Africa/Accra','GHS','DD/MM/YYYY'
    ) x;

  -- The superuser provisions distinct ordinary owners; the owners themselves
  -- do not receive cross-facility authority.
  PERFORM * FROM public.add_facility_member_by_email(
    v_facility_a,'letterhead-a@example.invalid','owner'
  );
  PERFORM * FROM public.add_facility_member_by_email(
    v_facility_b,'letterhead-b@example.invalid','owner'
  );

  -- Grant only the letterhead settings permission needed by these test users.
  INSERT INTO public.user_permission_overrides(user_id,permission_key,granted)
  VALUES
    (v_user_a,'settings.manage',true),
    (v_user_b,'settings.manage',true)
  ON CONFLICT (user_id,permission_key)
  DO UPDATE SET granted=EXCLUDED.granted,updated_at=now();

  IF v_facility_a IS NULL OR v_facility_b IS NULL OR v_facility_a = v_facility_b THEN
    RAISE EXCEPTION 'Two distinct facility fixtures are required';
  END IF;

  PERFORM set_config('test.letterhead_user_a',v_user_a::text,true);
  PERFORM set_config('test.letterhead_user_b',v_user_b::text,true);
  PERFORM set_config('test.letterhead_facility_a',v_facility_a::text,true);
  PERFORM set_config('test.letterhead_facility_b',v_facility_b::text,true);

  -- Seed a second-facility object as the migration-test owner. Facility A must
  -- not be able to mutate or delete this object through Storage RLS.
  INSERT INTO storage.objects(bucket_id,name,metadata)
  VALUES (
    'facility-logos',
    v_facility_b::text || '/company-logo-seeded.png',
    '{"mimetype":"image/png","size":128}'::jsonb
  );
END
$setup$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.letterhead_user_a'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('test.letterhead_user_a'),'role','authenticated')::text,true);

DO $facility_a$
DECLARE
  v_settings JSONB := jsonb_build_object(
    'provider_name','Facility A Letterhead',
    'provider_address','A Street, Accra',
    'letterhead_style','minimal'
  );
  v_value TEXT;
  v_rejected BOOLEAN := false;
BEGIN
  PERFORM public.save_facility_letterhead_settings(
    current_setting('test.letterhead_facility_a')::UUID,v_settings
  );

  SELECT value INTO v_value
    FROM public.get_facility_letterhead_settings(
      current_setting('test.letterhead_facility_a')::UUID
    )
   WHERE key='provider_name';
  IF v_value IS DISTINCT FROM 'Facility A Letterhead' THEN
    RAISE EXCEPTION 'Facility A did not read back its own letterhead setting';
  END IF;

  BEGIN
    PERFORM public.save_facility_letterhead_settings(
      current_setting('test.letterhead_facility_a')::UUID,
      jsonb_build_object('provider_name','Injected','unexpected_admin_setting','true')
    );
  EXCEPTION WHEN SQLSTATE '22023' THEN
    v_rejected := true;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Facility letterhead RPC accepted a key outside its allowlist';
  END IF;

  v_rejected := false;
  BEGIN
    PERFORM public.get_facility_letterhead_settings(
      current_setting('test.letterhead_facility_b')::UUID
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_rejected := true;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Facility A member read Facility B letterhead settings';
  END IF;

  v_rejected := false;
  BEGIN
    PERFORM public.save_facility_letterhead_settings(
      current_setting('test.letterhead_facility_b')::UUID,
      jsonb_build_object('provider_name','Cross-facility write')
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_rejected := true;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Facility A member changed Facility B letterhead settings';
  END IF;
END
$facility_a$;

-- Storage policies must scope every mutating operation to the facility folder.
-- Public SELECT is intentional because the bucket stores public company logos.
DO $storage_isolation$
DECLARE
  v_rejected BOOLEAN := false;
  v_rows INTEGER := 0;
  v_facility_a TEXT := current_setting('test.letterhead_facility_a');
  v_facility_b TEXT := current_setting('test.letterhead_facility_b');
BEGIN
  IF NOT security_internal.user_has_facility_access(v_facility_a::uuid) THEN
    RAISE EXCEPTION 'Storage fixture lacks active facility membership for Facility A';
  END IF;
  IF NOT security_internal.user_has_active_facility_folder_access(v_facility_a) THEN
    RAISE EXCEPTION 'Storage folder helper did not recognize the caller active in Facility A';
  END IF;
  IF security_internal.user_has_active_facility_folder_access(v_facility_b) THEN
    RAISE EXCEPTION 'Storage folder helper granted Facility A access to Facility B';
  END IF;
  IF NOT security_internal.current_user_has_permission('settings.manage') THEN
    RAISE EXCEPTION 'Storage fixture lacks settings.manage permission for Facility A';
  END IF;
  IF (storage.foldername(v_facility_a || '/company-logo-owned.png'))[1] IS DISTINCT FROM v_facility_a THEN
    RAISE EXCEPTION 'Storage folder parser did not return the expected facility folder: %',
      storage.foldername(v_facility_a || '/company-logo-owned.png');
  END IF;

  INSERT INTO storage.objects(bucket_id,name,metadata)
  VALUES (
    'facility-logos',
    v_facility_a || '/company-logo-owned.png',
    '{"mimetype":"image/png","size":128}'::jsonb
  );

  UPDATE storage.objects
     SET metadata='{"mimetype":"image/png","size":256}'::jsonb
   WHERE bucket_id='facility-logos'
     AND name=v_facility_a || '/company-logo-owned.png';
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 1 THEN
    RAISE EXCEPTION 'Facility A could not update its own logo object';
  END IF;

  v_rejected := false;
  BEGIN
    INSERT INTO storage.objects(bucket_id,name,metadata)
    VALUES (
      'facility-logos',
      v_facility_b || '/company-logo-injected.png',
      '{"mimetype":"image/png","size":128}'::jsonb
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_rejected := true;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'Facility A uploaded a logo into Facility B storage path';
  END IF;

  UPDATE storage.objects
     SET metadata='{"mimetype":"image/png","size":999}'::jsonb
   WHERE bucket_id='facility-logos'
     AND name=v_facility_b || '/company-logo-seeded.png';
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Facility A modified Facility B logo metadata';
  END IF;

  -- Supabase Storage deliberately rejects direct SQL DELETEs from
  -- storage.objects before RLS can evaluate them. Verify the DELETE policy
  -- definition here; actual object deletion must use the Storage API.
  IF NOT EXISTS (
    SELECT 1
      FROM pg_policies
     WHERE schemaname = 'storage'
       AND tablename = 'objects'
       AND policyname = 'facility_logos_member_delete'
       AND cmd = 'DELETE'
       AND qual ILIKE '%user_has_active_facility_folder_access%'
       AND qual ILIKE '%current_user_has_permission%'
  ) THEN
    RAISE EXCEPTION 'Facility logo DELETE policy is missing its facility and permission guards';
  END IF;
END
$storage_isolation$;

-- Facility B can read its own settings, but must never inherit Facility A's
-- facility-specific value through the global-branding fallback.
SELECT set_config('request.jwt.claim.sub',current_setting('test.letterhead_user_b'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('test.letterhead_user_b'),'role','authenticated')::text,true);

DO $facility_b$
DECLARE
  v_value TEXT;
BEGIN
  SELECT value INTO v_value
    FROM public.get_facility_letterhead_settings(
      current_setting('test.letterhead_facility_b')::UUID
    )
   WHERE key='provider_name';
  IF v_value = 'Facility A Letterhead' THEN
    RAISE EXCEPTION 'Facility B received Facility A private letterhead value';
  END IF;
END
$facility_b$;

ROLLBACK;
