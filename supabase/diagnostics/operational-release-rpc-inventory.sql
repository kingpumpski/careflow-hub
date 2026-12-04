-- READ ONLY operational release inventory for CareFlow Hub.
-- Run against the explicitly confirmed Supabase project before a release review.
-- This diagnostic reads PostgreSQL catalogs and Storage metadata only. It performs
-- no DDL, DML, grants, policy changes, migration-ledger edits or deployment.
-- Every overload of each named RPC is returned; a name match is not signature proof.

WITH
required_relations(schema_name, relation_name) AS (
  VALUES
    ('public','withholding_tax_receipts'),
    ('public','withholding_tax_receipt_corrections'),
    ('public','claims_settlement_remittances'),
    ('public','claims_settlement_receipt_months'),
    ('public','settlement_exceptions'),
    ('public','settlement_exception_audit_events'),
    ('public','claim_cases'),
    ('public','claim_case_events'),
    ('public','preauthorization_submissions'),
    ('public','preauth_documents'),
    ('public','preauth_document_registry'),
    ('public','facility_letterhead_settings'),
    ('public','claim_diagnosis_drafts'),
    ('public','facilities'),
    ('public','facility_memberships'),
    ('public','claims_settlement_periods'),
    ('public','claims_outstanding_periods'),
    ('public','preauth_submissions'),
    ('storage','buckets'),
    ('storage','objects')
),
required_columns(table_name, column_name) AS (
  VALUES
    ('claims_settlement_periods','approved_gross_amount'),
    ('claims_settlement_periods','actual_receipt_date'),
    ('claims_settlement_receipt_months','facility_id'),
    ('claims_settlement_receipt_months','insurance_company_id'),
    ('claims_settlement_receipt_months','receipt_month'),
    ('claims_settlement_receipt_months','receipt_year'),
    ('claims_settlement_receipt_months','net_cash_received'),
    ('claims_settlement_receipt_months','actual_withholding_tax'),
    ('claims_outstanding_periods','provisional_withholding_tax_amount'),
    ('claims_outstanding_periods','actual_withholding_tax_amount'),
    ('claims_outstanding_periods','approved_gross_amount'),
    ('claims_outstanding_periods','certified_withholding_tax_amount'),
    ('claims_outstanding_periods','approved_unpaid_balance'),
    ('facilities','id'),
    ('facility_memberships','facility_id'),
    ('preauth_document_registry','facility_id')
),
required_functions(schema_name, function_name) AS (
  VALUES
    ('public','record_settlement_exception'),
    ('public','transition_settlement_exception_atomic'),
    ('public','record_claims_settlement_remittance'),
    ('public','reverse_claims_settlement_remittance'),
    ('public','record_withholding_tax_receipt'),
    ('public','correct_withholding_tax_receipt'),
    ('public','get_configured_withholding_tax_rate'),
    ('public','set_facility_provisional_wht_rate'),
    ('public','get_facility_letterhead_settings'),
    ('public','save_facility_letterhead_settings'),
    ('public','get_report_letterhead_settings'),
    ('public','create_individual_claim_case'),
    ('public','transition_individual_claim_case'),
    ('public','finalize_preauthorization_handoff'),
    ('public','create_facility_with_owner'),
    ('public','add_facility_member_by_email'),
    ('public','deactivate_facility_member'),
    ('security_internal','finalize_preauthorization_handoff')
),
relation_inventory AS (
  SELECT r.schema_name, r.relation_name, c.oid,
         CASE c.relkind
           WHEN 'r' THEN 'table'
           WHEN 'p' THEN 'partitioned_table'
           WHEN 'v' THEN 'view'
           WHEN 'm' THEN 'materialized_view'
           WHEN 'f' THEN 'foreign_table'
           ELSE c.relkind::text
         END AS relation_kind,
         c.relrowsecurity AS rls_enabled,
         c.relforcerowsecurity AS force_rls,
         c.reloptions AS relation_options
  FROM required_relations r
  LEFT JOIN pg_namespace n ON n.nspname = r.schema_name
  LEFT JOIN pg_class c ON c.relnamespace = n.oid AND c.relname = r.relation_name
),
function_inventory AS (
  SELECT f.schema_name, f.function_name, p.oid,
         pg_get_function_identity_arguments(p.oid) AS identity_arguments,
         pg_get_function_result(p.oid) AS result_type,
         p.prokind AS routine_kind,
         p.prosecdef AS security_definer,
         p.proconfig AS function_config,
         p.proowner::regrole::text AS owner_name,
         p.proacl AS explicit_acl,
         CASE WHEN p.oid IS NULL THEN NULL ELSE has_function_privilege('anon', p.oid, 'EXECUTE') END AS anon_can_execute,
         CASE WHEN p.oid IS NULL THEN NULL ELSE has_function_privilege('authenticated', p.oid, 'EXECUTE') END AS authenticated_can_execute,
         CASE WHEN p.oid IS NULL THEN NULL ELSE has_function_privilege('service_role', p.oid, 'EXECUTE') END AS service_role_can_execute,
         CASE WHEN p.oid IS NULL THEN to_jsonb('missing'::text) ELSE coalesce((
           SELECT jsonb_agg(jsonb_build_object(
             'grantee', CASE WHEN acl.grantee = 0 THEN 'PUBLIC' ELSE acl.grantee::regrole::text END,
             'privilege', acl.privilege_type,
             'is_grantable', acl.is_grantable
           ) ORDER BY acl.grantee, acl.privilege_type)
           FROM aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) acl
         ), '[]'::jsonb) END AS effective_acl_entries
  FROM required_functions f
  LEFT JOIN pg_namespace n ON n.nspname = f.schema_name
  LEFT JOIN pg_proc p ON p.pronamespace = n.oid AND p.proname = f.function_name
),
policy_inventory AS (
  SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
  FROM pg_policies
  WHERE (schemaname = 'public' AND tablename IN (
    'facilities','facility_memberships','claims','payments','withholding_tax',
    'claims_settlement_periods','preauth_submissions','preauth_document_registry',
    'role_permissions','withholding_tax_receipts','settlement_exceptions','claim_cases'
  )) OR (schemaname = 'storage' AND tablename = 'objects'
    AND policyname LIKE 'facility_logos_%')
)
SELECT jsonb_build_object(
  'generated_at_utc', now(),
  'relations', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'schema', schema_name, 'name', relation_name,
      'present', oid IS NOT NULL, 'kind', relation_kind,
      'rls_enabled', rls_enabled, 'force_rls', force_rls,
      'relation_options', relation_options
    ) ORDER BY schema_name, relation_name), '[]'::jsonb)
    FROM relation_inventory
  ),
  'required_columns', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'table', c.table_name, 'column', c.column_name,
      'present', i.column_name IS NOT NULL,
      'data_type', i.data_type, 'is_nullable', i.is_nullable
    ) ORDER BY c.table_name, c.column_name), '[]'::jsonb)
    FROM required_columns c
    LEFT JOIN information_schema.columns i
      ON i.table_schema = 'public'
     AND i.table_name = c.table_name
     AND i.column_name = c.column_name
  ),
  'function_overloads', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'schema', schema_name, 'name', function_name,
      'present', oid IS NOT NULL,
      'identity_arguments', identity_arguments,
      'result_type', result_type,
      'routine_kind', routine_kind,
      'security_definer', security_definer,
      'function_config', function_config,
      'owner', owner_name,
      'anon_can_execute', anon_can_execute,
      'authenticated_can_execute', authenticated_can_execute,
      'service_role_can_execute', service_role_can_execute,
      'effective_acl_entries', effective_acl_entries
    ) ORDER BY schema_name, function_name, identity_arguments), '[]'::jsonb)
    FROM function_inventory
  ),
  'policies', (
    SELECT coalesce(jsonb_agg(to_jsonb(p) ORDER BY schemaname, tablename, policyname), '[]'::jsonb)
    FROM policy_inventory p
  ),
  'storage_buckets', (
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'id', b.id, 'name', b.name, 'public', b.public,
      'file_size_limit', b.file_size_limit,
      'allowed_mime_types', b.allowed_mime_types
    ) ORDER BY b.id), '[]'::jsonb)
    FROM storage.buckets b
    WHERE b.id IN ('facility-logos','logos')
  )
) AS operational_release_inventory;
