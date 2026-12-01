-- Avoid evaluating public.facilities RLS from Storage object policies.
-- This SECURITY DEFINER predicate checks both facility activation and the
-- caller's active membership without exposing facility rows to Storage RLS.
CREATE OR REPLACE FUNCTION security_internal.user_has_active_facility_folder_access(
  p_facility_folder TEXT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
      FROM public.facilities f
      JOIN public.facility_memberships fm
        ON fm.facility_id = f.id
     WHERE f.id::TEXT = p_facility_folder
       AND f.active = TRUE
       AND fm.user_id = (SELECT auth.uid())
       AND fm.status = 'active'
  );
$$;

REVOKE ALL ON FUNCTION security_internal.user_has_active_facility_folder_access(TEXT)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.user_has_active_facility_folder_access(TEXT)
  TO authenticated;

DROP POLICY IF EXISTS facility_logos_member_upload ON storage.objects;
CREATE POLICY facility_logos_member_upload
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'facility-logos'
    AND security_internal.user_has_active_facility_folder_access(
      (storage.foldername(name))[1]
    )
    AND security_internal.current_user_has_permission('settings.manage')
  );

DROP POLICY IF EXISTS facility_logos_member_update ON storage.objects;
CREATE POLICY facility_logos_member_update
  ON storage.objects FOR UPDATE TO authenticated
  USING (
    bucket_id = 'facility-logos'
    AND security_internal.user_has_active_facility_folder_access(
      (storage.foldername(name))[1]
    )
    AND security_internal.current_user_has_permission('settings.manage')
  )
  WITH CHECK (
    bucket_id = 'facility-logos'
    AND security_internal.user_has_active_facility_folder_access(
      (storage.foldername(name))[1]
    )
    AND security_internal.current_user_has_permission('settings.manage')
  );

DROP POLICY IF EXISTS facility_logos_member_delete ON storage.objects;
CREATE POLICY facility_logos_member_delete
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'facility-logos'
    AND security_internal.user_has_active_facility_folder_access(
      (storage.foldername(name))[1]
    )
    AND security_internal.current_user_has_permission('settings.manage')
  );
