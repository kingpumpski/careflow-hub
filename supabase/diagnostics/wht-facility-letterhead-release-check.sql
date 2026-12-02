-- CareFlow Hub: targeted WHT certificate and facility-letterhead release check.
-- READ ONLY. Catalog checks only; no DDL, DML, grants, migration-ledger edits or flag changes.
-- Run against the explicitly confirmed production project. A PASS is structural evidence,
-- not a substitute for behavior tests or the restored-copy migration rehearsal.

WITH checks AS (
  SELECT
    'WHT receipt relation'::text AS area,
    'public.withholding_tax_receipts'::text AS object_name,
    'table exists with RLS enabled'::text AS expected,
    CASE
      WHEN c.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN c.relkind <> 'r' THEN 'BLOCKED_NOT_TABLE'
      WHEN NOT c.relrowsecurity THEN 'BLOCKED_RLS_DISABLED'
      ELSE 'PASS'
    END AS result,
    coalesce(c.relrowsecurity::text, 'missing') AS observed
  FROM (SELECT to_regclass('public.withholding_tax_receipts') AS oid) t
  LEFT JOIN pg_class c ON c.oid = t.oid

  UNION ALL

  SELECT
    'WHT receipt column',
    'public.withholding_tax_receipts.' || required.column_name,
    'required column exists',
    CASE WHEN actual.column_name IS NULL THEN 'BLOCKED_MISSING' ELSE 'PASS' END,
    coalesce(actual.data_type, 'missing')
  FROM (VALUES
    ('facility_id'), ('insurance_company_id'), ('settlement_period_id'),
    ('certificate_reference'), ('certificate_date'), ('received_date'),
    ('tax_amount'), ('notes'), ('journal_entry_id'), ('created_by'), ('created_at')
  ) AS required(column_name)
  LEFT JOIN information_schema.columns actual
    ON actual.table_schema = 'public'
   AND actual.table_name = 'withholding_tax_receipts'
   AND actual.column_name = required.column_name

  UNION ALL

  SELECT
    'WHT receipt uniqueness',
    required.index_name,
    'unique index exists',
    CASE WHEN i.indexname IS NULL THEN 'BLOCKED_MISSING' ELSE 'PASS' END,
    coalesce(i.indexdef, 'missing')
  FROM (VALUES
    ('withholding_tax_receipts_certificate_once'),
    ('withholding_tax_receipts_journal_once')
  ) AS required(index_name)
  LEFT JOIN pg_indexes i
    ON i.schemaname = 'public'
   AND i.tablename = 'withholding_tax_receipts'
   AND i.indexname = required.index_name

  UNION ALL

  SELECT
    'WHT receipt read policy',
    'withholding_tax_receipts_read',
    'authenticated SELECT policy is present',
    CASE
      WHEN p.policyname IS NULL THEN 'BLOCKED_MISSING'
      WHEN p.cmd <> 'SELECT' OR NOT ('authenticated' = ANY(p.roles)) THEN 'BLOCKED_INCOMPATIBLE'
      WHEN position('user_has_facility_access' IN coalesce(p.qual, '')) = 0 THEN 'BLOCKED_FACILITY_SCOPE'
      WHEN position('payments.read' IN coalesce(p.qual, '')) = 0
       AND position('ledger.read' IN coalesce(p.qual, '')) = 0 THEN 'BLOCKED_PERMISSION_SCOPE'
      ELSE 'PASS'
    END,
    coalesce(p.cmd || ' TO ' || array_to_string(p.roles, ','), 'missing')
  FROM (SELECT 1) seed
  LEFT JOIN pg_policies p
    ON p.schemaname = 'public'
   AND p.tablename = 'withholding_tax_receipts'
   AND p.policyname = 'withholding_tax_receipts_read'

  UNION ALL

  SELECT
    'WHT receipt recorder',
    'public.record_withholding_tax_receipt(uuid,text,date,date,numeric,text)',
    'SECURITY DEFINER, empty search_path, authenticated execute, anon denied',
    CASE
      WHEN p.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN NOT p.prosecdef THEN 'BLOCKED_SECURITY_MODE'
      WHEN NOT coalesce(p.proconfig @> ARRAY['search_path=""'], false) THEN 'BLOCKED_SEARCH_PATH'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE') THEN 'BLOCKED_AUTHENTICATED_EXECUTE'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE') THEN 'BLOCKED_ANON_EXECUTE'
      ELSE 'PASS'
    END,
    CASE WHEN p.oid IS NULL THEN 'missing' ELSE
      'security_definer=' || p.prosecdef::text || '; settings=' ||
      coalesce(array_to_string(p.proconfig, ','), '(none)')
    END
  FROM (SELECT to_regprocedure('public.record_withholding_tax_receipt(uuid,text,date,date,numeric,text)') AS oid) target
  LEFT JOIN pg_proc p ON p.oid = target.oid

  UNION ALL

  SELECT
    'Configured WHT rate reader',
    'public.get_configured_withholding_tax_rate(uuid)',
    'SECURITY DEFINER, empty search_path, authenticated execute, anon denied',
    CASE
      WHEN p.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN NOT p.prosecdef THEN 'BLOCKED_SECURITY_MODE'
      WHEN NOT coalesce(p.proconfig @> ARRAY['search_path=""'], false) THEN 'BLOCKED_SEARCH_PATH'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE') THEN 'BLOCKED_AUTHENTICATED_EXECUTE'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE') THEN 'BLOCKED_ANON_EXECUTE'
      ELSE 'PASS'
    END,
    CASE WHEN p.oid IS NULL THEN 'missing' ELSE
      'security_definer=' || p.prosecdef::text || '; settings=' ||
      coalesce(array_to_string(p.proconfig, ','), '(none)')
    END
  FROM (SELECT to_regprocedure('public.get_configured_withholding_tax_rate(uuid)') AS oid) target
  LEFT JOIN pg_proc p ON p.oid = target.oid

  UNION ALL

  SELECT
    'WHT append-only trigger',
    'withholding_tax_receipts_immutable',
    'enabled BEFORE UPDATE OR DELETE trigger exists',
    CASE
      WHEN t.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN t.tgenabled <> 'O' THEN 'BLOCKED_TRIGGER_DISABLED'
      WHEN position('UPDATE' IN upper(pg_get_triggerdef(t.oid, true))) = 0
        OR position('DELETE' IN upper(pg_get_triggerdef(t.oid, true))) = 0
        THEN 'BLOCKED_TRIGGER_EVENT_SCOPE'
      ELSE 'PASS'
    END,
    coalesce(pg_get_triggerdef(t.oid, true), 'missing')
  FROM (SELECT to_regclass('public.withholding_tax_receipts') AS relid) r
  LEFT JOIN pg_trigger t
    ON t.tgrelid = r.relid
   AND t.tgname = 'withholding_tax_receipts_immutable'
   AND NOT t.tgisinternal

  UNION ALL

  SELECT
    'WHT certified journal append-only trigger',
    'certified_wht_ledger_immutable',
    'enabled BEFORE UPDATE OR DELETE trigger exists on ledger_entries',
    CASE
      WHEN t.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN t.tgenabled <> 'O' THEN 'BLOCKED_TRIGGER_DISABLED'
      WHEN position('UPDATE' IN upper(pg_get_triggerdef(t.oid, true))) = 0
        OR position('DELETE' IN upper(pg_get_triggerdef(t.oid, true))) = 0
        THEN 'BLOCKED_TRIGGER_EVENT_SCOPE'
      ELSE 'PASS'
    END,
    coalesce(pg_get_triggerdef(t.oid, true), 'missing')
  FROM (SELECT to_regclass('public.ledger_entries') AS relid) r
  LEFT JOIN pg_trigger t
    ON t.tgrelid = r.relid
   AND t.tgname = 'certified_wht_ledger_immutable'
   AND NOT t.tgisinternal

  UNION ALL

  SELECT
    'WHT receipt direct-write boundary',
    'public.withholding_tax_receipts',
    'authenticated SELECT only; direct INSERT/UPDATE/DELETE denied',
    CASE
      WHEN to_regclass('public.withholding_tax_receipts') IS NULL THEN 'BLOCKED_MISSING'
      WHEN has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'INSERT')
        OR has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'UPDATE')
        OR has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'DELETE')
        THEN 'BLOCKED_DIRECT_WRITE'
      WHEN NOT has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'SELECT')
        THEN 'BLOCKED_READ_GRANT'
      ELSE 'PASS'
    END,
    CASE WHEN to_regclass('public.withholding_tax_receipts') IS NULL THEN 'relation missing' ELSE
      'authenticated SELECT=' || has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'SELECT')::text
        || '; INSERT=' || has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'INSERT')::text
        || '; UPDATE=' || has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'UPDATE')::text
        || '; DELETE=' || has_table_privilege('authenticated', 'public.withholding_tax_receipts', 'DELETE')::text
    END

  UNION ALL

  SELECT
    'Facility letterhead reader',
    'public.get_facility_letterhead_settings(uuid)',
    'SECURITY DEFINER, empty search_path, authenticated execute, anon denied',
    CASE
      WHEN p.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN NOT p.prosecdef THEN 'BLOCKED_SECURITY_MODE'
      WHEN NOT coalesce(p.proconfig @> ARRAY['search_path=""'], false) THEN 'BLOCKED_SEARCH_PATH'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE') THEN 'BLOCKED_AUTHENTICATED_EXECUTE'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE') THEN 'BLOCKED_ANON_EXECUTE'
      ELSE 'PASS'
    END,
    CASE WHEN p.oid IS NULL THEN 'missing' ELSE
      'security_definer=' || p.prosecdef::text || '; settings=' ||
      coalesce(array_to_string(p.proconfig, ','), '(none)')
    END
  FROM (SELECT to_regprocedure('public.get_facility_letterhead_settings(uuid)') AS oid) target
  LEFT JOIN pg_proc p ON p.oid = target.oid

  UNION ALL

  SELECT
    'Facility letterhead saver',
    'public.save_facility_letterhead_settings(uuid,jsonb)',
    'SECURITY DEFINER, empty search_path, authenticated execute, anon denied',
    CASE
      WHEN p.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN NOT p.prosecdef THEN 'BLOCKED_SECURITY_MODE'
      WHEN NOT coalesce(p.proconfig @> ARRAY['search_path=""'], false) THEN 'BLOCKED_SEARCH_PATH'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE') THEN 'BLOCKED_AUTHENTICATED_EXECUTE'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE') THEN 'BLOCKED_ANON_EXECUTE'
      ELSE 'PASS'
    END,
    CASE WHEN p.oid IS NULL THEN 'missing' ELSE
      'security_definer=' || p.prosecdef::text || '; settings=' ||
      coalesce(array_to_string(p.proconfig, ','), '(none)')
    END
  FROM (SELECT to_regprocedure('public.save_facility_letterhead_settings(uuid,jsonb)') AS oid) target
  LEFT JOIN pg_proc p ON p.oid = target.oid

  UNION ALL

  SELECT
    'Facility logo bucket',
    'storage.buckets.facility-logos',
    'public bucket with 2 MiB limit and PNG/JPEG/WebP allowlist',
    CASE
      WHEN b.id IS NULL THEN 'BLOCKED_MISSING'
      WHEN NOT b.public THEN 'BLOCKED_NOT_PUBLIC'
      WHEN b.file_size_limit IS DISTINCT FROM 2097152 THEN 'BLOCKED_SIZE_LIMIT'
      WHEN b.allowed_mime_types IS DISTINCT FROM ARRAY['image/png','image/jpeg','image/webp']::text[]
        THEN 'BLOCKED_MIME_ALLOWLIST'
      ELSE 'PASS'
    END,
    CASE WHEN b.id IS NULL THEN 'missing' ELSE
      'public=' || b.public::text || '; size=' || coalesce(b.file_size_limit::text, 'unlimited') ||
      '; mime=' || coalesce(array_to_string(b.allowed_mime_types, ','), '(unrestricted)')
    END
  FROM (SELECT 1) seed
  LEFT JOIN storage.buckets b ON b.id = 'facility-logos'

  UNION ALL

  SELECT
    'Facility logo policy',
    required.policy_name,
    required.expectation,
    CASE
      WHEN p.policyname IS NULL THEN 'BLOCKED_MISSING'
      WHEN required.policy_name = 'facility_logos_public_read'
        AND (p.cmd <> 'SELECT' OR NOT ('public' = ANY(p.roles))) THEN 'BLOCKED_INCOMPATIBLE'
      WHEN required.policy_name <> 'facility_logos_public_read'
        AND (p.cmd <> required.expected_command OR NOT ('authenticated' = ANY(p.roles))) THEN 'BLOCKED_INCOMPATIBLE'
      WHEN required.policy_name <> 'facility_logos_public_read'
        AND position('user_has_facility_access' IN coalesce(p.qual, '') || ' ' || coalesce(p.with_check, '')) = 0
        THEN 'BLOCKED_FACILITY_SCOPE'
      WHEN required.policy_name <> 'facility_logos_public_read'
        AND position('settings.manage' IN coalesce(p.qual, '') || ' ' || coalesce(p.with_check, '')) = 0
        THEN 'BLOCKED_SETTINGS_PERMISSION'
      ELSE 'PASS'
    END,
    coalesce(p.cmd || ' TO ' || array_to_string(p.roles, ','), 'missing')
  FROM (VALUES
    ('facility_logos_public_read', 'SELECT', 'public SELECT for logo assets'),
    ('facility_logos_member_upload', 'INSERT', 'authenticated facility-member upload'),
    ('facility_logos_member_update', 'UPDATE', 'authenticated facility-member update'),
    ('facility_logos_member_delete', 'DELETE', 'authenticated facility-member delete')
  ) AS required(policy_name, expected_command, expectation)
  LEFT JOIN pg_policies p
    ON p.schemaname = 'storage'
   AND p.tablename = 'objects'
   AND p.policyname = required.policy_name

  UNION ALL

  SELECT
    'Facility logo upload destination boundary',
    'facility_logos_member_upload',
    'INSERT WITH CHECK validates bucket, facility folder, membership and settings.manage',
    CASE
      WHEN p.policyname IS NULL THEN 'BLOCKED_MISSING'
      WHEN p.cmd <> 'INSERT' OR NOT ('authenticated' = ANY(p.roles)) THEN 'BLOCKED_INCOMPATIBLE'
      WHEN position('facility-logos' IN coalesce(p.with_check, '')) = 0
        OR position('foldername' IN coalesce(p.with_check, '')) = 0
        OR position('user_has_facility_access' IN coalesce(p.with_check, '')) = 0
        OR position('settings.manage' IN coalesce(p.with_check, '')) = 0
        THEN 'BLOCKED_DESTINATION_CHECK'
      ELSE 'PASS'
    END,
    coalesce(p.with_check, 'missing')
  FROM (SELECT 1) seed
  LEFT JOIN pg_policies p
    ON p.schemaname = 'storage'
   AND p.tablename = 'objects'
   AND p.policyname = 'facility_logos_member_upload'

  UNION ALL

  SELECT
    'Facility logo UPDATE source and destination boundaries',
    'facility_logos_member_update',
    'USING and WITH CHECK independently validate bucket, facility folder, membership and settings.manage',
    CASE
      WHEN p.policyname IS NULL THEN 'BLOCKED_MISSING'
      WHEN p.cmd <> 'UPDATE' OR NOT ('authenticated' = ANY(p.roles)) THEN 'BLOCKED_INCOMPATIBLE'
      WHEN position('facility-logos' IN coalesce(p.qual, '')) = 0
        OR position('foldername' IN coalesce(p.qual, '')) = 0
        OR position('user_has_facility_access' IN coalesce(p.qual, '')) = 0
        OR position('settings.manage' IN coalesce(p.qual, '')) = 0
        THEN 'BLOCKED_SOURCE_CHECK'
      WHEN position('facility-logos' IN coalesce(p.with_check, '')) = 0
        OR position('foldername' IN coalesce(p.with_check, '')) = 0
        OR position('user_has_facility_access' IN coalesce(p.with_check, '')) = 0
        OR position('settings.manage' IN coalesce(p.with_check, '')) = 0
        THEN 'BLOCKED_DESTINATION_CHECK'
      ELSE 'PASS'
    END,
    'USING=' || coalesce(p.qual, 'missing') || '; WITH CHECK=' || coalesce(p.with_check, 'missing')
  FROM (SELECT 1) seed
  LEFT JOIN pg_policies p
    ON p.schemaname = 'storage'
   AND p.tablename = 'objects'
   AND p.policyname = 'facility_logos_member_update'

  UNION ALL

  SELECT
    'Facility logo delete source boundary',
    'facility_logos_member_delete',
    'DELETE USING validates bucket, facility folder, membership and settings.manage',
    CASE
      WHEN p.policyname IS NULL THEN 'BLOCKED_MISSING'
      WHEN p.cmd <> 'DELETE' OR NOT ('authenticated' = ANY(p.roles)) THEN 'BLOCKED_INCOMPATIBLE'
      WHEN position('facility-logos' IN coalesce(p.qual, '')) = 0
        OR position('foldername' IN coalesce(p.qual, '')) = 0
        OR position('user_has_facility_access' IN coalesce(p.qual, '')) = 0
        OR position('settings.manage' IN coalesce(p.qual, '')) = 0
        THEN 'BLOCKED_SOURCE_CHECK'
      ELSE 'PASS'
    END,
    coalesce(p.qual, 'missing')
  FROM (SELECT 1) seed
  LEFT JOIN pg_policies p
    ON p.schemaname = 'storage'
   AND p.tablename = 'objects'
   AND p.policyname = 'facility_logos_member_delete'

  UNION ALL

  SELECT
    'Facility logo public-read boundary',
    'facility_logos_public_read',
    'SELECT is bucket-limited and has no write check',
    CASE
      WHEN p.policyname IS NULL THEN 'BLOCKED_MISSING'
      WHEN p.cmd <> 'SELECT' OR NOT ('public' = ANY(p.roles)) THEN 'BLOCKED_INCOMPATIBLE'
      WHEN position('facility-logos' IN coalesce(p.qual, '')) = 0 THEN 'BLOCKED_BUCKET_SCOPE'
      WHEN p.with_check IS NOT NULL THEN 'BLOCKED_WRITE_PATH'
      ELSE 'PASS'
    END,
    'USING=' || coalesce(p.qual, 'missing') || '; WITH CHECK=' || coalesce(p.with_check, '(none)')
  FROM (SELECT 1) seed
  LEFT JOIN pg_policies p
    ON p.schemaname = 'storage'
   AND p.tablename = 'objects'
   AND p.policyname = 'facility_logos_public_read'

  UNION ALL

  SELECT
    'Report letterhead wrapper and private helper',
    'public.get_report_letterhead_settings() / security_internal.get_report_letterhead_settings()',
    'SECURITY INVOKER public wrapper and SECURITY DEFINER private helper; empty search_path; authenticated-only EXECUTE',
    CASE
      WHEN wrapper.oid IS NULL THEN 'BLOCKED_WRAPPER_MISSING'
      WHEN helper.oid IS NULL THEN 'BLOCKED_HELPER_MISSING'
      WHEN wrapper.prosecdef THEN 'BLOCKED_WRAPPER_SECURITY_MODE'
      WHEN NOT coalesce(wrapper.proconfig @> ARRAY['search_path=""'], false)
        THEN 'BLOCKED_WRAPPER_SEARCH_PATH'
      WHEN NOT has_function_privilege('authenticated', wrapper.oid, 'EXECUTE')
        THEN 'BLOCKED_WRAPPER_AUTHENTICATED_EXECUTE'
      WHEN has_function_privilege('anon', wrapper.oid, 'EXECUTE')
        THEN 'BLOCKED_WRAPPER_ANON_OR_PUBLIC_EXECUTE'
      WHEN NOT helper.prosecdef THEN 'BLOCKED_HELPER_SECURITY_MODE'
      WHEN NOT coalesce(helper.proconfig @> ARRAY['search_path=""'], false)
        THEN 'BLOCKED_HELPER_SEARCH_PATH'
      WHEN NOT has_function_privilege('authenticated', helper.oid, 'EXECUTE')
        THEN 'BLOCKED_HELPER_AUTHENTICATED_EXECUTE'
      WHEN has_function_privilege('anon', helper.oid, 'EXECUTE')
        THEN 'BLOCKED_HELPER_ANON_OR_PUBLIC_EXECUTE'
      ELSE 'PASS'
    END,
    'wrapper=' || coalesce(wrapper.prosecdef::text, 'missing') || '/' ||
      coalesce(array_to_string(wrapper.proconfig, ','), '(no config)') ||
      '; helper=' || coalesce(helper.prosecdef::text, 'missing') || '/' ||
      coalesce(array_to_string(helper.proconfig, ','), '(no config)')
  FROM (SELECT to_regprocedure('public.get_report_letterhead_settings()') AS oid) wrapper_target
  LEFT JOIN pg_proc wrapper ON wrapper.oid = wrapper_target.oid
  LEFT JOIN pg_namespace wrapper_ns ON wrapper_ns.oid = wrapper.pronamespace
  LEFT JOIN pg_proc helper ON helper.oid =
    to_regprocedure('security_internal.get_report_letterhead_settings()')

  UNION ALL

  SELECT
    'Certificate-backed outstanding view',
    'public.claims_outstanding_periods',
    'SECURITY INVOKER view joins received certificates and separates provisional, actual and certified WHT',
    CASE
      WHEN c.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN c.relkind <> 'v' THEN 'BLOCKED_NOT_VIEW'
      WHEN NOT coalesce(c.reloptions @> ARRAY['security_invoker=true'], false) THEN 'BLOCKED_NOT_SECURITY_INVOKER'
      WHEN position('withholding_tax_receipts' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        THEN 'BLOCKED_CERTIFICATE_JOIN_MISSING'
      WHEN position('certified_withholding_tax_amount' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        OR position('provisional_withholding_tax_amount' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        OR position('actual_withholding_tax_amount' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        OR position('approved_gross_amount' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        THEN 'BLOCKED_WHT_SEMANTICS'
      ELSE 'PASS'
    END,
    CASE WHEN c.oid IS NULL THEN 'missing' ELSE coalesce(c.reloptions::text, '(no reloptions)') END
  FROM (SELECT to_regclass('public.claims_outstanding_periods') AS oid) target
  LEFT JOIN pg_class c ON c.oid = target.oid

  UNION ALL

  SELECT
    'Report letterhead allowlist review',
    'security_internal.get_report_letterhead_settings()',
    'function body must return only approved branding keys and approved document-reader permissions',
    CASE WHEN helper.oid IS NULL THEN 'BLOCKED_MISSING'
      WHEN position('provider_name' IN pg_get_functiondef(helper.oid)) = 0
        OR position('provider_address' IN pg_get_functiondef(helper.oid)) = 0
        OR position('provider_email' IN pg_get_functiondef(helper.oid)) = 0
        OR position('reports.read' IN pg_get_functiondef(helper.oid)) = 0
        OR position('ledger.read' IN pg_get_functiondef(helper.oid)) = 0
        OR position('claims.read' IN pg_get_functiondef(helper.oid)) = 0
        OR position('preauth.read' IN pg_get_functiondef(helper.oid)) = 0
        THEN 'BLOCKED_ALLOWLIST_OR_PERMISSION_CONTRACT'
      ELSE 'PASS'
    END,
    CASE WHEN helper.oid IS NULL THEN 'missing' ELSE 'helper body inspected; see wrapper/helper boundary row' END
  FROM (SELECT to_regprocedure('security_internal.get_report_letterhead_settings()') AS oid) target
  LEFT JOIN pg_proc helper ON helper.oid = target.oid
)
SELECT area, object_name, expected, result, observed
FROM checks
ORDER BY area, object_name;
