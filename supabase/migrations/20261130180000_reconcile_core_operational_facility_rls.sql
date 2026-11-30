-- Reconcile the final core operational RLS policies with facility tenancy.
--
-- Historical permission-only migrations (20260908190000 and 20260910230000)
-- replaced earlier facility-scoped policies. Because permissive policies are
-- OR-combined, a permission-only policy can expose rows across facilities.
-- This migration is deliberately fail-closed for legacy rows whose facility_id
-- remains NULL: those rows require a separately approved data-owner backfill.
--
-- This migration does not assign facilities, seed memberships, or change data.

DO $$
DECLARE
  v_table text;
  v_policy record;
BEGIN
  FOREACH v_table IN ARRAY ARRAY[
    'insurance_companies',
    'client_companies',
    'doctors',
    'procedures',
    'patients',
    'claims',
    'payments',
    'withholding_tax'
  ] LOOP
    FOR v_policy IN
      SELECT policyname
      FROM pg_policies
      WHERE schemaname = 'public'
        AND tablename = v_table
    LOOP
      EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', v_policy.policyname, v_table);
    END LOOP;
  END LOOP;
END;
$$;

-- Insurance company reference data is visible only inside the owning facility
-- to users whose workflow requires the insurer record.
CREATE POLICY insurance_companies_facility_select
  ON public.insurance_companies FOR SELECT TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('masterdata.write')
      OR security_internal.current_user_has_permission('claims.read')
      OR security_internal.current_user_has_permission('payments.read')
      OR security_internal.current_user_has_permission('preauth.read')
      OR security_internal.current_user_has_permission('reports.read')
      OR security_internal.current_user_has_permission('analytics.read')
    )
  );
CREATE POLICY insurance_companies_facility_insert
  ON public.insurance_companies FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  );
CREATE POLICY insurance_companies_facility_update
  ON public.insurance_companies FOR UPDATE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  )
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  );
CREATE POLICY insurance_companies_facility_delete
  ON public.insurance_companies FOR DELETE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_any_role(ARRAY['superuser','admin']::public.app_role[])
  );

-- Client company records are used by claims and master-data workflows.
CREATE POLICY client_companies_facility_select
  ON public.client_companies FOR SELECT TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('masterdata.write')
      OR security_internal.current_user_has_permission('claims.read')
    )
  );
CREATE POLICY client_companies_facility_insert
  ON public.client_companies FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  );
CREATE POLICY client_companies_facility_update
  ON public.client_companies FOR UPDATE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  )
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  );
CREATE POLICY client_companies_facility_delete
  ON public.client_companies FOR DELETE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_any_role(ARRAY['superuser','admin']::public.app_role[])
  );

-- Doctors and procedures are shared workflow reference data within one facility.
CREATE POLICY doctors_facility_select
  ON public.doctors FOR SELECT TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('masterdata.write')
      OR security_internal.current_user_has_permission('preauth.read')
      OR security_internal.current_user_has_permission('claims.read')
    )
  );
CREATE POLICY doctors_facility_insert
  ON public.doctors FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  );
CREATE POLICY doctors_facility_update
  ON public.doctors FOR UPDATE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  )
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  );
CREATE POLICY doctors_facility_delete
  ON public.doctors FOR DELETE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_any_role(ARRAY['superuser','admin']::public.app_role[])
  );

CREATE POLICY procedures_facility_select
  ON public.procedures FOR SELECT TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('masterdata.write')
      OR security_internal.current_user_has_permission('preauth.read')
      OR security_internal.current_user_has_permission('claims.read')
    )
  );
CREATE POLICY procedures_facility_insert
  ON public.procedures FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  );
CREATE POLICY procedures_facility_update
  ON public.procedures FOR UPDATE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  )
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('masterdata.write')
  );
CREATE POLICY procedures_facility_delete
  ON public.procedures FOR DELETE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_any_role(ARRAY['superuser','admin']::public.app_role[])
  );

-- Patient records support both claims and pre-authorization workflows.
CREATE POLICY patients_facility_select
  ON public.patients FOR SELECT TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('claims.read')
      OR security_internal.current_user_has_permission('preauth.read')
    )
  );
CREATE POLICY patients_facility_insert
  ON public.patients FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('claims.write')
      OR security_internal.current_user_has_permission('preauth.write')
    )
  );
CREATE POLICY patients_facility_update
  ON public.patients FOR UPDATE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('claims.write')
      OR security_internal.current_user_has_permission('preauth.write')
    )
  )
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('claims.write')
      OR security_internal.current_user_has_permission('preauth.write')
    )
  );
CREATE POLICY patients_facility_delete
  ON public.patients FOR DELETE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_any_role(ARRAY['superuser','admin']::public.app_role[])
  );

-- Submitted claims: claims permissions plus facility membership.
CREATE POLICY claims_facility_select
  ON public.claims FOR SELECT TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('claims.read')
  );
CREATE POLICY claims_facility_insert
  ON public.claims FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('claims.write')
  );
CREATE POLICY claims_facility_update
  ON public.claims FOR UPDATE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('claims.write')
  )
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('claims.write')
  );
CREATE POLICY claims_facility_delete
  ON public.claims FOR DELETE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_any_role(ARRAY['superuser','admin']::public.app_role[])
  );

-- Payments and receipt capture belong to the same facility as the claim cycle.
CREATE POLICY payments_facility_select
  ON public.payments FOR SELECT TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('payments.read')
  );
CREATE POLICY payments_facility_insert
  ON public.payments FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('payments.write')
  );
CREATE POLICY payments_facility_update
  ON public.payments FOR UPDATE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('payments.write')
  )
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('payments.write')
  );
CREATE POLICY payments_facility_delete
  ON public.payments FOR DELETE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_any_role(ARRAY['superuser','admin']::public.app_role[])
  );

-- WHT is readable by payment, ledger and reporting users; mutations require
-- a finance write permission and remain facility-scoped.
CREATE POLICY withholding_tax_facility_select
  ON public.withholding_tax FOR SELECT TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('payments.read')
      OR security_internal.current_user_has_permission('ledger.read')
      OR security_internal.current_user_has_permission('reports.read')
    )
  );
CREATE POLICY withholding_tax_facility_insert
  ON public.withholding_tax FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('payments.write')
      OR security_internal.current_user_has_permission('ledger.write')
    )
  );
CREATE POLICY withholding_tax_facility_update
  ON public.withholding_tax FOR UPDATE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('payments.write')
      OR security_internal.current_user_has_permission('ledger.write')
    )
  )
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND (
      security_internal.current_user_has_permission('payments.write')
      OR security_internal.current_user_has_permission('ledger.write')
    )
  );
CREATE POLICY withholding_tax_facility_delete
  ON public.withholding_tax FOR DELETE TO authenticated
  USING (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_any_role(ARRAY['superuser','admin']::public.app_role[])
  );

REVOKE ALL ON TABLE
  public.insurance_companies,
  public.client_companies,
  public.doctors,
  public.procedures,
  public.patients,
  public.claims,
  public.payments,
  public.withholding_tax
FROM anon;

COMMENT ON TABLE public.claims IS
  'Facility-scoped claims source. Legacy rows without facility_id remain inaccessible to ordinary authenticated users until an approved backfill.';
COMMENT ON TABLE public.payments IS
  'Facility-scoped payment source. Legacy rows without facility_id remain inaccessible to ordinary authenticated users until an approved backfill.';
COMMENT ON TABLE public.withholding_tax IS
  'Facility-scoped WHT source. Legacy rows without facility_id remain inaccessible to ordinary authenticated users until an approved backfill.';
