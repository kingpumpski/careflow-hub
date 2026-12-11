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
    ('withholding_tax_receipt_corrections'),
    ('claim_cases'),
    ('claim_case_events'),
    ('claim_diagnosis_drafts'),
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
    ('preauth_documents'),
    ('preauthorization_audit_events'),
    ('preauth_document_registry'),
    ('preauth_handoff_log'),
    ('preauth_email_log'),
    ('facility_letterhead_settings'),
    -- Department delegation is facility-bound and must remain separate from global RBAC.
    ('facility_departments'),
    ('department_memberships'),
    ('department_delegable_permissions'),
    ('department_permission_delegation_authorities'),
    ('department_permission_grants'),
    ('notifications')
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
    ('claims_outstanding_periods', 'certified_withholding_tax_amount'),
    ('facility_departments', 'facility_id'),
    ('facility_departments', 'code'),
    ('facility_departments', 'active'),
    ('facility_departments', 'name'),
    ('department_memberships', 'department_id'),
    ('department_memberships', 'facility_id'),
    ('department_memberships', 'facility_membership_id'),
    ('department_memberships', 'user_id'),
    ('department_memberships', 'active'),
    ('department_memberships', 'is_supervisor'),
    ('department_permission_delegation_authorities', 'supervisor_membership_id'),
    ('department_permission_delegation_authorities', 'permission_key'),
    ('department_permission_delegation_authorities', 'expires_at'),
    ('department_permission_delegation_authorities', 'revoked_at'),
    ('department_permission_delegation_authorities', 'revoked_by'),
    ('department_permission_delegation_authorities', 'revoke_reason'),
    ('department_permission_grants', 'authority_id'),
    ('department_permission_grants', 'recipient_membership_id'),
    ('department_permission_grants', 'permission_key'),
    ('department_permission_grants', 'expires_at'),
    ('department_permission_grants', 'revoked_at'),
    ('department_permission_grants', 'revoked_by'),
    ('department_permission_grants', 'revoke_reason'),
    ('notifications', 'event_type'),
    ('notifications', 'read_at')
),
required_functions(function_name) AS (
  VALUES
    ('record_settlement_exception'),
    ('transition_settlement_exception_atomic'),
    ('record_claims_settlement_remittance'),
    ('reverse_claims_settlement_remittance'),
    ('record_withholding_tax_receipt'),
    ('correct_withholding_tax_receipt'),
    ('get_configured_withholding_tax_rate'),
    ('set_facility_provisional_wht_rate'),
    ('get_report_letterhead_settings'),
    ('get_facility_letterhead_settings'),
    ('save_facility_letterhead_settings'),
    ('create_individual_claim_case'),
    ('transition_individual_claim_case'),
    ('create_facility_with_owner'),
    ('add_facility_member_by_email'),
    ('deactivate_facility_member'),
    ('finalize_preauthorization_handoff'),
    ('create_facility_department'),
    ('set_department_member'),
    ('set_facility_department_active'),
    ('get_facility_departments'),
    ('get_department_delegable_permissions'),
    ('set_department_delegable_permission'),
    ('set_department_permission_delegation_authority'),
    ('revoke_department_permission_delegation_authority'),
    ('get_department_members'),
    ('get_my_department_memberships'),
    ('get_my_department_permissions'),
    ('get_department_permission_grants'),
    ('grant_department_permission'),
    ('revoke_department_permission_grant'),
    ('get_department_permission_grant_history'),
    ('get_department_permission_delegation_authority_history')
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
   AND p.oid = to_regprocedure('security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)')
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
   AND p.oid = to_regprocedure('security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)')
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
   AND p.oid = to_regprocedure('public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)')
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
   AND p.oid = to_regprocedure('security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)')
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


sensitive_rpc_security_targets(schema_name, function_name, identity_arguments, expected_security) AS (
  VALUES
    ('public', 'get_report_letterhead_settings', '', 'invoker'),
    ('security_internal', 'get_report_letterhead_settings', '', 'definer'),
    ('public', 'record_claims_settlement_remittance', 'uuid,text,date,date,numeric,numeric,numeric,numeric', 'definer'),
    ('public', 'reverse_claims_settlement_remittance', 'uuid,text', 'definer'),
    ('public', 'record_withholding_tax_receipt', 'uuid,text,date,date,numeric,text', 'definer'),
    ('public', 'record_settlement_exception', 'uuid,text,text,text,text', 'invoker'),
    ('security_internal', 'record_settlement_exception', 'uuid,text,text,text,text', 'definer'),
    ('public', 'transition_settlement_exception_atomic', 'uuid,text,text', 'invoker'),
    ('security_internal', 'transition_settlement_exception_atomic', 'uuid,text,text', 'definer'),
    ('public', 'create_individual_claim_case', 'uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text', 'invoker'),
    ('security_internal', 'create_individual_claim_case', 'uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text', 'definer'),
    ('public', 'transition_individual_claim_case', 'uuid,text,text,numeric,numeric,text', 'invoker'),
    ('security_internal', 'transition_individual_claim_case', 'uuid,text,text,numeric,numeric,text', 'definer'),
    ('public', 'create_facility_with_owner', 'text,text,text,text,text,text', 'invoker'),
    ('security_internal', 'create_facility_with_owner', 'text,text,text,text,text,text', 'definer'),
    ('public', 'add_facility_member_by_email', 'uuid,text,text', 'invoker'),
    ('security_internal', 'add_facility_member_by_email', 'uuid,text,text', 'definer'),
    ('public', 'deactivate_facility_member', 'uuid,text', 'invoker'),
    ('security_internal', 'deactivate_facility_member', 'uuid,text', 'definer')
),
sensitive_rpc_security_contract AS (
  SELECT
    'sensitive RPC security: ' || target.schema_name || '.' || target.function_name AS check_name,
    CASE target.expected_security
      WHEN 'invoker' THEN 'SECURITY INVOKER, empty search_path, authenticated execute, anon denied'
      ELSE 'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'
    END::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing exact signature (' || target.identity_arguments || ')'
      WHEN target.expected_security = 'invoker' AND p.prosecdef
        THEN 'public wrapper must remain SECURITY INVOKER'
      WHEN target.expected_security = 'definer' AND NOT p.prosecdef
        THEN 'private helper must remain SECURITY DEFINER'
      WHEN NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        THEN 'function search_path is not empty'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
        THEN 'authenticated execute is missing'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE')
        THEN 'anon or PUBLIC can execute function'
      WHEN target.expected_security = 'invoker'
        THEN 'SECURITY INVOKER, empty search_path, authenticated execute, anon denied'
      ELSE 'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'
    END AS observed
  FROM sensitive_rpc_security_targets target
  LEFT JOIN pg_proc p
    ON p.oid = to_regprocedure(
      target.schema_name || '.' || target.function_name || '(' || target.identity_arguments || ')'
    )::oid
),
configured_wht_rate_rpc_contract AS (
  SELECT
    'facility configured WHT rate reader security' AS check_name,
    'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing exact get_configured_withholding_tax_rate(uuid) signature'
      WHEN NOT p.prosecdef THEN 'configured WHT rate reader is not SECURITY DEFINER'
      WHEN NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        THEN 'configured WHT rate reader search_path is not empty'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
        THEN 'authenticated execute is missing'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE')
        THEN 'anon or PUBLIC can execute configured WHT rate reader'
      ELSE 'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'
    END AS observed
  FROM (SELECT to_regprocedure('public.get_configured_withholding_tax_rate(uuid)') AS oid) target
  LEFT JOIN pg_proc p ON p.oid = target.oid
),
wht_receipt_rpc_contract AS (
  SELECT
    'WHT certificate RPC signature and security' AS check_name,
    'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing exact record_withholding_tax_receipt signature'
      WHEN NOT p.prosecdef THEN 'WHT receipt RPC is not SECURITY DEFINER'
      WHEN NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        THEN 'WHT receipt RPC search_path is not empty'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
        THEN 'authenticated execute is missing'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE')
        THEN 'anon or PUBLIC can execute WHT receipt RPC'
      ELSE 'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'
    END AS observed
  FROM (SELECT to_regprocedure('public.record_withholding_tax_receipt(uuid,text,date,date,numeric,text)') AS oid) target
  LEFT JOIN pg_proc p ON p.oid = target.oid
),
facility_provisional_wht_rate_rpc_contract AS (
  SELECT
    'facility provisional WHT rate setter security' AS check_name,
    'SECURITY INVOKER, empty search_path, authenticated execute, anon denied'::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing exact set_facility_provisional_wht_rate(uuid,numeric) signature'
      WHEN p.prosecdef THEN 'facility provisional WHT rate setter must remain SECURITY INVOKER'
      WHEN NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        THEN 'facility provisional WHT rate setter search_path is not empty'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
        THEN 'authenticated execute is missing'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE')
        THEN 'anon or PUBLIC can execute facility provisional WHT rate setter'
      ELSE 'SECURITY INVOKER, empty search_path, authenticated execute, anon denied'
    END AS observed
  FROM (SELECT to_regprocedure('public.set_facility_provisional_wht_rate(uuid,numeric)') AS oid) target
  LEFT JOIN pg_proc p ON p.oid = target.oid
),
wht_receipt_correction_rpc_contract AS (
  SELECT
    'WHT certificate correction RPC signature and security' AS check_name,
    'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing exact correct_withholding_tax_receipt(uuid,text) signature'
      WHEN NOT p.prosecdef THEN 'WHT certificate correction RPC is not SECURITY DEFINER'
      WHEN NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        THEN 'WHT certificate correction RPC search_path is not empty'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
        THEN 'authenticated execute is missing'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE')
        THEN 'anon or PUBLIC can execute WHT certificate correction RPC'
      ELSE 'SECURITY DEFINER, empty search_path, authenticated execute, anon denied'
    END AS observed
  FROM (SELECT to_regprocedure('public.correct_withholding_tax_receipt(uuid,text)') AS oid) target
  LEFT JOIN pg_proc p ON p.oid = target.oid
),
facility_letterhead_rpc_contract AS (
  SELECT
    'facility letterhead RPC signatures and security' AS check_name,
    'both SECURITY DEFINER, empty search_path, authenticated execute, anon denied'::text AS expected,
    CASE
      WHEN get_rpc.oid IS NULL OR save_rpc.oid IS NULL
        THEN 'missing exact facility letterhead RPC signature'
      WHEN NOT get_rpc.prosecdef OR NOT save_rpc.prosecdef
        THEN 'facility letterhead RPC is not SECURITY DEFINER'
      WHEN NOT coalesce(get_rpc.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        OR NOT coalesce(save_rpc.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        THEN 'facility letterhead RPC search_path is not empty'
      WHEN NOT has_function_privilege('authenticated', get_rpc.oid, 'EXECUTE')
        OR NOT has_function_privilege('authenticated', save_rpc.oid, 'EXECUTE')
        THEN 'authenticated execute is missing'
      WHEN has_function_privilege('anon', get_rpc.oid, 'EXECUTE')
        OR has_function_privilege('anon', save_rpc.oid, 'EXECUTE')
        THEN 'anon or PUBLIC can execute facility letterhead RPC'
      ELSE 'both SECURITY DEFINER, empty search_path, authenticated execute, anon denied'
    END AS observed
  FROM (SELECT
    to_regprocedure('public.get_facility_letterhead_settings(uuid)') AS get_oid,
    to_regprocedure('public.save_facility_letterhead_settings(uuid,jsonb)') AS save_oid
  ) target
  LEFT JOIN pg_proc get_rpc ON get_rpc.oid = target.get_oid
  LEFT JOIN pg_proc save_rpc ON save_rpc.oid = target.save_oid
),

wht_receipt_table_contract AS (
  SELECT
    'WHT certificate table RLS, append-only and duplicate protection' AS check_name,
    'RLS enabled, client writes denied, immutable trigger and unique certificate index present'::text AS expected,
    CASE
      WHEN c.oid IS NULL THEN 'WHT certificate table is missing'
      WHEN NOT c.relrowsecurity THEN 'WHT certificate table does not have RLS enabled'
      WHEN has_table_privilege('authenticated', c.oid, 'INSERT')
        OR has_table_privilege('authenticated', c.oid, 'UPDATE')
        OR has_table_privilege('authenticated', c.oid, 'DELETE')
        OR has_table_privilege('anon', c.oid, 'INSERT')
        OR has_table_privilege('anon', c.oid, 'UPDATE')
        OR has_table_privilege('anon', c.oid, 'DELETE')
        THEN 'direct client writes to WHT certificate rows are not fully revoked'
      WHEN NOT EXISTS (
        SELECT 1 FROM pg_indexes
        WHERE schemaname = 'public' AND tablename = 'withholding_tax_receipts'
          AND indexname = 'withholding_tax_receipts_certificate_once'
      ) THEN 'unique facility/period/certificate reference index is missing'
      WHEN NOT EXISTS (
        SELECT 1 FROM pg_trigger
        WHERE tgrelid = c.oid AND tgname = 'withholding_tax_receipts_immutable'
          AND NOT tgisinternal AND tgenabled <> 'D'
      ) THEN 'WHT certificate append-only trigger is missing or disabled'
      ELSE 'RLS enabled, client writes denied, immutable trigger and unique certificate index present'
    END AS observed
  FROM (SELECT to_regclass('public.withholding_tax_receipts') AS oid) target
  LEFT JOIN pg_class c ON c.oid = target.oid
),
facility_logo_bucket_contract AS (
  SELECT
    'facility logo storage bucket' AS check_name,
    'facility-logos bucket present with 2 MB image allowlist'::text AS expected,
    CASE
      WHEN b.id IS NULL THEN 'facility-logos bucket is missing'
      WHEN b.public IS DISTINCT FROM true THEN 'facility-logos bucket is not public-read'
      WHEN b.file_size_limit IS DISTINCT FROM 2097152
        OR b.allowed_mime_types IS DISTINCT FROM ARRAY['image/png','image/jpeg','image/webp']::text[]
        THEN 'facility-logos bucket limits or MIME allowlist differ'
      ELSE 'facility-logos bucket present with 2 MB image allowlist'
    END AS observed
  FROM (SELECT id, public, file_size_limit, allowed_mime_types FROM storage.buckets WHERE id = 'facility-logos') b
),

facility_logo_policy_contract AS (
  SELECT
    'facility logo storage facility-scope policies' AS check_name,
    'public read and facility-member settings.manage write policies present'::text AS expected,
    CASE
      WHEN NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage' AND tablename = 'objects'
          AND policyname = 'facility_logos_public_read' AND cmd = 'SELECT'
      ) THEN 'facility logo public-read policy is missing'
      WHEN NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage' AND tablename = 'objects'
          AND policyname = 'facility_logos_member_upload' AND cmd = 'INSERT'
          AND coalesce(with_check, '') LIKE '%user_has_facility_access%'
          AND coalesce(with_check, '') LIKE '%settings.manage%'
      ) THEN 'facility logo facility-scoped upload policy is missing or incomplete'
      WHEN NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage' AND tablename = 'objects'
          AND policyname = 'facility_logos_member_update' AND cmd = 'UPDATE'
          AND coalesce(qual, '') LIKE '%user_has_facility_access%'
          AND coalesce(with_check, '') LIKE '%user_has_facility_access%'
          AND coalesce(qual, '') LIKE '%settings.manage%'
          AND coalesce(with_check, '') LIKE '%settings.manage%'
      ) THEN 'facility logo facility-scoped update policy is missing or incomplete'
      WHEN NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage' AND tablename = 'objects'
          AND policyname = 'facility_logos_member_delete' AND cmd = 'DELETE'
          AND coalesce(qual, '') LIKE '%user_has_facility_access%'
          AND coalesce(qual, '') LIKE '%settings.manage%'
      ) THEN 'facility logo facility-scoped delete policy is missing or incomplete'
      ELSE 'public read and facility-member settings.manage write policies present'
    END AS observed
),
department_rpc_security_targets(schema_name, function_name, identity_arguments, expected_security) AS (
  VALUES
    ('public', 'create_facility_department', 'uuid,text,text,text', 'invoker'),
    ('public', 'set_department_member', 'uuid,uuid,boolean,boolean,text', 'invoker'),
    ('public', 'set_facility_department_active', 'uuid,boolean,text', 'invoker'),
    ('public', 'set_department_delegable_permission', 'text,boolean,text', 'invoker'),
    ('public', 'set_department_permission_delegation_authority', 'uuid,uuid,text,timestamp with time zone,text', 'invoker'),
    ('public', 'revoke_department_permission_delegation_authority', 'uuid,text', 'invoker'),
    ('public', 'grant_department_permission', 'uuid,uuid,text,timestamp with time zone,text', 'invoker'),
    ('public', 'revoke_department_permission_grant', 'uuid,text', 'invoker'),
    ('security_internal', 'set_department_member', 'uuid,uuid,boolean,boolean,text', 'definer'),
    ('security_internal', 'set_department_delegable_permission', 'text,boolean,text', 'definer'),
    ('security_internal', 'set_department_permission_delegation_authority', 'uuid,uuid,text,timestamp with time zone,text', 'definer'),
    ('security_internal', 'revoke_department_permission_delegation_authority', 'uuid,text', 'definer'),
    ('security_internal', 'grant_department_permission', 'uuid,uuid,text,timestamp with time zone,text', 'definer'),
    ('security_internal', 'revoke_department_permission_grant', 'uuid,text', 'definer'),
    ('security_internal', 'set_facility_department_active', 'uuid,boolean,text', 'definer')
),
department_rpc_security_contract AS (
  SELECT
    'department RPC security: ' || target.schema_name || '.' || target.function_name AS check_name,
    CASE target.expected_security
      WHEN 'invoker' THEN 'SECURITY INVOKER, empty search_path, authenticated execute, anon/PUBLIC denied'
      ELSE 'SECURITY DEFINER, empty search_path, authenticated execute, anon/PUBLIC denied'
    END::text AS expected,
    CASE
      WHEN p.oid IS NULL THEN 'missing exact signature (' || target.identity_arguments || ')'
      WHEN target.expected_security = 'invoker' AND p.prosecdef
        THEN 'public wrapper must remain SECURITY INVOKER'
      WHEN target.expected_security = 'definer' AND NOT p.prosecdef
        THEN 'internal lifecycle function must remain SECURITY DEFINER'
      WHEN NOT coalesce(p.proconfig, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
        THEN 'function search_path is not empty'
      WHEN NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
        THEN 'authenticated execute is missing'
      WHEN has_function_privilege('anon', p.oid, 'EXECUTE')
        THEN 'anon or PUBLIC can execute function'
      WHEN EXISTS (
        SELECT 1 FROM aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
        WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'
      ) THEN 'explicit PUBLIC execute remains'
      ELSE CASE target.expected_security
        WHEN 'invoker' THEN 'SECURITY INVOKER, empty search_path, authenticated execute, anon/PUBLIC denied'
        ELSE 'SECURITY DEFINER, empty search_path, authenticated execute, anon/PUBLIC denied'
      END
    END AS observed
  FROM department_rpc_security_targets target
  LEFT JOIN pg_proc p
    ON p.oid = to_regprocedure(
      target.schema_name || '.' || target.function_name || '(' || target.identity_arguments || ')'
    )::oid
),
department_lifecycle_mutex_contract AS (
  SELECT
    'department permission lifecycle mutex and trigger ordering' AS check_name,
    'private transaction advisory mutex and BEFORE UPDATE STATEMENT membership trigger present'::text AS expected,
    CASE
      WHEN lock_fn.oid IS NULL THEN 'department lifecycle mutex function is missing'
      WHEN position('pg_advisory_xact_lock(1413696847, 1)' IN pg_get_functiondef(lock_fn.oid)) = 0
        THEN 'department lifecycle mutex namespace or transaction lock is missing'
      WHEN has_function_privilege('authenticated', lock_fn.oid, 'EXECUTE')
        OR has_function_privilege('anon', lock_fn.oid, 'EXECUTE')
        OR EXISTS (
          SELECT 1 FROM aclexplode(coalesce(lock_fn.proacl, acldefault('f', lock_fn.proowner))) a
          WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'
        ) THEN 'department lifecycle mutex must not be executable by clients or PUBLIC'
      WHEN trigger_row.oid IS NULL THEN 'facility membership BEFORE UPDATE STATEMENT mutex trigger is missing'
      ELSE 'private transaction advisory mutex and BEFORE UPDATE STATEMENT membership trigger present'
    END AS observed
  FROM (SELECT to_regprocedure('security_internal.lock_department_permission_lifecycle()') AS oid) target
  LEFT JOIN pg_proc lock_fn ON lock_fn.oid = target.oid
  LEFT JOIN pg_trigger trigger_row
    ON trigger_row.tgrelid = to_regclass('public.facility_memberships')
   AND trigger_row.tgname = 'lock_department_lifecycle_before_facility_membership_status'
   AND NOT trigger_row.tgisinternal
   AND (trigger_row.tgtype & 2) = 2
   AND (trigger_row.tgtype & 16) = 16
   AND (trigger_row.tgtype & 1) = 0
   AND trigger_row.tgfoid = to_regprocedure('security_internal.lock_department_lifecycle_before_facility_membership_status()')
),
anonymous_operational_acl_contract AS (
  SELECT
    'anonymous operational table ACLs: ' || t.table_name AS check_name,
    'anon and PUBLIC have no SELECT/INSERT/UPDATE/DELETE'::text AS expected,
    CASE
      WHEN c.oid IS NULL THEN 'relation missing'
      WHEN has_table_privilege('anon', c.oid, 'SELECT')
        OR has_table_privilege('anon', c.oid, 'INSERT')
        OR has_table_privilege('anon', c.oid, 'UPDATE')
        OR has_table_privilege('anon', c.oid, 'DELETE')
        OR EXISTS (
          SELECT 1 FROM aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
          WHERE a.grantee = 0 AND a.privilege_type IN ('SELECT','INSERT','UPDATE','DELETE')
        ) THEN 'REVIEW: anon/PUBLIC table grants remain; verify RLS and remove unnecessary grants through a separately reviewed migration'
      ELSE 'anon and PUBLIC have no SELECT/INSERT/UPDATE/DELETE'
    END AS observed
  FROM (VALUES
    ('app_permissions'), ('claims'), ('claims_settlement_periods'),
    ('claims_settlement_remittances'), ('claims_settlement_receipt_months'),
    ('claim_cases'), ('claim_case_events'), ('claim_diagnosis_drafts'),
    ('client_companies'), ('doctors'), ('facilities'), ('facility_memberships'),
    ('facility_letterhead_settings'), ('insurance_companies'), ('patients'),
    ('payments'), ('pre_authorizations'), ('preauth_document_registry'),
    ('preauth_documents'), ('preauth_email_log'), ('preauth_handoff_log'),
    ('preauth_items'), ('preauthorization_audit_events'),
    ('preauthorization_submissions'), ('preauthorization_versions'),
    ('facility_departments'), ('department_memberships'),
    ('department_delegable_permissions'), ('department_permission_delegation_authorities'),
    ('department_permission_grants'), ('notifications'),
    ('procedures'), ('role_permissions'), ('settlement_exceptions'),
    ('settlement_exception_audit_events'), ('user_permission_overrides'),
    ('user_roles'), ('withholding_tax'), ('withholding_tax_receipts'),
    ('withholding_tax_receipt_corrections'), ('claims_outstanding_periods')
  ) AS t(table_name)
  LEFT JOIN pg_class c ON c.oid = to_regclass(format('public.%I', t.table_name))
),
default_privilege_acl_inventory AS (
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'owner', pg_get_userbyid(d.defaclrole),
    'object_type', d.defaclobjtype,
    'schema', n.nspname,
    'grantee', CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE r.rolname END,
    'privilege', a.privilege_type
  ) ORDER BY pg_get_userbyid(d.defaclrole), d.defaclobjtype, r.rolname, a.privilege_type), '[]'::jsonb) AS details
  FROM pg_default_acl d
  JOIN pg_namespace n ON n.oid = d.defaclnamespace
  CROSS JOIN LATERAL aclexplode(d.defaclacl) a
  LEFT JOIN pg_roles r ON r.oid = a.grantee
  WHERE n.nspname = 'public'
    AND d.defaclobjtype IN ('r', 'S', 'f')
    AND (a.grantee = 0 OR r.rolname = 'anon')
),
default_privilege_acl_contract AS (
  SELECT
    'inventory: anonymous/PUBLIC default privileges in public schema' AS check_name,
    'no anon/PUBLIC default privileges for tables, sequences or functions'::text AS expected,
    CASE
      WHEN details = '[]'::jsonb THEN 'no anon/PUBLIC default privileges for tables, sequences or functions'
      ELSE 'REVIEW: anon/PUBLIC default ACLs can grant privileges automatically to future objects: ' || details::text
    END AS observed
  FROM default_privilege_acl_inventory
),
inspected_tables(table_name) AS (
  SELECT relation_name FROM required_relations
  UNION
  SELECT table_name FROM (VALUES
    ('insurance_companies'), ('client_companies'), ('doctors'), ('procedures'),
    ('patients'), ('claims'), ('payments'), ('withholding_tax')
  ) AS core(table_name)
),
table_access_inventory AS (
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'table', t.table_name,
    'owner', pg_get_userbyid(c.relowner),
    'rls_enabled', c.relrowsecurity,
    'rls_forced', c.relforcerowsecurity,
    'acl', COALESCE(c.relacl::text, '<default ACL>')
  ) ORDER BY t.table_name), '[]'::jsonb) AS details
  FROM inspected_tables t
  LEFT JOIN pg_class c ON c.oid = to_regclass(format('public.%I', t.table_name))
),
policy_definition_inventory AS (
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'table', p.tablename,
    'policy', p.policyname,
    'permissive', p.permissive,
    'command', p.cmd,
    'roles', p.roles,
    'using', p.qual,
    'with_check', p.with_check
  ) ORDER BY p.tablename, p.policyname), '[]'::jsonb) AS details
  FROM pg_policies p
  JOIN inspected_tables t ON t.table_name = p.tablename
  WHERE p.schemaname = 'public'
),
table_access_inventory_check AS (
  SELECT 'inventory: table owner, RLS flags and raw ACLs' AS check_name,
    'manual least-privilege review required'::text AS expected, details::text AS observed
  FROM table_access_inventory
),
policy_definition_inventory_check AS (
  SELECT 'inventory: exact RLS policy definitions' AS check_name,
    'manual predicate and role review required'::text AS expected, details::text AS observed
  FROM policy_definition_inventory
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
    WHEN check_name LIKE 'inventory:%' THEN 'REVIEW'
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
  UNION ALL SELECT * FROM sensitive_rpc_security_contract
  UNION ALL SELECT * FROM configured_wht_rate_rpc_contract
  UNION ALL SELECT * FROM wht_receipt_rpc_contract
  UNION ALL SELECT * FROM facility_provisional_wht_rate_rpc_contract
  UNION ALL SELECT * FROM wht_receipt_correction_rpc_contract
  UNION ALL SELECT * FROM wht_receipt_table_contract
  UNION ALL SELECT * FROM facility_letterhead_rpc_contract
  UNION ALL SELECT * FROM department_rpc_security_contract
  UNION ALL SELECT * FROM department_lifecycle_mutex_contract
  UNION ALL SELECT * FROM facility_logo_bucket_contract
  UNION ALL SELECT * FROM facility_logo_policy_contract
  UNION ALL SELECT * FROM anonymous_operational_acl_contract
  UNION ALL SELECT * FROM table_access_inventory_check
  UNION ALL SELECT * FROM policy_definition_inventory_check
  UNION ALL SELECT * FROM default_privilege_acl_contract
  UNION ALL SELECT * FROM ledger_check
) checks
ORDER BY
  CASE
    WHEN observed = expected THEN 2
    WHEN observed LIKE 'present%' THEN 1
    ELSE 0
  END,
  check_name;
