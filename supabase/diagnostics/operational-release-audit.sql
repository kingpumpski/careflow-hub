-- CareFlow production operational schema audit (read-only).
-- Run against the intended Supabase project before preparing or applying a release.
-- This script does not create, alter, update, delete, grant, or revoke anything.

WITH expected_relations(name, expected_kind) AS (
  VALUES
    ('facilities', 'table'),
    ('facility_memberships', 'table'),
    ('claims_settlement_periods', 'table'),
    ('claims_outstanding_periods', 'view'),
    ('notifications', 'table'),
    ('system_settings', 'table'),
    ('audit_logs', 'table'),
    ('ledger_entries', 'table'),
    ('app_permissions', 'table'),
    ('role_permissions', 'table'),
    ('preauth_submissions', 'table'),
    ('preauth_document_registry', 'table'),
    ('preauth_handoff_log', 'table'),
    ('claims_settlement_remittances', 'table'),
    ('claims_settlement_receipt_months', 'view'),
    ('settlement_exceptions', 'table'),
    ('settlement_exception_audit_events', 'table'),
    ('withholding_tax_receipts', 'table'),
    ('withholding_tax_receipt_corrections', 'table'),
    ('claim_cases', 'table'),
    ('claim_case_events', 'table'),
    ('claim_diagnosis_drafts', 'table'),
    ('preauthorization_submissions', 'table'),
    ('preauth_documents', 'table'),
    ('preauthorization_audit_events', 'table'),
    ('facility_departments', 'table'),
    ('department_memberships', 'table'),
    ('department_delegable_permissions', 'table'),
    ('department_permission_delegation_authorities', 'table'),
    ('department_permission_grants', 'table')
),
expected_columns(table_name, column_name) AS (
  VALUES
    ('claims_settlement_periods', 'approved_gross_amount'),
    ('claims_settlement_periods', 'actual_receipt_date'),
    ('notifications', 'category'),
    ('notifications', 'entity_type'),
    ('notifications', 'entity_id'),
    ('notifications', 'facility_id'),
    ('notifications', 'actor_id'),
    ('notifications', 'action_url'),
    ('notifications', 'metadata'),
    ('notifications', 'read_at'),
    ('notifications', 'source_audit_log_id')
),
expected_functions(function_name) AS (
  VALUES
    ('create_facility_with_owner'),
    ('add_facility_member_by_email'),
    ('deactivate_facility_member'),
    ('set_facility_provisional_wht_rate'),
    ('get_configured_withholding_tax_rate'),
    ('record_claims_settlement_remittance'),
    ('reverse_claims_settlement_remittance'),
    ('record_settlement_exception'),
    ('transition_settlement_exception_atomic'),
    ('record_withholding_tax_receipt'),
    ('correct_withholding_tax_receipt'),
    ('create_individual_claim_case'),
    ('transition_individual_claim_case'),
    ('get_report_letterhead_settings'),
    ('get_facility_letterhead_settings'),
    ('save_facility_letterhead_settings'),
    ('create_facility_department'),
    ('set_department_member'),
    ('set_department_delegable_permission'),
    ('set_department_permission_delegation_authority'),
    ('revoke_department_permission_delegation_authority'),
    ('grant_department_permission'),
    ('revoke_department_permission_grant'),
    ('get_my_department_memberships'),
    ('get_my_department_permissions'),
    ('get_department_members'),
    ('get_department_permission_grants'),
    ('get_facility_departments'),
    ('get_department_delegable_permissions'),
    ('get_department_permission_delegation_authorities'),
    ('set_facility_department_active'),
    ('get_facility_member_directory'),
    ('get_department_member_directory')
),
public_relations AS (
  SELECT c.relname, c.relkind, c.relrowsecurity
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public'
),
relation_audit AS (
  SELECT
    e.name,
    e.expected_kind,
    r.relkind,
    CASE
      WHEN r.relkind IN ('r', 'p') THEN 'table'
      WHEN r.relkind = 'v' THEN 'view'
      WHEN r.relkind = 'm' THEN 'materialized_view'
      WHEN r.relkind = 'f' THEN 'foreign_table'
      WHEN r.relkind = 'S' THEN 'sequence'
      WHEN r.relkind IN ('i', 'I') THEN 'index'
      WHEN r.relkind = 'c' THEN 'composite_type'
      WHEN r.relkind = 't' THEN 'toast_table'
      ELSE NULL
    END AS observed_kind,
    r.relrowsecurity AS rls_enabled,
    (r.relname IS NOT NULL) AS is_present,
    (r.relname IS NOT NULL AND CASE
      WHEN r.relkind IN ('r', 'p') THEN 'table'
      WHEN r.relkind = 'v' THEN 'view'
      WHEN r.relkind = 'm' THEN 'materialized_view'
      WHEN r.relkind = 'f' THEN 'foreign_table'
      WHEN r.relkind = 'S' THEN 'sequence'
      WHEN r.relkind IN ('i', 'I') THEN 'index'
      WHEN r.relkind = 'c' THEN 'composite_type'
      WHEN r.relkind = 't' THEN 'toast_table'
      ELSE NULL
    END = e.expected_kind) AS kind_matches
  FROM expected_relations e
  LEFT JOIN public_relations r ON r.relname = e.name
),
column_audit AS (
  SELECT
    e.table_name,
    e.column_name,
    (c.column_name IS NOT NULL) AS is_present
  FROM expected_columns e
  LEFT JOIN information_schema.columns c
    ON c.table_schema = 'public'
   AND c.table_name = e.table_name
   AND c.column_name = e.column_name
),
function_audit AS (
  SELECT
    e.function_name,
    coalesce(
      (SELECT jsonb_agg(pg_get_function_identity_arguments(p.oid) ORDER BY pg_get_function_identity_arguments(p.oid))
       FROM pg_catalog.pg_proc p
       JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
       WHERE n.nspname = 'public' AND p.proname = e.function_name),
      '[]'::jsonb
    ) AS signatures
  FROM expected_functions e
),
policy_audit AS (
  SELECT
    t.tablename,
    count(p.policyname)::integer AS policy_count,
    coalesce(jsonb_agg(p.policyname ORDER BY p.policyname)
      FILTER (WHERE p.policyname IS NOT NULL), '[]'::jsonb) AS policies
  FROM (VALUES
    ('role_permissions'),
    ('facilities'),
    ('facility_memberships'),
    ('claims_settlement_periods'),
    ('notifications')
  ) AS t(tablename)
  LEFT JOIN pg_catalog.pg_policies p
    ON p.schemaname = 'public' AND p.tablename = t.tablename
  GROUP BY t.tablename
),
outstanding_view_definition AS (
  SELECT lower(pg_catalog.pg_get_viewdef('public.claims_outstanding_periods'::regclass, true)) AS definition
),
wht_integrity AS (
  SELECT
    (pg_catalog.to_regclass('public.withholding_tax_receipts') IS NOT NULL) AS certificate_receipt_table_exists,
    (pg_catalog.strpos(definition, 'withholding_tax_receipts') > 0) AS view_references_certificate_receipts,
    (pg_catalog.strpos(definition, 'certified_withholding_tax_amount') > 0) AS view_exposes_certified_wht,
    (pg_catalog.strpos(definition, 'greatest(') > 0) AS outstanding_expression_found,
    (pg_catalog.strpos(
      pg_catalog.substr(definition, greatest(pg_catalog.strpos(definition, 'greatest('), 1)),
      '- certified_withholding_tax_amount'
    ) > 0) AS outstanding_subtracts_certified_wht,
    (pg_catalog.strpos(
      pg_catalog.substr(definition, greatest(pg_catalog.strpos(definition, 'greatest('), 1)),
      '- actual_withholding_tax_amount'
    ) > 0) AS outstanding_subtracts_advice_actual_wht,
    (pg_catalog.strpos(
      pg_catalog.substr(definition, greatest(pg_catalog.strpos(definition, 'greatest('), 1)),
      '- provisional_withholding_tax_amount'
    ) > 0) AS outstanding_subtracts_provisional_wht,
    (
      pg_catalog.to_regclass('public.withholding_tax_receipts') IS NOT NULL
      AND pg_catalog.strpos(definition, 'withholding_tax_receipts') > 0
      AND pg_catalog.strpos(definition, 'certified_withholding_tax_amount') > 0
      AND pg_catalog.strpos(definition, 'greatest(') > 0
      AND pg_catalog.strpos(
        pg_catalog.substr(definition, greatest(pg_catalog.strpos(definition, 'greatest('), 1)),
        '- certified_withholding_tax_amount'
      ) > 0
      AND pg_catalog.strpos(
        pg_catalog.substr(definition, greatest(pg_catalog.strpos(definition, 'greatest('), 1)),
        '- actual_withholding_tax_amount'
      ) = 0
      AND pg_catalog.strpos(
        pg_catalog.substr(definition, greatest(pg_catalog.strpos(definition, 'greatest('), 1)),
        '- provisional_withholding_tax_amount'
      ) = 0
    ) AS certificate_backed_outstanding_safe
  FROM outstanding_view_definition
)
SELECT jsonb_pretty(jsonb_build_object(
  'project_database_version', current_setting('server_version'),
  'public_table_and_view_count', (SELECT count(*) FROM public_relations WHERE relkind IN ('r', 'p', 'v', 'm')),
  'expected_relations', (SELECT jsonb_agg(to_jsonb(a) ORDER BY a.name) FROM relation_audit a),
  'missing_relations', (SELECT coalesce(jsonb_agg(name ORDER BY name), '[]'::jsonb) FROM relation_audit WHERE NOT is_present),
  'wrong_kind_relations', (SELECT coalesce(jsonb_agg(jsonb_build_object(
    'name', name,
    'expected_kind', expected_kind,
    'observed_kind', observed_kind,
    'relkind', relkind
  ) ORDER BY name), '[]'::jsonb) FROM relation_audit WHERE is_present AND NOT kind_matches),
  'expected_columns', (SELECT jsonb_agg(to_jsonb(a) ORDER BY a.table_name, a.column_name) FROM column_audit a),
  'missing_columns', (SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.table_name, a.column_name), '[]'::jsonb) FROM column_audit a WHERE NOT is_present),
  'required_public_functions', (SELECT jsonb_agg(to_jsonb(a) ORDER BY a.function_name) FROM function_audit a),
  'rls_policy_audit', (SELECT jsonb_agg(to_jsonb(p) ORDER BY p.tablename) FROM policy_audit p),
  'permission_catalogue', jsonb_build_object(
    'app_permission_rows', (SELECT count(*) FROM public.app_permissions),
    'role_permission_rows', (SELECT count(*) FROM public.role_permissions),
    'settlement_permissions', (
      SELECT coalesce(jsonb_agg(jsonb_build_object('role', role::text, 'permission_key', permission_key)
        ORDER BY role::text, permission_key), '[]'::jsonb)
      FROM public.role_permissions
      WHERE permission_key IN ('claims.settlement.read', 'claims.settlement.write')
    )
  ),
  'facility_logo_bucket_exists', EXISTS (
    SELECT 1 FROM storage.buckets WHERE id = 'facility-logos'
  ),
  'safe_operational_counts', jsonb_build_object(
    'facilities', (SELECT count(*) FROM public.facilities),
    'facility_memberships', (SELECT count(*) FROM public.facility_memberships),
    'claims_settlement_periods', (SELECT count(*) FROM public.claims_settlement_periods),
    'claims', (SELECT count(*) FROM public.claims),
    'payments', (SELECT count(*) FROM public.payments),
    'withholding_tax', (SELECT count(*) FROM public.withholding_tax),
    'notifications', (SELECT count(*) FROM public.notifications)
  ),
  'withholding_tax_integrity', (SELECT to_jsonb(w) FROM wht_integrity w),
  'outstanding_view_definition', pg_get_viewdef('public.claims_outstanding_periods'::regclass, true),
  'migration_ledger', jsonb_build_object(
    'row_count', (SELECT count(*) FROM supabase_migrations.schema_migrations),
    'latest', (SELECT jsonb_build_object('version', version, 'name', name)
      FROM supabase_migrations.schema_migrations ORDER BY version DESC LIMIT 1)
  )
)) AS careflow_operational_schema_audit;
