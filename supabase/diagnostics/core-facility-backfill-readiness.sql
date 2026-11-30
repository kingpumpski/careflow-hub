-- Read-only assessment of legacy operational rows before facility backfill.
-- Safe to run against both the current production schema (where facility_id may
-- be absent) and a restored copy after the facility-column migrations.
-- This script never writes data or infers a facility assignment automatically.

WITH
facility_state AS (
  SELECT
    (SELECT count(*) FROM public.facilities) AS facility_count,
    (SELECT count(*) FROM public.facility_memberships) AS membership_count,
    (SELECT count(*) FROM public.facility_memberships WHERE status = 'active') AS active_membership_count
),
table_state AS (
  SELECT
    'insurance_companies'::text AS table_name,
    (SELECT count(*) FROM public.insurance_companies) AS total_rows,
    (SELECT count(*) FROM public.insurance_companies t WHERE to_jsonb(t)->>'facility_id' IS NOT NULL) AS assigned_rows,
    0::bigint AS candidate_rows,
    0::bigint AS conflicting_parent_rows,
    'No trusted parent relationship; requires owner-approved facility mapping'::text AS assignment_basis
  UNION ALL
  SELECT
    'client_companies',
    (SELECT count(*) FROM public.client_companies),
    (SELECT count(*) FROM public.client_companies t WHERE to_jsonb(t)->>'facility_id' IS NOT NULL),
    (SELECT count(*)
       FROM public.client_companies t
       JOIN public.insurance_companies i
         ON i.id = NULLIF(to_jsonb(t)->>'insurance_company_id','')::uuid
      WHERE to_jsonb(t)->>'facility_id' IS NULL
        AND to_jsonb(i)->>'facility_id' IS NOT NULL),
    0::bigint,
    'Candidate only where linked insurer has an established facility; verify relationship semantics'
  UNION ALL
  SELECT
    'doctors',
    (SELECT count(*) FROM public.doctors),
    (SELECT count(*) FROM public.doctors t WHERE to_jsonb(t)->>'facility_id' IS NOT NULL),
    0::bigint,
    0::bigint,
    'No trusted parent relationship; requires owner-approved facility mapping'
  UNION ALL
  SELECT
    'procedures',
    (SELECT count(*) FROM public.procedures),
    (SELECT count(*) FROM public.procedures t WHERE to_jsonb(t)->>'facility_id' IS NOT NULL),
    0::bigint,
    0::bigint,
    'No trusted parent relationship; requires owner-approved facility mapping'
  UNION ALL
  SELECT
    'patients',
    (SELECT count(*) FROM public.patients),
    (SELECT count(*) FROM public.patients t WHERE to_jsonb(t)->>'facility_id' IS NOT NULL),
    (SELECT count(*)
       FROM public.patients t
       JOIN public.insurance_companies i
         ON i.id = NULLIF(to_jsonb(t)->>'insurance_company_id','')::uuid
      WHERE to_jsonb(t)->>'facility_id' IS NULL
        AND to_jsonb(i)->>'facility_id' IS NOT NULL),
    0::bigint,
    'Candidate only where linked insurer has an established facility; verify patient ownership'
  UNION ALL
  SELECT
    'claims',
    (SELECT count(*) FROM public.claims),
    (SELECT count(*) FROM public.claims t WHERE to_jsonb(t)->>'facility_id' IS NOT NULL),
    (SELECT count(*)
       FROM public.claims c
       LEFT JOIN public.pre_authorizations p
         ON p.id = NULLIF(to_jsonb(c)->>'preauth_id','')::uuid
       LEFT JOIN public.insurance_companies i
         ON i.id = NULLIF(to_jsonb(c)->>'insurance_company_id','')::uuid
      WHERE to_jsonb(c)->>'facility_id' IS NULL
        AND (
          to_jsonb(p)->>'facility_id' IS NOT NULL
          OR to_jsonb(i)->>'facility_id' IS NOT NULL
        )
        AND NOT (
          to_jsonb(p)->>'facility_id' IS NOT NULL
          AND to_jsonb(i)->>'facility_id' IS NOT NULL
          AND to_jsonb(p)->>'facility_id' <> to_jsonb(i)->>'facility_id'
        )),
    (SELECT count(*)
       FROM public.claims c
       JOIN public.pre_authorizations p
         ON p.id = NULLIF(to_jsonb(c)->>'preauth_id','')::uuid
       JOIN public.insurance_companies i
         ON i.id = NULLIF(to_jsonb(c)->>'insurance_company_id','')::uuid
      WHERE to_jsonb(c)->>'facility_id' IS NULL
        AND to_jsonb(p)->>'facility_id' IS NOT NULL
        AND to_jsonb(i)->>'facility_id' IS NOT NULL
        AND to_jsonb(p)->>'facility_id' <> to_jsonb(i)->>'facility_id'),
    'Candidate from pre-authorization and/or insurer only when lineage agrees; mismatches require manual review'
  UNION ALL
  SELECT
    'payments',
    (SELECT count(*) FROM public.payments),
    (SELECT count(*) FROM public.payments t WHERE to_jsonb(t)->>'facility_id' IS NOT NULL),
    (SELECT count(*)
       FROM public.payments pay
       JOIN public.claims c
         ON c.id = NULLIF(to_jsonb(pay)->>'claim_id','')::uuid
      WHERE to_jsonb(pay)->>'facility_id' IS NULL
        AND to_jsonb(c)->>'facility_id' IS NOT NULL),
    0::bigint,
    'Candidate only from an assigned parent claim; payment without a claim requires manual review'
  UNION ALL
  SELECT
    'withholding_tax',
    (SELECT count(*) FROM public.withholding_tax),
    (SELECT count(*) FROM public.withholding_tax t WHERE to_jsonb(t)->>'facility_id' IS NOT NULL),
    (SELECT count(*)
       FROM public.withholding_tax w
       JOIN public.insurance_companies i
         ON i.id = NULLIF(to_jsonb(w)->>'insurance_company_id','')::uuid
      WHERE to_jsonb(w)->>'facility_id' IS NULL
        AND to_jsonb(i)->>'facility_id' IS NOT NULL),
    0::bigint,
    'Candidate only from an assigned insurer; verify insurer ownership and claim period'
)
SELECT
  ts.table_name,
  EXISTS (
    SELECT 1 FROM information_schema.columns c
     WHERE c.table_schema = 'public'
       AND c.table_name = ts.table_name
       AND c.column_name = 'facility_id'
  ) AS facility_id_column_present,
  ts.total_rows,
  ts.assigned_rows,
  (ts.total_rows - ts.assigned_rows) AS unassigned_rows,
  ts.candidate_rows,
  ts.conflicting_parent_rows,
  ts.assignment_basis,
  fs.facility_count,
  fs.membership_count,
  fs.active_membership_count,
  CASE
    WHEN NOT EXISTS (
      SELECT 1 FROM information_schema.columns c
       WHERE c.table_schema = 'public'
         AND c.table_name = ts.table_name
         AND c.column_name = 'facility_id'
    ) THEN 'BLOCKED_MISSING_FACILITY_COLUMN'
    WHEN fs.facility_count = 0 OR fs.active_membership_count = 0 THEN 'BLOCKED_NO_ACTIVE_FACILITY_MEMBERSHIPS'
    WHEN ts.total_rows = ts.assigned_rows THEN 'PASS_ALL_ROWS_ASSIGNED'
    WHEN ts.conflicting_parent_rows > 0 THEN 'REVIEW_CONFLICTING_PARENT_LINEAGE'
    WHEN ts.candidate_rows > 0 THEN 'REVIEW_CANDIDATE_BACKFILL_REQUIRES_APPROVAL'
    ELSE 'BLOCKED_UNASSIGNED_ROWS_REQUIRE_OWNER_MAPPING'
  END AS readiness
FROM table_state ts
CROSS JOIN facility_state fs
ORDER BY ts.table_name;
