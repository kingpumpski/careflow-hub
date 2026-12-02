-- API roles must never receive structural table privileges in the exposed
-- application schema. These privileges bypass row-level authorization or allow
-- schema-level mutation and are not required by ordinary application requests.
--
-- Preserve existing SELECT/INSERT/UPDATE/DELETE grants and RLS policies; this
-- migration only removes TRUNCATE, TRIGGER, REFERENCES and PostgreSQL 17 MAINTAIN.

REVOKE TRUNCATE, TRIGGER, REFERENCES, MAINTAIN
ON ALL TABLES IN SCHEMA public
FROM anon, authenticated;

-- Supabase migrations create application tables as postgres. Prevent these
-- structural privileges from being reintroduced by the postgres default ACL.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE TRUNCATE, TRIGGER, REFERENCES, MAINTAIN
ON TABLES
FROM anon, authenticated;
