-- CareFlow Hub production-release preflight (READ ONLY).
-- Run manually in the Supabase SQL editor against the explicitly confirmed project.
-- This script performs catalog lookups only. It does not apply migrations, alter data,
-- modify the migration ledger, or prove that historical migration SQL is equivalent.
-- Function checks are name-presence checks; reviewers must verify exact signatures,
-- SECURITY DEFINER settings, search_path, grants, and function bodies separately.

WITH
required_relations(relation_name) AS (
  VALUES
    ('settlement_exceptions'),
    ('settlement_exception_audit_events'),
    ('claims_settlement_remittances'),
    ('claims_settlement_receipt_months'),
    ('withholding_tax_receipts'),
    ('claim_cases'),
    ('claim_case_events'),
    ('claims_settlement_periods'),
    ('claims_outstanding_periods'),
    ('facilities'),
    ('facility_memberships'),
    ('app_permissions'),
    ('role_permissions'),
    ('user_permission_overrides'),
    ('user_roles'),
    -- Document-preparation core. The legacy preauth_submissions queue table is not the handoff source.
    ('pre_authorizations'),
    ('preauth_items'),
    ('preauthorization_versions'),
    ('preauthorization_submissions'),
    ('preauthorization_audit_events'),
    ('preauth_document_registry'),
    ('preauth_handoff_log'),
    ('preauth_email_log')
),
required_columns(table_name, column_name) AS (
  VALUES
    ('claims_settlement_periods', 'approved_gross_amount'),
    ('claims_settlement_periods', 'actual_receipt_date'),
    ('claims_settlement_receipt_months', 'facility_id'),
    ('claims_settlement_receipt_months', 'insurance_company_id'),
    ('claims_settlement_receipt_months', 'receipt_month'),
    ('claims_settlement_receipt_months', 'receipt_year'),
    ('claims_settlement_receipt_months', 'receipt_month_number'),
    ('claims_settlement_receipt_months', 'net_cash_received'),
    ('claims_settlement_receipt_months', 'actual_withholding_tax'),
    ('claims_settlement_receipt_months', 'remittance_count'),
    ('claims_outstanding_periods', 'provisional_withholding_tax_amount'),
    ('claims_outstanding_periods', 'actual_withholding_tax_amount'),
    ('claims_outstanding_periods', 'approved_gross_amount'),
    ('claims_outstanding_periods', 'approval_variance'),
    ('claims_outstanding_periods', 'approved_unpaid_balance'),
    ('claims_outstanding_periods', 'certificate_entry_count'),
    ('claims_outstanding_periods', 'certified_withholding_tax_amount')
),
required_functions(function_name) AS (
  VALUES
    ('record_settlement_exception'),
    ('transition_settlement_exception_atomic'),
    ('record_claims_settlement_remittance'),
    ('reverse_claims_settlement_remittance'),
    ('record_withholding_tax_receipt'),
    ('get_report_letterhead_settings'),
    ('create_individual_claim_case'),
    ('transition_individual_claim_case'),
    ('finalize_preauthorization_handoff')
),
relation_checks AS (
  SELECT
    'relation: public.' || r.relation_name AS check_name,
    'present'::text AS expected,
    CASE WHEN to_regclass('public.' || quote_ident(r.relation_name)) IS NOT NULL
      THEN 'present' ELSE 'missing' END AS observed
  FROM required_relations r
),
column_checks AS (
  SELECT
    'column: public.' || c.table_name || '.' || c.column_name AS check_name,
    'present'::text AS expected,
    CASE WHEN EXISTS (
      SELECT 1
      FROM information_schema.columns i
      WHERE i.table_schema = 'public'
        AND i.table_name = c.table_name
        AND i.column_name = c.column_name
    ) THEN 'present' ELSE 'missing' END AS observed
  FROM required_columns c
),
function_checks AS (
  SELECT
    'function name: public.' || f.function_name AS check_name,
    'present'::text AS expected,
    CASE WHEN EXISTS (
      SELECT 1
      FROM pg_proc p
      JOIN pg_namespace n ON n.oid = p.pronamespace
      WHERE n.nspname = 'public' AND p.proname = f.function_name
    ) THEN 'present (signature not verified)' ELSE 'missing' END AS observed
  FROM required_functions f
),
preauth_legacy_name_check AS (
  SELECT
    'pre-authorization legacy relation: public.pre_auth_submissions' AS check_name,
    'absent'::text AS expected,
    CASE WHEN to_regclass('public.pre_auth_submissions') IS NULL
      THEN 'absent' ELSE 'present (unexpected legacy relation)' END AS observed
),
preauth_finalizer_contract AS (
  SELECT
    'pre-authorization finalizer relation reference: security_internal.finalize_preauthorization_handoff' AS check_name,
    'canonical public.preauthorization_submissions only'::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing private finalizer'
      WHEN position('public.pre_auth_submissions' in pg_get_functiondef(p.oid)) > 0
        THEN 'references misspelled public.pre_auth_submissions'
      WHEN position('public.preauth_submissions' in pg_get_functiondef(p.oid)) > 0
        THEN 'references legacy queue-shaped public.preauth_submissions'
      WHEN position('public.preauthorization_submissions' in pg_get_functiondef(p.oid)) > 0
        THEN 'canonical public.preauthorization_submissions only'
      ELSE 'canonical handoff relation reference not found'
    END AS observed
  FROM (SELECT 1) seed
  LEFT JOIN pg_proc p
    ON p.proname = 'finalize_preauthorization_handoff'
   AND p.pronamespace = to_regnamespace('security_internal')
   AND pg_get_function_identity_arguments(p.oid) =
       'p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text'
),
preauth_finalizer_status_contract AS (
  SELECT
    'pre-authorization finalizer status semantics' AS check_name,
    'prepared handoff only; no queue status'::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing private finalizer'
      WHEN position(chr(39) || 'queued' || chr(39) in pg_get_functiondef(p.oid)) > 0
        THEN 'contains legacy queued status'
      WHEN position(chr(39) || 'prepared' || chr(39) in pg_get_functiondef(p.oid)) > 0
        THEN 'prepared handoff only; no queue status'
      ELSE 'prepared status not found'
    END AS observed
  FROM (SELECT 1) seed
  LEFT JOIN pg_proc p
    ON p.proname = 'finalize_preauthorization_handoff'
   AND p.pronamespace = to_regnamespace('security_internal')
   AND pg_get_function_identity_arguments(p.oid) =
       'p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text'
),
preauth_public_wrapper_security AS (
  SELECT
    'pre-authorization public finalizer wrapper security' AS check_name,
    'SECURITY INVOKER, empty search_path, authenticated execute, anon denied'::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing public wrapper'
      WHEN NOT p.prosecdef
       AND coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
       AND EXISTS (SELECT 1 FROM pg_roles r WHERE r.rolname = 'authenticated' AND has_function_privilege(r.oid, p.oid, 'EXECUTE'))
       AND EXISTS (SELECT 1 FROM pg_roles r WHERE r.rolname = 'anon' AND NOT has_function_privilege(r.oid, p.oid, 'EXECUTE'))
        THEN 'SECURITY INVOKER, empty search_path, authenticated execute, anon denied'
      ELSE 'security/grant contract mismatch'
    END AS observed
  FROM (SELECT 1) seed
  LEFT JOIN pg_proc p
    ON p.proname = 'finalize_preauthorization_handoff'
   AND p.pronamespace = 'public'::regnamespace
   AND pg_get_function_identity_arguments(p.oid) =
       'p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text'
),
preauth_private_finalizer_security AS (
  SELECT
    'pre-authorization private finalizer security and grants' AS check_name,
    'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing private finalizer'
      WHEN NOT p.prosecdef THEN 'private finalizer is not SECURITY DEFINER'
      WHEN NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        THEN 'private finalizer search_path is not empty'
      WHEN NOT EXISTS (
        SELECT 1 FROM pg_roles r
        WHERE r.rolname = 'authenticated'
          AND has_function_privilege(r.oid, p.oid, 'EXECUTE')
      ) THEN 'authenticated execute is missing'
      WHEN EXISTS (
        SELECT 1 FROM pg_roles r
        WHERE r.rolname = 'anon'
          AND has_function_privilege(r.oid, p.oid, 'EXECUTE')
      ) THEN 'anon or PUBLIC can execute private finalizer'
      ELSE 'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'
    END AS observed
  FROM (SELECT 1) seed
  LEFT JOIN pg_proc p
    ON p.proname = 'finalize_preauthorization_handoff'
   AND p.pronamespace = to_regnamespace('security_internal')
   AND pg_get_function_identity_arguments(p.oid) =
       'p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text'
),
permission_schema_contract AS (
  SELECT
    'permission schema compatibility: public.app_permissions, role_permissions, user_permission_overrides, user_roles' AS check_name,
    'supported RBAC relation and column contract'::text AS expected,
    CASE
      WHEN to_regclass('public.app_permissions') IS NOT NULL
       AND to_regclass('public.role_permissions') IS NOT NULL
       AND to_regclass('public.user_permission_overrides') IS NOT NULL
       AND to_regclass('public.user_roles') IS NOT NULL
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='app_permissions' AND column_name IN ('key','permission_key'))
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='role_permissions' AND column_name='role')
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='role_permissions' AND column_name='permission_key')
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='user_id')
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name='permission_key')
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_permission_overrides' AND column_name IN ('granted','allowed'))
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_roles' AND column_name='user_id')
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='user_roles' AND column_name='role')
        THEN 'supported RBAC relation and column contract'
      ELSE 'unsupported or incomplete RBAC schema'
    END AS observed
),
permission_role_contract AS (
  SELECT
    'role permission grants: claims_officer settlement and accounts_officer payments' AS check_name,
    'present in catalogue and role grants'::text AS expected,
    CASE
      WHEN schema_check.observed <> 'supported RBAC relation and column contract'
        THEN 'REVIEW: RBAC schema is incomplete; role-grant rows cannot be queried safely'
      WHEN position(
        '<missing_count>0</missing_count>' IN query_to_xml(
          $permission_check$
            SELECT count(*) AS missing_count
            FROM (VALUES
              ('claims_officer', 'claims.settlement.read'),
              ('claims_officer', 'claims.settlement.write'),
              ('accounts_officer', 'payments.read'),
              ('accounts_officer', 'payments.write')
            ) AS required(role_name, permission_key)
            WHERE NOT EXISTS (
              SELECT 1
              FROM public.role_permissions rp
              WHERE rp.role::text = required.role_name
                AND rp.permission_key = required.permission_key
                AND coalesce(to_jsonb(rp)->>'granted', 'true') = 'true'
            )
            OR NOT EXISTS (
              SELECT 1
              FROM public.app_permissions ap
              WHERE coalesce(to_jsonb(ap)->>'key', to_jsonb(ap)->>'permission_key') = required.permission_key
            )
          $permission_check$,
          false,
          true,
          ''
        )::text
      ) > 0 THEN 'present in catalogue and role grants'
      ELSE 'missing one or more required catalogue or role-grant rows'
    END AS observed
  FROM permission_schema_contract schema_check
),
receipt_month_view_contract AS (
  SELECT
    'receipt-month view: actual receipt date, security invoker and reversal exclusion' AS check_name,
    'verified'::text AS expected,
    CASE
      WHEN to_regclass('public.claims_settlement_receipt_months') IS NULL
        THEN 'missing receipt-month view'
      WHEN c.relkind <> 'v'
        THEN 'receipt-month relation is not a view'
      WHEN NOT coalesce(c.reloptions, ARRAY[]::text[]) @> ARRAY['security_invoker=true']::text[]
        THEN 'receipt-month view is not SECURITY INVOKER'
      WHEN position('receipt_date' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        THEN 'receipt-month view does not use actual receipt date'
      WHEN position('reversal_of_id' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        OR position('entry_source' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        THEN 'receipt-month view does not exclude reversed remittances'
      ELSE 'verified'
    END AS observed
  FROM (SELECT to_regclass('public.claims_settlement_receipt_months') AS relation_oid) target
  LEFT JOIN pg_class c ON c.oid = target.relation_oid
),
outstanding_certificate_view_contract AS (
  SELECT
    'outstanding view: certificate-backed WHT credits only' AS check_name,
    'verified'::text AS expected,
    CASE
      WHEN to_regclass('public.claims_outstanding_periods') IS NULL
        THEN 'missing outstanding view'
      WHEN c.relkind <> 'v'
        THEN 'outstanding relation is not a view'
      WHEN NOT coalesce(c.reloptions, ARRAY[]::text[]) @> ARRAY['security_invoker=true']::text[]
        THEN 'outstanding view is not SECURITY INVOKER'
      WHEN position('withholding_tax_receipts' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        THEN 'outstanding view does not join certificate receipts'
      WHEN position('certified_withholding_tax_amount' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        OR position('provisional_withholding_tax_amount' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        OR position('actual_withholding_tax_amount' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        THEN 'outstanding view does not separate provisional, actual and certified WHT'
      WHEN position('approved_gross_amount' IN lower(coalesce(pg_get_viewdef(c.oid, true), ''))) = 0
        THEN 'outstanding view does not use insurer-approved gross'
      ELSE 'verified'
    END AS observed
  FROM (SELECT to_regclass('public.claims_outstanding_periods') AS relation_oid) target
  LEFT JOIN pg_class c ON c.oid = target.relation_oid
),
ledger_check AS (
  SELECT
    'migration ledger: supabase_migrations.schema_migrations' AS check_name,
    'present'::text AS expected,
    CASE WHEN to_regclass('supabase_migrations.schema_migrations') IS NOT NULL
      THEN 'present (rows not counted by this diagnostic)'
      ELSE 'missing'
    END AS observed
)
SELECT
  check_name,
  expected,
  observed,
  CASE
    WHEN observed LIKE 'REVIEW:%' THEN 'REVIEW'
    WHEN observed = expected THEN 'PASS'
    WHEN observed LIKE 'present (signature%' OR observed LIKE 'present (rows%' THEN 'REVIEW'
    ELSE 'BLOCKED'
  END AS status
FROM (
  SELECT * FROM relation_checks
  UNION ALL SELECT * FROM column_checks
  UNION ALL SELECT * FROM function_checks
  UNION ALL SELECT * FROM permission_role_contract
  UNION ALL SELECT * FROM preauth_legacy_name_check
  UNION ALL SELECT * FROM preauth_finalizer_contract
  UNION ALL SELECT * FROM preauth_finalizer_status_contract
  UNION ALL SELECT * FROM preauth_public_wrapper_security
  UNION ALL SELECT * FROM preauth_private_finalizer_security
  UNION ALL SELECT * FROM permission_schema_contract
  UNION ALL SELECT * FROM receipt_month_view_contract
  UNION ALL SELECT * FROM outstanding_certificate_view_contract
  UNION ALL SELECT * FROM ledger_check
) checks
ORDER BY
  CASE
    WHEN observed = expected THEN 2
    WHEN observed LIKE 'present%' THEN 1
    ELSE 0
  END,
  check_name;
