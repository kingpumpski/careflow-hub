-- Reconcile legacy permissive ledger policies with the facility-scoped contract.
-- PostgreSQL combines permissive RLS policies with OR: retaining the older
-- permission-only policies would bypass facility membership checks.
-- Certified WHT journal rows may only be created by the SECURITY DEFINER
-- certificate receipt RPC, never by direct authenticated ledger inserts.

DROP POLICY IF EXISTS "Permission read ledger entries" ON public.ledger_entries;
DROP POLICY IF EXISTS "Permission insert ledger entries" ON public.ledger_entries;
DROP POLICY IF EXISTS "Permission update ledger entries" ON public.ledger_entries;
DROP POLICY IF EXISTS "Permission delete ledger entries" ON public.ledger_entries;

DROP POLICY IF EXISTS "ledger_read_permission" ON public.ledger_entries;
DROP POLICY IF EXISTS "ledger_insert_permission" ON public.ledger_entries;
DROP POLICY IF EXISTS "ledger_update_permission" ON public.ledger_entries;
DROP POLICY IF EXISTS "ledger_delete_admin" ON public.ledger_entries;

DROP POLICY IF EXISTS ledger_entries_facility_insert ON public.ledger_entries;
CREATE POLICY ledger_entries_facility_insert
  ON public.ledger_entries
  FOR INSERT TO authenticated
  WITH CHECK (
    facility_id IS NOT NULL
    AND security_internal.user_has_facility_access(facility_id)
    AND security_internal.current_user_has_permission('ledger.write')
    AND COALESCE(entry_type, '') NOT IN (
      'withholding_tax_receipt',
      'withholding_tax_provisional_reversal'
    )
  );

-- Prevent a normal ledger edit from changing an ordinary row into a protected
-- WHT journal row. Deletes/updates of already protected rows remain forbidden.
CREATE OR REPLACE FUNCTION public.prevent_certified_wht_ledger_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF OLD.entry_type IN ('withholding_tax_receipt', 'withholding_tax_provisional_reversal')
     OR (
       TG_OP = 'UPDATE'
       AND NEW.entry_type IN ('withholding_tax_receipt', 'withholding_tax_provisional_reversal')
     ) THEN
    RAISE EXCEPTION 'Certified WHT ledger postings are immutable; record a separately authorized compensating journal instead.';
  END IF;
  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.prevent_certified_wht_ledger_mutation() FROM PUBLIC, anon, authenticated;

COMMENT ON POLICY ledger_entries_facility_insert ON public.ledger_entries IS
  'Authenticated direct ledger inserts require facility membership and ledger.write; certificate WHT journal types are reserved for the atomic certificate RPC.';
