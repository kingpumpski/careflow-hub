-- The same-version preauth document migrations are ordered dependencies:
-- integrity establishes the base table/RPC; lifecycle extends and replaces its
-- identity contract. This test runs after the complete disposable migration replay.
DO $test$
DECLARE
  v_table regclass := to_regclass('public.preauth_documents');
  v_function regprocedure := to_regprocedure(
    'public.register_preauth_document(uuid,integer,text,text,text,text,text,text,jsonb)'
  );
  v_definition text;
  v_arguments text[];
BEGIN
  IF v_table IS NULL THEN
    RAISE EXCEPTION 'Preauth document relation missing after migration replay';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_attribute
    WHERE attrelid=v_table AND attname='file_name' AND NOT attisdropped
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_attribute
    WHERE attrelid=v_table AND attname='storage_bucket' AND NOT attisdropped
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_attribute
    WHERE attrelid=v_table AND attname='sha256' AND NOT attisdropped
  ) THEN
    RAISE EXCEPTION 'Base integrity metadata columns were not preserved';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_attribute
    WHERE attrelid=v_table AND attname='format' AND NOT attisdropped
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_attribute
    WHERE attrelid=v_table AND attname='storage_provider' AND NOT attisdropped
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_attribute
    WHERE attrelid=v_table AND attname='content_sha256' AND NOT attisdropped
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_attribute
    WHERE attrelid=v_table AND attname='status' AND NOT attisdropped
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_attribute
    WHERE attrelid=v_table AND attname='created_at' AND NOT attisdropped
  ) THEN
    RAISE EXCEPTION 'Lifecycle migration did not extend the integrity table';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid=v_table
      AND conname='preauth_documents_preauth_id_version_number_document_type_key'
  ) THEN
    RAISE EXCEPTION 'Narrow integrity unique constraint must be replaced by format-aware identity';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_index i
    JOIN pg_class idx ON idx.oid=i.indexrelid
    WHERE i.indrelid=v_table
      AND i.indisunique
      AND idx.relname='preauth_documents_version_type_idx'
  ) THEN
    RAISE EXCEPTION 'Format-aware document identity index missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid=v_table AND conname='preauth_documents_version_positive'
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid=v_table AND conname='preauth_documents_status_valid'
  ) THEN
    RAISE EXCEPTION 'Lifecycle validation constraints missing';
  END IF;

  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid=v_table) THEN
    RAISE EXCEPTION 'Preauth document RLS must remain enabled';
  END IF;

  IF has_table_privilege('authenticated',v_table,'INSERT')
     OR has_table_privilege('authenticated',v_table,'UPDATE')
     OR has_table_privilege('authenticated',v_table,'DELETE')
     OR has_table_privilege('anon',v_table,'SELECT')
     OR has_table_privilege('anon',v_table,'INSERT')
     OR has_table_privilege('anon',v_table,'UPDATE')
     OR has_table_privilege('anon',v_table,'DELETE') THEN
    RAISE EXCEPTION 'Preauth document ACL must deny PUBLIC/anon access and authenticated direct writes';
  END IF;

  IF v_function IS NULL THEN
    RAISE EXCEPTION 'Lifecycle register_preauth_document signature missing';
  END IF;

  SELECT proargnames INTO v_arguments FROM pg_proc WHERE oid=v_function;
  IF v_arguments[4] <> 'p_format'
     OR v_arguments[5] <> 'p_storage_provider'
     OR v_arguments[7] <> 'p_content_sha256'
     OR v_arguments[8] <> 'p_status' THEN
    RAISE EXCEPTION 'Lifecycle RPC parameter contract is not the final expected signature';
  END IF;

  SELECT regexp_replace(lower(pg_get_functiondef(v_function)), '[[:space:]]+', '', 'g') INTO v_definition;
  IF position('onconflict(preauth_id,version_number,document_type,format)' IN v_definition)=0
     OR position('preauthorization_versions' IN v_definition)=0
     OR position('version_not_found' IN v_definition)=0 THEN
    RAISE EXCEPTION 'Lifecycle RPC must enforce format-aware idempotency and immutable version binding (conflict clause %, version table %, not-found guard %)',
      position('onconflict(preauth_id,version_number,document_type,format)' IN v_definition)>0,
      position('preauthorization_versions' IN v_definition)>0,
      position('version_not_found' IN v_definition)>0;
  END IF;

  IF NOT has_function_privilege('authenticated',v_function,'EXECUTE')
     OR has_function_privilege('anon',v_function,'EXECUTE')
     OR EXISTS (
       SELECT 1
       FROM pg_proc p
       CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) acl
       WHERE p.oid=v_function
         AND acl.grantee=0
         AND acl.privilege_type='EXECUTE'
     ) THEN
    RAISE EXCEPTION 'Document registration RPC grants must remain authenticated-only';
  END IF;
END;
$test$;
