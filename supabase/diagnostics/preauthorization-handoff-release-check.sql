-- Read-only release check for the prepared pre-authorization handoff contract.
-- Catalog inspection only: this script does not create or alter objects.

WITH expected_relations(relation_name, expected_state) AS (
  VALUES
    ('preauth_submissions', 'legacy insurer queue; do not reuse for prepared handoff'),
    ('pre_auth_submissions', 'must be absent; historical misspelling'),
    ('preauthorization_submissions', 'required prepared-only handoff relation'),
    ('pre_authorizations', 'required'),
    ('preauthorization_versions', 'required'),
    ('preauth_document_registry', 'required'),
    ('preauth_handoff_log', 'required')
)
SELECT 'relation'::text AS check_type, e.relation_name AS object_name,
       e.expected_state AS expectation,
       CASE
         WHEN e.relation_name = 'preauth_submissions'
           THEN CASE WHEN to_regclass('public.preauth_submissions') IS NOT NULL
                     THEN 'REVIEW_LEGACY_PRESENT' ELSE 'REVIEW_LEGACY_ABSENT' END
         WHEN e.relation_name = 'pre_auth_submissions'
           THEN CASE WHEN to_regclass('public.pre_auth_submissions') IS NULL
                     THEN 'PASS' ELSE 'BLOCKED_MISSPELLED_RELATION_PRESENT' END
         ELSE CASE WHEN to_regclass('public.' || e.relation_name) IS NOT NULL
                   THEN 'PASS' ELSE 'BLOCKED_MISSING' END
       END AS result
FROM expected_relations e
ORDER BY e.relation_name;

WITH required_columns(column_name) AS (
  VALUES ('preauth_id'), ('version_id'), ('idempotency_key'), ('submission_channel'),
         ('status'), ('recipient_manifest'), ('attachment_manifest'), ('subject'),
         ('message_body'), ('submitted_by'), ('prepared_at'), ('facility_id')
),
actual_columns AS (
  SELECT column_name FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'preauthorization_submissions'
)
SELECT 'prepared_handoff_column'::text AS check_type, r.column_name AS object_name,
       'required column on public.preauthorization_submissions'::text AS expectation,
       CASE WHEN a.column_name IS NULL THEN 'BLOCKED_MISSING' ELSE 'PASS' END AS result
FROM required_columns r LEFT JOIN actual_columns a USING (column_name)
ORDER BY r.column_name;

WITH expected_functions(schema_name, function_name, expected_security_definer) AS (
  VALUES ('public', 'finalize_preauthorization_handoff', false),
         ('security_internal', 'finalize_preauthorization_handoff', true)
),
function_rows AS (
  SELECT e.schema_name, e.function_name, e.expected_security_definer,
         p.oid, p.prosecdef, p.proconfig,
         has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_execute,
         has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute
  FROM expected_functions e
  LEFT JOIN pg_namespace n ON n.nspname = e.schema_name
  LEFT JOIN pg_proc p
    ON p.pronamespace = n.oid
   AND p.proname = e.function_name
   AND pg_get_function_identity_arguments(p.oid) =
       'p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text'
)
SELECT 'function_security'::text AS check_type,
       coalesce(schema_name, '') || '.' || function_name AS object_name,
       CASE WHEN expected_security_definer
            THEN 'SECURITY DEFINER, empty search_path, anon denied, authenticated allowed'
            ELSE 'SECURITY INVOKER, empty search_path, anon denied, authenticated allowed'
       END AS expectation,
       CASE
         WHEN oid IS NULL THEN 'BLOCKED_MISSING'
         WHEN prosecdef IS DISTINCT FROM expected_security_definer THEN 'BLOCKED_SECURITY_MODE'
         WHEN NOT coalesce(proconfig @> ARRAY['search_path=""'], false) THEN 'BLOCKED_SEARCH_PATH'
         WHEN anon_execute THEN 'BLOCKED_ANON_EXECUTE'
         WHEN NOT authenticated_execute THEN 'BLOCKED_AUTHENTICATED_EXECUTE'
         ELSE 'PASS'
       END AS result,
       prosecdef AS actual_security_definer, proconfig AS actual_settings,
       anon_execute, authenticated_execute
FROM function_rows
ORDER BY schema_name;

SELECT 'prepared_status_constraint'::text AS check_type,
       'preauthorization_submissions_status_check' AS object_name,
       'CHECK (status = prepared)'::text AS expectation,
       CASE
         WHEN c.oid IS NULL THEN 'BLOCKED_MISSING'
         WHEN pg_get_constraintdef(c.oid) ILIKE '%status%prepared%' THEN 'PASS'
         ELSE 'BLOCKED_INCOMPATIBLE'
       END AS result,
       pg_get_constraintdef(c.oid) AS actual_definition
FROM (SELECT to_regclass('public.preauthorization_submissions') AS relation_oid) t
LEFT JOIN pg_constraint c
  ON c.conrelid = t.relation_oid
 AND c.contype = 'c'
 AND c.conname = 'preauthorization_submissions_status_check';
