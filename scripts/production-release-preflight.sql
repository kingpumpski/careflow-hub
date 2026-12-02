-- CareFlow Hub production release preflight
-- READ ONLY: one SELECT statement, suitable for the Supabase SQL tool and SQL Editor.
-- No migration repair, facility creation, ownership assignment, grants, or DDL.

WITH
database_identity AS (
  SELECT jsonb_build_object(
    'database_name', current_database(),
    'postgres_version', current_setting('server_version'),
    'inspected_at', now(),
    'migration_rows', count(*),
    'latest_applied_version', max(version),
    'distinct_versions', count(DISTINCT version),
    'non_single_statement_rows', count(*) FILTER (WHERE array_length(statements, 1) IS DISTINCT FROM 1)
  ) AS details
  FROM supabase_migrations.schema_migrations
),
required_objects(object_kind, schema_name, object_name) AS (
  VALUES
    ('table', 'public', 'facilities'),
    ('table', 'public', 'facility_memberships'),
    ('table', 'public', 'claims_settlement_periods'),
    ('table', 'public', 'withholding_tax_receipts'),
    ('table', 'public', 'withholding_tax_receipt_corrections'),
    ('table', 'public', 'settlement_exceptions'),
    ('table', 'public', 'claims_settlement_remittances'),
    ('table', 'public', 'claims_settlement_receipt_months'),
    ('view', 'public', 'claims_outstanding_periods'),
    ('function', 'public', 'create_facility_with_owner'),
    ('function', 'public', 'add_facility_member_by_email'),
    ('function', 'public', 'suspend_facility_member'),
    ('function', 'public', 'set_facility_provisional_wht_rate'),
    ('function', 'public', 'get_facility_provisional_wht_rate'),
    ('function', 'public', 'get_configured_withholding_tax_rate'),
    ('function', 'public', 'record_withholding_tax_receipt'),
    ('function', 'public', 'correct_withholding_tax_receipt'),
    ('function', 'public', 'get_facility_letterhead_settings'),
    ('function', 'public', 'save_facility_letterhead_settings'),
    ('function', 'public', 'get_report_letterhead_settings')
),
object_inventory AS (
  SELECT jsonb_agg(
    jsonb_build_object(
      'kind', r.object_kind,
      'schema', r.schema_name,
      'name', r.object_name,
      'present', CASE
        WHEN r.object_kind = 'function' THEN EXISTS (
          SELECT 1
          FROM pg_catalog.pg_proc p
          JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = r.schema_name AND p.proname = r.object_name
        )
        ELSE to_regclass(format('%I.%I', r.schema_name, r.object_name)) IS NOT NULL
      END
    )
    ORDER BY r.object_kind, r.object_name
  ) AS details
  FROM required_objects r
),
facility_state AS (
  SELECT jsonb_build_object(
    'facilities', (SELECT count(*) FROM public.facilities),
    'facility_memberships', (SELECT count(*) FROM public.facility_memberships),
    'active_facility_memberships', (SELECT count(*) FROM public.facility_memberships WHERE status = 'active'),
    'claims_settlement_periods', (SELECT count(*) FROM public.claims_settlement_periods)
  ) AS details
),
core_tables(table_name) AS (
  VALUES
    ('insurance_companies'),
    ('client_companies'),
    ('doctors'),
    ('procedures'),
    ('patients'),
    ('claims'),
    ('payments'),
    ('withholding_tax')
),
facility_scope AS (
  SELECT jsonb_agg(
    jsonb_build_object(
      'table', c.table_name,
      'present', to_regclass(format('public.%I', c.table_name)) IS NOT NULL,
      'has_facility_id', EXISTS (
        SELECT 1
        FROM information_schema.columns col
        WHERE col.table_schema = 'public'
          AND col.table_name = c.table_name
          AND col.column_name = 'facility_id'
      )
    )
    ORDER BY c.table_name
  ) AS details
  FROM core_tables c
),
protected_tables(table_name) AS (
  VALUES
    ('facilities'),
    ('facility_memberships'),
    ('claims_settlement_periods'),
    ('withholding_tax_receipts'),
    ('withholding_tax_receipt_corrections'),
    ('settlement_exceptions'),
    ('claims_settlement_remittances'),
    ('claims_settlement_receipt_months')
),
inspected_tables(table_name) AS (
  SELECT table_name FROM core_tables
  UNION
  SELECT table_name FROM protected_tables
),
rls_state AS (
  SELECT jsonb_agg(
    jsonb_build_object(
      'table', t.table_name,
      'rls_enabled', c.relrowsecurity,
      'rls_forced', c.relforcerowsecurity,
      'owner', pg_get_userbyid(c.relowner),
      'table_acl', c.relacl,
      'policy_count', (
        SELECT count(*)
        FROM pg_catalog.pg_policies p
        WHERE p.schemaname = 'public' AND p.tablename = t.table_name
      )
    )
    ORDER BY t.table_name
  ) AS details
  FROM inspected_tables t
  LEFT JOIN pg_catalog.pg_class c
    ON c.oid = to_regclass(format('public.%I', t.table_name))
),
policy_inventory AS (
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'table', p.tablename,
        'policy', p.policyname,
        'permissive', p.permissive,
        'command', p.cmd,
        'roles', p.roles,
        'using', p.qual,
        'with_check', p.with_check
      )
      ORDER BY p.tablename, p.policyname
    ),
    '[]'::jsonb
  ) AS details
  FROM pg_catalog.pg_policies p
  JOIN inspected_tables t ON t.table_name = p.tablename
  WHERE p.schemaname = 'public'
),
security_definers AS (
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'schema', n.nspname,
        'function', p.proname,
        'arguments', pg_get_function_identity_arguments(p.oid),
        'security_definer', p.prosecdef,
        'settings', p.proconfig,
        'acl', p.proacl
      )
      ORDER BY n.nspname, p.proname, pg_get_function_identity_arguments(p.oid)
    ),
    '[]'::jsonb
  ) AS details
  FROM pg_catalog.pg_proc p
  JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname IN ('public', 'security_internal')
    AND p.prosecdef
    AND (
      p.proname ILIKE '%facility%'
      OR p.proname ILIKE '%withholding%'
      OR p.proname ILIKE '%letterhead%'
      OR p.proname ILIKE '%settlement%'
    )
)
SELECT 'database_identity' AS section, details FROM database_identity
UNION ALL SELECT 'required_objects', details FROM object_inventory
UNION ALL SELECT 'facility_state', details FROM facility_state
UNION ALL SELECT 'core_facility_scope', details FROM facility_scope
UNION ALL SELECT 'table_rls_and_acl_inventory', details FROM rls_state
UNION ALL SELECT 'policy_definition_inventory', details FROM policy_inventory
UNION ALL SELECT 'security_definer_inventory', details FROM security_definers
ORDER BY section;
