-- READ ONLY release gate for the eight core facility-owned operational tables.
-- Safe for production catalog inspection. No DDL, DML, grants, RLS changes or data assignment.
-- A PASS verifies catalog policy shape only; it does not prove row ownership or multi-facility behavior.

WITH required_tables(table_name) AS (
  VALUES
    ('insurance_companies'), ('client_companies'), ('doctors'), ('procedures'),
    ('patients'), ('claims'), ('payments'), ('withholding_tax')
),
required_policies(table_name, policy_name, command, permission_alternatives) AS (
  VALUES
    ('insurance_companies','insurance_companies_facility_select','SELECT',ARRAY['masterdata.write','claims.read','payments.read','preauth.read','reports.read','analytics.read']::text[]),
    ('insurance_companies','insurance_companies_facility_insert','INSERT',ARRAY['masterdata.write']::text[]),
    ('insurance_companies','insurance_companies_facility_update','UPDATE',ARRAY['masterdata.write']::text[]),
    ('insurance_companies','insurance_companies_facility_delete','DELETE',ARRAY[]::text[]),
    ('client_companies','client_companies_facility_select','SELECT',ARRAY['masterdata.write','claims.read']::text[]),
    ('client_companies','client_companies_facility_insert','INSERT',ARRAY['masterdata.write']::text[]),
    ('client_companies','client_companies_facility_update','UPDATE',ARRAY['masterdata.write']::text[]),
    ('client_companies','client_companies_facility_delete','DELETE',ARRAY[]::text[]),
    ('doctors','doctors_facility_select','SELECT',ARRAY['masterdata.write','preauth.read','claims.read']::text[]),
    ('doctors','doctors_facility_insert','INSERT',ARRAY['masterdata.write']::text[]),
    ('doctors','doctors_facility_update','UPDATE',ARRAY['masterdata.write']::text[]),
    ('doctors','doctors_facility_delete','DELETE',ARRAY[]::text[]),
    ('procedures','procedures_facility_select','SELECT',ARRAY['masterdata.write','preauth.read','claims.read']::text[]),
    ('procedures','procedures_facility_insert','INSERT',ARRAY['masterdata.write']::text[]),
    ('procedures','procedures_facility_update','UPDATE',ARRAY['masterdata.write']::text[]),
    ('procedures','procedures_facility_delete','DELETE',ARRAY[]::text[]),
    ('patients','patients_facility_select','SELECT',ARRAY['claims.read','preauth.read']::text[]),
    ('patients','patients_facility_insert','INSERT',ARRAY['claims.write','preauth.write']::text[]),
    ('patients','patients_facility_update','UPDATE',ARRAY['claims.write','preauth.write']::text[]),
    ('patients','patients_facility_delete','DELETE',ARRAY[]::text[]),
    ('claims','claims_facility_select','SELECT',ARRAY['claims.read']::text[]),
    ('claims','claims_facility_insert','INSERT',ARRAY['claims.write']::text[]),
    ('claims','claims_facility_update','UPDATE',ARRAY['claims.write']::text[]),
    ('claims','claims_facility_delete','DELETE',ARRAY[]::text[]),
    ('payments','payments_facility_select','SELECT',ARRAY['payments.read']::text[]),
    ('payments','payments_facility_insert','INSERT',ARRAY['payments.write']::text[]),
    ('payments','payments_facility_update','UPDATE',ARRAY['payments.write']::text[]),
    ('payments','payments_facility_delete','DELETE',ARRAY[]::text[]),
    ('withholding_tax','withholding_tax_facility_select','SELECT',ARRAY['payments.read','ledger.read','reports.read']::text[]),
    ('withholding_tax','withholding_tax_facility_insert','INSERT',ARRAY['payments.write','ledger.write']::text[]),
    ('withholding_tax','withholding_tax_facility_update','UPDATE',ARRAY['payments.write','ledger.write']::text[]),
    ('withholding_tax','withholding_tax_facility_delete','DELETE',ARRAY[]::text[])
),
policy_checks AS (
  SELECT
    required.table_name,
    required.policy_name,
    required.command,
    CASE
      WHEN p.policyname IS NULL THEN 'BLOCKED_MISSING_POLICY'
      WHEN p.permissive <> 'PERMISSIVE' THEN 'BLOCKED_NOT_PERMISSIVE'
      WHEN p.cmd <> required.command THEN 'BLOCKED_WRONG_COMMAND'
      WHEN NOT ('authenticated' = ANY(p.roles)) THEN 'BLOCKED_ROLE_SCOPE'
      WHEN required.command IN ('SELECT','UPDATE','DELETE')
        AND (
          position('user_has_facility_access' IN lower(coalesce(p.qual,''))) = 0
          OR position('facility_id is not null' IN lower(coalesce(p.qual,''))) = 0
        ) THEN 'BLOCKED_USING_FACILITY_SCOPE'
      WHEN required.command IN ('INSERT','UPDATE')
        AND (
          position('user_has_facility_access' IN lower(coalesce(p.with_check,''))) = 0
          OR position('facility_id is not null' IN lower(coalesce(p.with_check,''))) = 0
        ) THEN 'BLOCKED_CHECK_FACILITY_SCOPE'
      WHEN cardinality(required.permission_alternatives) > 0
        AND NOT EXISTS (
          SELECT 1
          FROM unnest(required.permission_alternatives) AS perms(permission_key)
          WHERE position(permission_key IN
            lower(CASE WHEN required.command IN ('SELECT','DELETE') THEN coalesce(p.qual,'') ELSE coalesce(p.with_check,'') END)
          ) > 0
        ) THEN 'BLOCKED_PERMISSION_SCOPE'
      WHEN required.command = 'UPDATE'
        AND NOT EXISTS (
          SELECT 1
          FROM unnest(required.permission_alternatives) AS perms(permission_key)
          WHERE position(permission_key IN lower(coalesce(p.qual,''))) > 0
        ) THEN 'BLOCKED_UPDATE_USING_PERMISSION'
      WHEN required.command = 'DELETE'
        AND (
          position('current_user_has_any_role' IN lower(coalesce(p.qual,''))) = 0
          OR position('superuser' IN lower(coalesce(p.qual,''))) = 0
          OR position('admin' IN lower(coalesce(p.qual,''))) = 0
        ) THEN 'BLOCKED_DELETE_ADMIN_SCOPE'
      WHEN coalesce(p.qual,'') = 'true' OR coalesce(p.with_check,'') = 'true'
        THEN 'BLOCKED_UNRESTRICTED_PREDICATE'
      ELSE 'PASS'
    END AS status,
    coalesce(p.qual,'') AS using_expression,
    coalesce(p.with_check,'') AS check_expression
  FROM required_policies required
  LEFT JOIN pg_policies p
    ON p.schemaname = 'public'
   AND p.tablename = required.table_name
   AND p.policyname = required.policy_name
),
table_checks AS (
  SELECT
    required.table_name,
    to_regclass('public.' || required.table_name) AS relation_oid,
    EXISTS (
      SELECT 1 FROM information_schema.columns c
      WHERE c.table_schema = 'public'
        AND c.table_name = required.table_name
        AND c.column_name = 'facility_id'
    ) AS facility_column_present,
    coalesce((SELECT c.relrowsecurity FROM pg_class c
              WHERE c.oid = to_regclass('public.' || required.table_name)), false) AS rls_enabled,
    (SELECT count(*) FROM pg_policies p
      WHERE p.schemaname = 'public'
        AND p.tablename = required.table_name
        AND p.permissive = 'PERMISSIVE'
        AND 'authenticated' = ANY(p.roles)) AS authenticated_permissive_policy_count,
    (SELECT count(*) FROM pg_policies p
      WHERE p.schemaname = 'public'
        AND p.tablename = required.table_name
        AND p.permissive = 'PERMISSIVE'
        AND 'public' = ANY(p.roles)) AS public_permissive_policy_count,
    (SELECT count(*) FROM pg_policies p
      WHERE p.schemaname = 'public'
        AND p.tablename = required.table_name
        AND p.permissive = 'PERMISSIVE'
        AND 'anon' = ANY(p.roles)) AS anon_permissive_policy_count,
    CASE WHEN to_regclass('public.' || required.table_name) IS NOT NULL
      THEN has_table_privilege('anon', to_regclass('public.' || required.table_name), 'SELECT')
      ELSE false
    END AS anon_select_granted,
    (SELECT count(*) FROM policy_checks pc
      WHERE pc.table_name = required.table_name AND pc.status <> 'PASS') AS failed_policy_count,
    (SELECT string_agg(pc.policy_name || '=' || pc.status, '; ' ORDER BY pc.policy_name)
      FROM policy_checks pc
      WHERE pc.table_name = required.table_name AND pc.status <> 'PASS') AS policy_failures
  FROM required_tables required
)
SELECT
  table_name,
  CASE
    WHEN relation_oid IS NULL THEN 'BLOCKED_MISSING_TABLE'
    WHEN NOT facility_column_present THEN 'BLOCKED_MISSING_FACILITY_COLUMN'
    WHEN NOT rls_enabled THEN 'BLOCKED_RLS_DISABLED'
    WHEN public_permissive_policy_count > 0 THEN 'BLOCKED_PUBLIC_POLICY'
    WHEN anon_permissive_policy_count > 0 OR anon_select_granted THEN 'BLOCKED_ANON_ACCESS'
    WHEN authenticated_permissive_policy_count <> 4 THEN 'BLOCKED_POLICY_COUNT'
    WHEN failed_policy_count > 0 THEN 'BLOCKED_POLICY_CONTRACT'
    ELSE 'PASS'
  END AS status,
  authenticated_permissive_policy_count,
  public_permissive_policy_count,
  anon_permissive_policy_count,
  anon_select_granted,
  failed_policy_count,
  coalesce(policy_failures,'none') AS policy_failures,
  facility_column_present,
  rls_enabled
FROM table_checks
ORDER BY table_name;
