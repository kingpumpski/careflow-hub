-- Run with: supabase test db
-- API roles must not have structural table privileges on application tables.

DO $public_table_structural_acl$
DECLARE
  v_role text;
  v_table record;
  v_privilege text;
BEGIN
  FOREACH v_role IN ARRAY ARRAY['anon','authenticated'] LOOP
    FOR v_table IN
      SELECT c.oid, n.nspname, c.relname
      FROM pg_class c
      JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='public'
        AND c.relkind IN ('r','p')
    LOOP
      FOREACH v_privilege IN ARRAY ARRAY['TRUNCATE','TRIGGER','REFERENCES','MAINTAIN'] LOOP
        IF has_table_privilege(v_role,v_table.oid,v_privilege) THEN
          RAISE EXCEPTION 'Role % retains % on %.%',v_role,v_privilege,v_table.nspname,v_table.relname;
        END IF;
      END LOOP;
    END LOOP;
  END LOOP;
END;
$public_table_structural_acl$;

DO $postgres_default_structural_acl$
DECLARE
  v_anon oid := 'anon'::regrole;
  v_authenticated oid := 'authenticated'::regrole;
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_default_acl d
    JOIN pg_namespace n ON n.oid=d.defaclnamespace
    CROSS JOIN LATERAL aclexplode(d.defaclacl) acl
    WHERE d.defaclrole='postgres'::regrole
      AND n.nspname='public'
      AND d.defaclobjtype='r'
      AND acl.grantee IN (v_anon,v_authenticated)
      AND acl.privilege_type IN ('TRUNCATE','TRIGGER','REFERENCES','MAINTAIN')
  ) THEN
    RAISE EXCEPTION 'Postgres public-table default ACL still grants structural privileges to API roles';
  END IF;
END;
$postgres_default_structural_acl$;
