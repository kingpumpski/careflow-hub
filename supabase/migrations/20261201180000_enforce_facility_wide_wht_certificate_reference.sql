-- A GRA certificate reference identifies one certificate for a facility, not one
-- certificate per claims month. Prevent the same evidence from being credited
-- against multiple settlement periods in the same facility.
DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM public.withholding_tax_receipts
    GROUP BY facility_id, lower(btrim(certificate_reference))
    HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION
      'Duplicate normalized WHT certificate references exist within a facility; reconcile them before applying facility-wide uniqueness.'
      USING ERRCODE = '23505';
  END IF;
END;
$$;

DROP INDEX IF EXISTS public.withholding_tax_receipts_certificate_once;

CREATE UNIQUE INDEX withholding_tax_receipts_certificate_once
  ON public.withholding_tax_receipts (
    facility_id,
    lower(btrim(certificate_reference))
  );

COMMENT ON INDEX public.withholding_tax_receipts_certificate_once IS
  'A normalized insurer tax certificate reference can be recorded only once per facility, regardless of settlement period.';
