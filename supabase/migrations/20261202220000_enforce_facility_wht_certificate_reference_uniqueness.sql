-- Certificate references are insurer-issued identifiers and must be unique within a
-- facility, regardless of which monthly settlement period receives the evidence.
-- The original receipt migration scoped uniqueness to a single settlement period,
-- while the certificate contract requires facility-wide duplicate protection.
--
-- Fail closed if historical rows already contain duplicate normalized references.
-- Do not silently delete, rewrite or merge certificate evidence.

DO $certificate_reference_preflight$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM public.withholding_tax_receipts
    GROUP BY facility_id, lower(btrim(certificate_reference))
    HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION
      'Cannot enforce facility-wide WHT certificate reference uniqueness: duplicate normalized references already exist within a facility. Reconcile evidence before retrying.';
  END IF;
END;
$certificate_reference_preflight$;

DROP INDEX IF EXISTS public.withholding_tax_receipts_certificate_once;

CREATE UNIQUE INDEX withholding_tax_receipts_certificate_once
  ON public.withholding_tax_receipts (
    facility_id,
    lower(btrim(certificate_reference))
  );

COMMENT ON INDEX public.withholding_tax_receipts_certificate_once IS
  'A normalized insurer certificate reference may be recorded only once per facility across all settlement periods.';
