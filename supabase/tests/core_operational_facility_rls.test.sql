-- Core operational RLS regression contracts.
-- These checks execute only in the disposable PostgreSQL migration test database.
DO $test$
DECLARE
  v_table text;
  v_expected record;
  v_policy record;
  v_count integer;
  v_expected_tables text[] := ARRAY[
    'insurance_companies','client_companies','doctors','procedures',
    'patients','claims','payments','withholding_tax'
  ];
BEGIN
  FOREACH v_table IN ARRAY v_expected_tables LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_class
       WHERE oid = format('public.%I', v_table)::regclass
         AND relrowsecurity
    ) THEN
      RAISE EXCEPTION 'RLS must remain enabled on %', v_table;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM information_schema.columns
       WHERE table_schema = 'public'
         AND table_name = v_table
         AND column_name = 'facility_id'
    ) THEN
      RAISE EXCEPTION 'Facility ownership column is required on %', v_table;
    END IF;

    SELECT count(*) INTO v_count
      FROM pg_policies
     WHERE schemaname = 'public'
       AND tablename = v_table
       AND permissive = 'PERMISSIVE'
       AND 'authenticated' = ANY(roles);
    IF v_count <> 4 THEN
      RAISE EXCEPTION 'Expected exactly four authenticated operation policies on %, found %', v_table, v_count;
    END IF;

    FOR v_policy IN
      SELECT policyname, cmd, qual, with_check
        FROM pg_policies
       WHERE schemaname = 'public'
         AND tablename = v_table
         AND permissive = 'PERMISSIVE'
         AND 'authenticated' = ANY(roles)
    LOOP
      IF v_policy.cmd IN ('SELECT','UPDATE','DELETE')
         AND (
           position('user_has_facility_access' IN coalesce(v_policy.qual,'')) = 0
           OR position('facility_id IS NOT NULL' IN coalesce(v_policy.qual,'')) = 0
         ) THEN
        RAISE EXCEPTION 'Policy %.% does not enforce facility membership in USING', v_table, v_policy.policyname;
      END IF;
      IF v_policy.cmd IN ('INSERT','UPDATE')
         AND (
           position('user_has_facility_access' IN coalesce(v_policy.with_check,'')) = 0
           OR position('facility_id IS NOT NULL' IN coalesce(v_policy.with_check,'')) = 0
         ) THEN
        RAISE EXCEPTION 'Policy %.% does not enforce facility membership in WITH CHECK', v_table, v_policy.policyname;
      END IF;
      IF coalesce(v_policy.qual,'') = 'true'
         OR coalesce(v_policy.with_check,'') = 'true' THEN
        RAISE EXCEPTION 'Unrestricted policy found on %.%', v_table, v_policy.policyname;
      END IF;
    END LOOP;
  END LOOP;

  -- Claims and payment operations must not inherit a role-only or permission-only
  -- path that can bypass facility membership.
  IF EXISTS (
    SELECT 1 FROM pg_policies
     WHERE schemaname='public'
       AND tablename IN ('claims','payments','withholding_tax','insurance_companies',
                         'client_companies','doctors','procedures','patients')
       AND policyname IN (
         'claims_select_permission','claims_insert_permission','claims_update_permission','claims_delete_admin',
         'payments_select_permission','payments_insert_permission','payments_update_permission','payments_delete_admin',
         'withholding_tax_select_permission','withholding_tax_insert_permission','withholding_tax_update_permission','withholding_tax_delete_admin',
         'permission read withholding tax','insurance_companies_select'
       )
  ) THEN
    RAISE EXCEPTION 'Legacy permission-only policies remain on facility-owned operational tables';
  END IF;
END;
$test$;
