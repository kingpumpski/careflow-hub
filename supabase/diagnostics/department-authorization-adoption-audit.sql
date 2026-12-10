-- READ-ONLY audit of department authorization adoption by operational module.
-- Run after a disposable full migration replay and separately against production.
-- This query reads PostgreSQL catalogs only; it performs no DDL, DML, grants or data assignment.
-- A facility_id is not evidence of department ownership.

WITH expected_modules(module_name, table_name, department_scope, decision_note) AS (
  VALUES
    ('Individual claim cases','claim_cases','required','Explicit department context; claim-case policies and lifecycle RPCs must use the context resolver.'),
    ('Claim case events','claim_case_events','required','Event department must remain consistent with the parent claim case.'),
    ('Core claims','claims','not-established','Facility-scoped source; no department ownership may be inferred.'),
    ('Patients','patients','not-established','Facility-scoped source; define clinical/work-queue ownership before adoption.'),
    ('Payments','payments','not-established','Facility-scoped financial source; preserve Accounts/Claims segregation of duties.'),
    ('Withholding tax','withholding_tax','not-established','Facility-scoped financial source; no certificate ownership inference.'),
    ('Settlement periods','claims_settlement_periods','not-established','Facility/insurer/period scoped; decide facility-wide vs explicit departmental work item.'),
    ('Settlement remittances','claims_settlement_remittances','not-established','Inherits settlement-period facility context; no department owner established.'),
    ('Settlement receipt months','claims_settlement_receipt_months','not-established','Facility/insurer/month aggregation; no department owner established.'),
    ('Settlement exceptions','settlement_exceptions','not-established','Facility-scoped exception lifecycle; explicit department assignment required before adoption.'),
    ('WHT receipts','withholding_tax_receipts','not-established','Facility/insurer/settlement/ledger-linked certificate record.'),
    ('WHT receipt corrections','withholding_tax_receipt_corrections','not-established','Financial correction record; segregation-of-duties review required.'),
    ('Claim diagnosis drafts','claim_diagnosis_drafts','not-established','Facility/insurer scoped; define claim-case or queue ownership.'),
    ('Pre-authorizations','pre_authorizations','not-established','Facility-scoped document preparation; submission remains external.'),
    ('Pre-authorization items','preauth_items','not-established','Must inherit authoritative parent request context.'),
    ('Pre-authorization versions','preauthorization_versions','not-established','Must inherit authoritative parent request context.'),
    ('Prepared submissions','preauthorization_submissions','not-established','Prepared handoff artifact, not the external submission authority.'),
    ('Prepared documents','preauth_documents','not-established','Facility-scoped document records; define parent/queue ownership.'),
    ('Facility letterhead settings','facility_letterhead_settings','facility-only','Facility branding/configuration; no department partition expected.'),
    ('Insurance companies','insurance_companies','facility-only','Shared facility master data unless product governance decides otherwise.'),
    ('Client companies','client_companies','facility-only','Shared facility master data unless product governance decides otherwise.'),
    ('Doctors','doctors','facility-only','Shared facility master data unless product governance decides otherwise.'),
    ('Procedures','procedures','facility-only','Shared facility master data unless product governance decides otherwise.')
),
catalog AS (
  SELECT
    e.*,
    to_regclass('public.' || e.table_name) AS relation_oid,
    EXISTS (
      SELECT 1 FROM information_schema.columns c
       WHERE c.table_schema='public'
         AND c.table_name=e.table_name
         AND c.column_name='facility_id'
    ) AS has_facility_id,
    EXISTS (
      SELECT 1 FROM information_schema.columns c
       WHERE c.table_schema='public'
         AND c.table_name=e.table_name
         AND c.column_name='department_id'
    ) AS has_department_id,
    coalesce((
      SELECT bool_or(
        position('current_user_has_permission_in_department' IN lower(coalesce(p.qual,'') || ' ' || coalesce(p.with_check,''))) > 0
      )
      FROM pg_policies p
      WHERE p.schemaname='public' AND p.tablename=e.table_name
    ), false) AS has_context_aware_policy
  FROM expected_modules e
),
claim_rpc AS (
  SELECT
    bool_and(
      p.oid IS NOT NULL
      AND position('current_user_has_permission_in_department' IN lower(pg_get_functiondef(p.oid))) > 0
    ) AS lifecycle_rpcs_use_context_resolver
  FROM (VALUES
    ('public.create_individual_claim_case(uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text)'::regprocedure),
    ('public.transition_individual_claim_case(uuid,text,text,numeric,numeric,text)'::regprocedure)
  ) expected(signature)
  LEFT JOIN pg_proc p ON p.oid=expected.signature
)
SELECT
  c.module_name,
  c.table_name,
  CASE
    WHEN c.relation_oid IS NULL THEN 'MISSING_RELATION'
    WHEN NOT c.has_facility_id THEN 'BLOCKED_NO_FACILITY_CONTEXT'
    WHEN c.department_scope='required' AND NOT c.has_department_id THEN 'BLOCKED_NO_DEPARTMENT_CONTEXT'
    WHEN c.department_scope='required' AND NOT c.has_context_aware_policy THEN 'BLOCKED_POLICY_NOT_USING_CONTEXT_RESOLVER'
    WHEN c.department_scope='required' AND c.table_name='claim_cases'
      AND NOT coalesce((SELECT lifecycle_rpcs_use_context_resolver FROM claim_rpc),false)
      THEN 'BLOCKED_LIFECYCLE_RPC_NOT_USING_CONTEXT_RESOLVER'
    WHEN c.department_scope='required' THEN 'DEPARTMENT_CONTEXT_IMPLEMENTED_SOURCE_REVIEW_REQUIRED'
    WHEN c.department_scope='not-established' AND c.has_department_id THEN 'REVIEW_EXISTING_DEPARTMENT_COLUMN_AND_CONSTRAINTS'
    WHEN c.department_scope='not-established' THEN 'FACILITY_ONLY_NO_DEPARTMENT_OWNER_ESTABLISHED'
    ELSE 'FACILITY_SCOPE_INTENTIONAL_REVIEW'
  END AS adoption_status,
  c.has_facility_id,
  c.has_department_id,
  c.has_context_aware_policy,
  c.decision_note
FROM catalog c
ORDER BY
  CASE c.department_scope WHEN 'required' THEN 0 WHEN 'not-established' THEN 1 ELSE 2 END,
  c.module_name;
