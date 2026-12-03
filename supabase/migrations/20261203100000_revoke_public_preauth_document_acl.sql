-- The duplicate preauthorization document migrations create the same table
-- through different definitions. The integrity variant revokes direct writes
-- from API roles but does not revoke inherited PUBLIC privileges. Close that
-- gap explicitly while preserving authenticated reads through the RLS policy.
REVOKE ALL ON TABLE public.preauth_documents FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.preauth_documents TO authenticated;
