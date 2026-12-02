-- Anonymous access to operational and financial records must be denied by ACL,
-- and the legacy outstanding view must evaluate underlying RLS as its caller.
DO $anon_acl$
DECLARE
  v_relation regclass;
  v_name text;
  v_relations text[] := ARRAY[
    'system_settings',
    'security_audit_log',
    'profiles',
    'procedure_templates',
    'preauth_versions',
    'preauth_submissions',
    'preauth_insurer_tariffs',
    'preauth_client_suggestions',
    'preauth_catalog_items',
    'notifications',
    'diagnosis_codes',
    'chat_messages',
    'audit_logs',
    'app_permissions',
    'claims',
    'claims_settlement_periods',
    'client_companies',
    'doctors',
    'facilities',
    'facility_memberships',
    'insurance_companies',
    'ledger_entries',
    'patients',
    'payments',
    'pre_authorizations',
    'preauth_document_registry',
    'preauth_email_log',
    'preauth_handoff_log',
    'preauth_items',
    'preauthorization_submissions',
    'preauthorization_versions',
    'procedures',
    'role_permissions',
    'user_permission_overrides',
    'user_roles',
    'withholding_tax',
    'claims_outstanding_periods'
  ];
BEGIN
  FOREACH v_name IN ARRAY v_relations LOOP
    v_relation := to_regclass(format('public.%I', v_name));
    IF v_relation IS NULL THEN
      RAISE EXCEPTION 'Expected operational relation public.% is missing', v_name;
    END IF;

    IF has_table_privilege('anon', v_relation, 'SELECT')
       OR has_table_privilege('anon', v_relation, 'INSERT')
       OR has_table_privilege('anon', v_relation, 'UPDATE')
       OR has_table_privilege('anon', v_relation, 'DELETE')
       OR has_table_privilege('anon', v_relation, 'TRUNCATE')
       OR has_table_privilege('anon', v_relation, 'REFERENCES')
       OR has_table_privilege('anon', v_relation, 'TRIGGER') THEN
      RAISE EXCEPTION 'Anonymous role retains table privileges on public.%', v_name;
    END IF;
  END LOOP;

  IF NOT has_table_privilege('authenticated', 'public.claims_outstanding_periods', 'SELECT') THEN
    RAISE EXCEPTION 'Authenticated users must retain access to the outstanding view';
  END IF;

  IF NOT has_table_privilege('authenticated', 'public.claims', 'SELECT')
     OR NOT has_table_privilege('authenticated', 'public.payments', 'SELECT')
     OR NOT has_table_privilege('authenticated', 'public.withholding_tax', 'SELECT') THEN
    RAISE EXCEPTION 'Authenticated operational read grants must remain intact';
  END IF;
END;
$anon_acl$;

DO $view_security$
DECLARE
  v_view oid := 'public.claims_outstanding_periods'::regclass;
  v_options text[];
BEGIN
  SELECT reloptions INTO v_options FROM pg_class WHERE oid = v_view;
  IF NOT coalesce(v_options, ARRAY[]::text[]) @> ARRAY['security_invoker=true']::text[] THEN
    RAISE EXCEPTION 'claims_outstanding_periods must use security_invoker=true';
  END IF;
END;
$view_security$;
