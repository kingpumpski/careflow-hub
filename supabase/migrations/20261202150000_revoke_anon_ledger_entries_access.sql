-- Close the remaining anonymous ACL gap on the general ledger.
-- This is a forward-only follow-up: do not rewrite the already merged revocation migration.
-- REVOKE from PUBLIC as well as anon because anon inherits PUBLIC privileges.
REVOKE ALL ON TABLE public.ledger_entries FROM PUBLIC, anon;

COMMENT ON TABLE public.ledger_entries IS
  'Financial journal. Anonymous access is denied at the table ACL; authenticated access remains subject to existing RLS and permission policies.';
