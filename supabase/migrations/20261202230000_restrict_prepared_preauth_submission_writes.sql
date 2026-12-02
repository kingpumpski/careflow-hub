-- Prepared handoff records are created only by the permission-checked finalizer.
-- The SECURITY INVOKER API wrapper delegates to a private SECURITY DEFINER helper;
-- direct PostgREST table inserts would bypass that helper's idempotency, frozen
-- snapshot, document registry and handoff-log transaction.

REVOKE INSERT, UPDATE, DELETE
  ON TABLE public.preauthorization_submissions
  FROM PUBLIC, anon, authenticated;

GRANT SELECT
  ON TABLE public.preauthorization_submissions
  TO authenticated;

DROP POLICY IF EXISTS preauthorization_submissions_insert_facility
  ON public.preauthorization_submissions;

COMMENT ON TABLE public.preauthorization_submissions IS
  'Prepared-only email handoff evidence. Authenticated clients read through facility-scoped RLS; creation is restricted to the permission-checked finalizer RPC.';
