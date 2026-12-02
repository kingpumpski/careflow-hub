-- CareFlow Hub production release preflight
-- READ ONLY: this file contains SELECT statements only. Run against the confirmed
-- production project immediately before a separately approved migration window.
-- It does not repair migration history, create facilities, assign records, or alter grants.

-- 1. Database identity and migration ledger fingerprint.
SELECT
  current_database() AS database_name,
  current_setting('server_version') AS postgres_version,
  now() AS inspected_at,
  count(*) AS migration_rows,
  max(version) AS latest_applied_version,
  count(DISTINCT version) AS distinct_versions,
  count(*) FILTER (WHERE array_length(statements, 1) IS DISTINCT FROM 1) AS non_single_statement_rows
FROM supabase_migrations.schema_migrations;

-- 2. Required release objects. A missing object is a release blocker, not
-- permission to enable the corresponding UI or to mark a migration as applied.
WITH required_objects(object_kind, schema_name, object_name) AS (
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
)
SELECT
  r.object_kind,
  r.schema_name,
  r.object_name,
  CASE
    WHEN r.object_kind = 'function' THEN EXISTS (
      SELECT 1
      FROM pg_catalog.pg_proc p
      JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
      WHERE n.nspname = r.schema_name AND p.proname = r.object_name
    )
    ELSE to_regclass(format('%I.%I', r.schema_name, r.object_name)) IS NOT NULL
  END AS present
FROM required_objects r
ORDER BY r.object_kind, r.object_name;

-- 3. Facility bootstrap and membership state. Counts only; no user PII.
SELECT 'facilities' AS object_name, count(*) AS row_count FROM public.facilities
UNION ALL
SELECT 'facility_memberships', count(*) FROM public.facility_memberships
UNION ALL
SELECT 'active_facility_memberships', count(*)
FROM public.facility_memberships WHERE status = 'active'
UNION ALL
SELECT 'claims_settlement_periods', count(*) FROM public.claims_settlement_periods;

-- 4. Facility scoping coverage for existing operational tables.
-- A missing facility_id means ownership must be explicitly mapped; never infer
-- ownership from the first facility created or from the current superuser.
WITH core_tables(table_name) AS (
  VALUES
    ('insurance_companies'),
    ('client_companies'),
    ('doctors'),
    ('procedures'),
    ('patients'),
    ('claims'),
    ('payments'),
    ('withholding_tax')
)
SELECT
  c.table_name,
  to_regclass(format('public.%I', c.table_name)) IS NOT NULL AS table_present,
  EXISTS (
    SELECT 1
    FROM information_schema.columns col
    WHERE col.table_schema = 'public'
      AND col.table_name = c.table_name
      AND col.column_name = 'facility_id'
  ) AS has_facility_id
FROM core_tables c
ORDER BY c.table_name;

-- 5. RLS state for facility and WHT evidence tables.
WITH protected_tables(table_name) AS (
  VALUES
    ('facilities'),
    ('facility_memberships'),
    ('claims_settlement_periods'),
    ('withholding_tax_receipts'),
    ('withholding_tax_receipt_corrections'),
    ('settlement_exceptions'),
    ('claims_settlement_remittances'),
    ('claims_settlement_receipt_months')
)
SELECT
  t.table_name,
  c.relrowsecurity AS rls_enabled,
  c.relforcerowsecurity AS rls_forced,
  count(p.policyname) AS policy_count
FROM protected_tables t
LEFT JOIN pg_catalog.pg_class c
  ON c.oid = to_regclass(format('public.%I', t.table_name))
LEFT JOIN pg_catalog.pg_policies p
  ON p.schemaname = 'public' AND p.tablename = t.table_name
GROUP BY t.table_name, c.relrowsecurity, c.relforcerowsecurity
ORDER BY t.table_name;

-- 6. Relevant security-definer function inventory. Review grants and function
-- bodies against the release checklist; SECURITY DEFINER alone is not a finding.
SELECT
  n.nspname AS schema_name,
  p.proname AS function_name,
  pg_get_function_identity_arguments(p.oid) AS identity_arguments,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  p.proacl AS explicit_acl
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
ORDER BY n.nspname, p.proname, identity_arguments;
