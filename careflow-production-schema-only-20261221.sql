--
-- PostgreSQL database dump
--

\restrict gpvRaS4U6IYEXDNwdZbgUMz3yLZkeO6csMgPrST7EGRLJZ9lphhhxXRAvKMQ0ME

-- Dumped from database version 17.11
-- Dumped by pg_dump version 17.12

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: auth; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA auth;


--
-- Name: extensions; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA extensions;


--
-- Name: graphql; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA graphql;


--
-- Name: graphql_public; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA graphql_public;


--
-- Name: pgbouncer; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA pgbouncer;


--
-- Name: realtime; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA realtime;


--
-- Name: security_internal; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA security_internal;


--
-- Name: storage; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA storage;


--
-- Name: supabase_migrations; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA supabase_migrations;


--
-- Name: vault; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA vault;


--
-- Name: hypopg; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS hypopg WITH SCHEMA extensions;


--
-- Name: EXTENSION hypopg; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION hypopg IS 'Hypothetical indexes for PostgreSQL';


--
-- Name: index_advisor; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS index_advisor WITH SCHEMA extensions;


--
-- Name: EXTENSION index_advisor; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION index_advisor IS 'Query index advisor';


--
-- Name: pg_stat_statements; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pg_stat_statements WITH SCHEMA extensions;


--
-- Name: EXTENSION pg_stat_statements; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION pg_stat_statements IS 'track planning and execution statistics of all SQL statements executed';


--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;


--
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- Name: supabase_vault; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS supabase_vault WITH SCHEMA vault;


--
-- Name: EXTENSION supabase_vault; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION supabase_vault IS 'Supabase Vault Extension';


--
-- Name: uuid-ossp; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;


--
-- Name: EXTENSION "uuid-ossp"; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION "uuid-ossp" IS 'generate universally unique identifiers (UUIDs)';


--
-- Name: aal_level; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.aal_level AS ENUM (
    'aal1',
    'aal2',
    'aal3'
);


--
-- Name: code_challenge_method; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.code_challenge_method AS ENUM (
    's256',
    'plain'
);


--
-- Name: factor_status; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.factor_status AS ENUM (
    'unverified',
    'verified'
);


--
-- Name: factor_type; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.factor_type AS ENUM (
    'totp',
    'webauthn',
    'phone',
    'recovery_code'
);


--
-- Name: oauth_authorization_status; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.oauth_authorization_status AS ENUM (
    'pending',
    'approved',
    'denied',
    'expired'
);


--
-- Name: oauth_client_type; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.oauth_client_type AS ENUM (
    'public',
    'confidential'
);


--
-- Name: oauth_registration_type; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.oauth_registration_type AS ENUM (
    'dynamic',
    'manual'
);


--
-- Name: oauth_response_type; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.oauth_response_type AS ENUM (
    'code'
);


--
-- Name: one_time_token_type; Type: TYPE; Schema: auth; Owner: -
--

CREATE TYPE auth.one_time_token_type AS ENUM (
    'confirmation_token',
    'reauthentication_token',
    'recovery_token',
    'email_change_token_new',
    'email_change_token_current',
    'phone_change_token'
);


--
-- Name: app_role; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.app_role AS ENUM (
    'superuser',
    'admin',
    'claims_officer',
    'accounts_officer',
    'data_entry_officer',
    'auditor',
    'viewer'
);


--
-- Name: action; Type: TYPE; Schema: realtime; Owner: -
--

CREATE TYPE realtime.action AS ENUM (
    'INSERT',
    'UPDATE',
    'DELETE',
    'TRUNCATE',
    'ERROR'
);


--
-- Name: equality_op; Type: TYPE; Schema: realtime; Owner: -
--

CREATE TYPE realtime.equality_op AS ENUM (
    'eq',
    'neq',
    'lt',
    'lte',
    'gt',
    'gte',
    'in',
    'like',
    'ilike',
    'is',
    'match',
    'imatch',
    'isdistinct'
);


--
-- Name: user_defined_filter; Type: TYPE; Schema: realtime; Owner: -
--

CREATE TYPE realtime.user_defined_filter AS (
	column_name text,
	op realtime.equality_op,
	value text,
	negate boolean
);


--
-- Name: wal_column; Type: TYPE; Schema: realtime; Owner: -
--

CREATE TYPE realtime.wal_column AS (
	name text,
	type_name text,
	type_oid oid,
	value jsonb,
	is_pkey boolean,
	is_selectable boolean
);


--
-- Name: wal_rls; Type: TYPE; Schema: realtime; Owner: -
--

CREATE TYPE realtime.wal_rls AS (
	wal jsonb,
	is_rls_enabled boolean,
	subscription_ids uuid[],
	errors text[]
);


--
-- Name: buckettype; Type: TYPE; Schema: storage; Owner: -
--

CREATE TYPE storage.buckettype AS ENUM (
    'STANDARD',
    'ANALYTICS',
    'VECTOR'
);


--
-- Name: email(); Type: FUNCTION; Schema: auth; Owner: -
--

CREATE FUNCTION auth.email() RETURNS text
    LANGUAGE sql STABLE
    AS $$
  select 
  coalesce(
    nullif(current_setting('request.jwt.claim.email', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'email')
  )::text
$$;


--
-- Name: FUNCTION email(); Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON FUNCTION auth.email() IS 'Deprecated. Use auth.jwt() -> ''email'' instead.';


--
-- Name: jwt(); Type: FUNCTION; Schema: auth; Owner: -
--

CREATE FUNCTION auth.jwt() RETURNS jsonb
    LANGUAGE sql STABLE
    AS $$
  select 
    coalesce(
        nullif(current_setting('request.jwt.claim', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')
    )::jsonb
$$;


--
-- Name: role(); Type: FUNCTION; Schema: auth; Owner: -
--

CREATE FUNCTION auth.role() RETURNS text
    LANGUAGE sql STABLE
    AS $$
  select 
  coalesce(
    nullif(current_setting('request.jwt.claim.role', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role')
  )::text
$$;


--
-- Name: FUNCTION role(); Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON FUNCTION auth.role() IS 'Deprecated. Use auth.jwt() -> ''role'' instead.';


--
-- Name: uid(); Type: FUNCTION; Schema: auth; Owner: -
--

CREATE FUNCTION auth.uid() RETURNS uuid
    LANGUAGE sql STABLE
    AS $$
  select 
  coalesce(
    nullif(current_setting('request.jwt.claim.sub', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')
  )::uuid
$$;


--
-- Name: FUNCTION uid(); Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON FUNCTION auth.uid() IS 'Deprecated. Use auth.jwt() -> ''sub'' instead.';


--
-- Name: grant_pg_cron_access(); Type: FUNCTION; Schema: extensions; Owner: -
--

CREATE FUNCTION extensions.grant_pg_cron_access() RETURNS event_trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
BEGIN
  IF EXISTS (
    SELECT
    FROM pg_event_trigger_ddl_commands() AS ev
    JOIN pg_extension AS ext
    ON ev.objid = ext.oid
    WHERE ext.extname = 'pg_cron'
  )
  THEN
    grant usage on schema cron to postgres with grant option;

    alter default privileges in schema cron grant all on tables to postgres with grant option;
    alter default privileges in schema cron grant all on functions to postgres with grant option;
    alter default privileges in schema cron grant all on sequences to postgres with grant option;

    alter default privileges for user supabase_admin in schema cron grant all
        on sequences to postgres with grant option;
    alter default privileges for user supabase_admin in schema cron grant all
        on tables to postgres with grant option;
    alter default privileges for user supabase_admin in schema cron grant all
        on functions to postgres with grant option;

    grant all privileges on all tables in schema cron to postgres with grant option;
    revoke all on table cron.job from postgres;
    grant select on table cron.job to postgres with grant option;
    revoke trigger on cron.job_run_details from postgres;
  END IF;
END;
$$;


--
-- Name: FUNCTION grant_pg_cron_access(); Type: COMMENT; Schema: extensions; Owner: -
--

COMMENT ON FUNCTION extensions.grant_pg_cron_access() IS 'Grants access to pg_cron';


--
-- Name: grant_pg_graphql_access(); Type: FUNCTION; Schema: extensions; Owner: -
--

CREATE FUNCTION extensions.grant_pg_graphql_access() RETURNS event_trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $_$
begin
    if not exists (
        select 1
        from pg_catalog.pg_event_trigger_ddl_commands() ev
        join pg_catalog.pg_extension e on ev.objid = e.oid
        where e.extname = 'pg_graphql'
    ) then
        return;
    end if;

    drop function if exists graphql_public.graphql;
    create or replace function graphql_public.graphql(
        "operationName" text default null,
        query text default null,
        variables jsonb default null,
        extensions jsonb default null
    )
        returns jsonb
        language sql
    as $$
        select graphql.resolve(
            query := query,
            variables := coalesce(variables, '{}'),
            "operationName" := "operationName",
            extensions := extensions
        );
    $$;

    -- Attach the wrapper to the extension so DROP EXTENSION cascades to it,
    -- which in turn triggers set_graphql_placeholder to reinstall the "not enabled" stub.
    alter extension pg_graphql add function graphql_public.graphql(text, text, jsonb, jsonb);

    grant usage on schema graphql to postgres, anon, authenticated, service_role;
    grant execute on function graphql.resolve to postgres, anon, authenticated, service_role;
    grant usage on schema graphql to postgres with grant option;
    grant usage on schema graphql_public to postgres with grant option;
end;
$_$;


--
-- Name: FUNCTION grant_pg_graphql_access(); Type: COMMENT; Schema: extensions; Owner: -
--

COMMENT ON FUNCTION extensions.grant_pg_graphql_access() IS 'Grants access to pg_graphql';


--
-- Name: grant_pg_net_access(); Type: FUNCTION; Schema: extensions; Owner: -
--

CREATE FUNCTION extensions.grant_pg_net_access() RETURNS event_trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_event_trigger_ddl_commands() AS ev
    JOIN pg_extension AS ext
    ON ev.objid = ext.oid
    WHERE ext.extname = 'pg_net'
  )
  THEN
    IF NOT EXISTS (
      SELECT 1
      FROM pg_roles
      WHERE rolname = 'supabase_functions_admin'
    )
    THEN
      CREATE USER supabase_functions_admin NOINHERIT CREATEROLE LOGIN NOREPLICATION;
    END IF;

    GRANT USAGE ON SCHEMA net TO supabase_functions_admin, postgres, anon, authenticated, service_role;

    IF EXISTS (
      SELECT FROM pg_extension
      WHERE extname = 'pg_net'
      -- all versions in use on existing projects as of 2025-02-20
      -- version 0.12.0 onwards don't need these applied
      AND extversion IN ('0.2', '0.6', '0.7', '0.7.1', '0.8.0', '0.10.0', '0.11.0')
    ) THEN
      ALTER function net.http_get(url text, params jsonb, headers jsonb, timeout_milliseconds integer) SECURITY DEFINER;
      ALTER function net.http_post(url text, body jsonb, params jsonb, headers jsonb, timeout_milliseconds integer) SECURITY DEFINER;

      ALTER function net.http_get(url text, params jsonb, headers jsonb, timeout_milliseconds integer) SET search_path = net;
      ALTER function net.http_post(url text, body jsonb, params jsonb, headers jsonb, timeout_milliseconds integer) SET search_path = net;

      REVOKE ALL ON FUNCTION net.http_get(url text, params jsonb, headers jsonb, timeout_milliseconds integer) FROM PUBLIC;
      REVOKE ALL ON FUNCTION net.http_post(url text, body jsonb, params jsonb, headers jsonb, timeout_milliseconds integer) FROM PUBLIC;

      GRANT EXECUTE ON FUNCTION net.http_get(url text, params jsonb, headers jsonb, timeout_milliseconds integer) TO supabase_functions_admin, postgres, anon, authenticated, service_role;
      GRANT EXECUTE ON FUNCTION net.http_post(url text, body jsonb, params jsonb, headers jsonb, timeout_milliseconds integer) TO supabase_functions_admin, postgres, anon, authenticated, service_role;
    END IF;
  END IF;
END;
$$;


--
-- Name: FUNCTION grant_pg_net_access(); Type: COMMENT; Schema: extensions; Owner: -
--

COMMENT ON FUNCTION extensions.grant_pg_net_access() IS 'Grants access to pg_net';


--
-- Name: pgrst_ddl_watch(); Type: FUNCTION; Schema: extensions; Owner: -
--

CREATE FUNCTION extensions.pgrst_ddl_watch() RETURNS event_trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
  cmd record;
  obj_schema text;
BEGIN
  FOR cmd IN SELECT * FROM pg_event_trigger_ddl_commands()
  LOOP
    -- triggers and rules have no schema of their own (schema_name is NULL),
    -- so use the schema of the table they belong to
    obj_schema := CASE
      WHEN cmd.object_type IN ('trigger', 'rule')
        THEN (pg_identify_object_as_address(cmd.classid, cmd.objid, cmd.objsubid)).object_names[1]
      ELSE cmd.schema_name
    END;

    IF cmd.command_tag IN (
      'CREATE SCHEMA', 'ALTER SCHEMA'
    , 'CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO', 'ALTER TABLE'
    , 'CREATE FOREIGN TABLE', 'ALTER FOREIGN TABLE'
    , 'CREATE VIEW', 'ALTER VIEW'
    , 'CREATE MATERIALIZED VIEW', 'ALTER MATERIALIZED VIEW'
    , 'CREATE FUNCTION', 'ALTER FUNCTION'
    , 'CREATE TRIGGER'
    , 'CREATE TYPE', 'ALTER TYPE'
    , 'CREATE RULE'
    , 'COMMENT'
    )
    -- don't notify in case of CREATE TEMP table or other objects created on pg_temp
    -- also exclude any objects inside Supabase schemas
    AND COALESCE(obj_schema, '') NOT IN ('pg_temp', 'auth', 'realtime', '_realtime', 'storage')
    THEN
      NOTIFY pgrst, 'reload schema';
    END IF;
  END LOOP;
END; $$;


--
-- Name: pgrst_drop_watch(); Type: FUNCTION; Schema: extensions; Owner: -
--

CREATE FUNCTION extensions.pgrst_drop_watch() RETURNS event_trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $$
DECLARE
  obj record;
  obj_schema text;
BEGIN
  FOR obj IN SELECT * FROM pg_event_trigger_dropped_objects()
  LOOP
    -- triggers and rules have no schema of their own (schema_name is NULL),
    -- so use the schema of the table they belonged to
    obj_schema := CASE
      WHEN obj.object_type IN ('trigger', 'rule') THEN obj.address_names[1]
      ELSE obj.schema_name
    END;

    IF obj.object_type IN (
      'schema'
    , 'table'
    , 'foreign table'
    , 'view'
    , 'materialized view'
    , 'function'
    , 'trigger'
    , 'type'
    , 'rule'
    )
    AND obj.is_temporary IS false -- no pg_temp objects
    -- also exclude any objects inside Supabase schemas
    AND COALESCE(obj_schema, '') NOT IN ('pg_temp', 'auth', 'realtime', '_realtime', 'storage')
    THEN
      NOTIFY pgrst, 'reload schema';
    END IF;
  END LOOP;
END; $$;


--
-- Name: set_graphql_placeholder(); Type: FUNCTION; Schema: extensions; Owner: -
--

CREATE FUNCTION extensions.set_graphql_placeholder() RETURNS event_trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog', 'pg_temp'
    AS $_$
    DECLARE
    graphql_is_dropped bool;
    BEGIN
    graphql_is_dropped = (
        SELECT ev.schema_name = 'graphql_public'
        FROM pg_event_trigger_dropped_objects() AS ev
        WHERE ev.schema_name = 'graphql_public'
    );

    IF graphql_is_dropped
    THEN
        create or replace function graphql_public.graphql(
            "operationName" text default null,
            query text default null,
            variables jsonb default null,
            extensions jsonb default null
        )
            returns jsonb
            language plpgsql
            set search_path to ''
        as $$
            DECLARE
                server_version float;
            BEGIN
                server_version = (SELECT (SPLIT_PART((select version()), ' ', 2))::float);

                IF server_version >= 14 THEN
                    RETURN jsonb_build_object(
                        'errors', jsonb_build_array(
                            jsonb_build_object(
                                'message', 'pg_graphql extension is not enabled.'
                            )
                        )
                    );
                ELSE
                    RETURN jsonb_build_object(
                        'errors', jsonb_build_array(
                            jsonb_build_object(
                                'message', 'pg_graphql is only available on projects running Postgres 14 onwards.'
                            )
                        )
                    );
                END IF;
            END;
        $$;
    END IF;

    END;
$_$;


--
-- Name: FUNCTION set_graphql_placeholder(); Type: COMMENT; Schema: extensions; Owner: -
--

COMMENT ON FUNCTION extensions.set_graphql_placeholder() IS 'Reintroduces placeholder function for graphql_public.graphql';


--
-- Name: graphql(text, text, jsonb, jsonb); Type: FUNCTION; Schema: graphql_public; Owner: -
--

CREATE FUNCTION graphql_public.graphql("operationName" text DEFAULT NULL::text, query text DEFAULT NULL::text, variables jsonb DEFAULT NULL::jsonb, extensions jsonb DEFAULT NULL::jsonb) RETURNS jsonb
    LANGUAGE plpgsql
    AS $$
            DECLARE
                server_version float;
            BEGIN
                server_version = (SELECT (SPLIT_PART((select version()), ' ', 2))::float);

                IF server_version >= 14 THEN
                    RETURN jsonb_build_object(
                        'errors', jsonb_build_array(
                            jsonb_build_object(
                                'message', 'pg_graphql extension is not enabled.'
                            )
                        )
                    );
                ELSE
                    RETURN jsonb_build_object(
                        'errors', jsonb_build_array(
                            jsonb_build_object(
                                'message', 'pg_graphql is only available on projects running Postgres 14 onwards.'
                            )
                        )
                    );
                END IF;
            END;
        $$;


--
-- Name: get_auth(text); Type: FUNCTION; Schema: pgbouncer; Owner: -
--

CREATE FUNCTION pgbouncer.get_auth(p_usename text) RETURNS TABLE(username text, password text)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $_$
  BEGIN
      RAISE DEBUG 'PgBouncer auth request: %', p_usename;

      RETURN QUERY
      SELECT
          rolname::text,
          CASE WHEN rolvaliduntil < now()
              THEN null
              ELSE rolpassword::text
          END
      FROM pg_authid
      WHERE rolname=$1 and rolcanlogin;
  END;
  $_$;


--
-- Name: audit_trigger_fn(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.audit_trigger_fn() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$ BEGIN IF TG_OP = 'INSERT' THEN INSERT INTO public.audit_logs (table_name, record_id, action, new_data, changed_by) VALUES (TG_TABLE_NAME, NEW.id::text, 'insert', to_jsonb(NEW), auth.uid()); RETURN NEW; ELSIF TG_OP = 'UPDATE' THEN INSERT INTO public.audit_logs (table_name, record_id, action, old_data, new_data, changed_by) VALUES (TG_TABLE_NAME, NEW.id::text, 'update', to_jsonb(OLD), to_jsonb(NEW), auth.uid()); RETURN NEW; ELSIF TG_OP = 'DELETE' THEN INSERT INTO public.audit_logs (table_name, record_id, action, old_data, changed_by) VALUES (TG_TABLE_NAME, OLD.id::text, 'delete', to_jsonb(OLD), auth.uid()); RETURN OLD; END IF; END; $$;


--
-- Name: build_preauth_dedup_fingerprint(uuid, uuid, uuid, uuid, date, text, jsonb); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.build_preauth_dedup_fingerprint(p_patient_id uuid, p_insurance_company_id uuid, p_doctor_id uuid, p_procedure_id uuid, p_procedure_date date, p_diagnosis text, p_items jsonb) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ SELECT md5(jsonb_build_object('patient_id',p_patient_id,'insurance_company_id',p_insurance_company_id,'doctor_id',p_doctor_id,'procedure_id',p_procedure_id,'procedure_date',p_procedure_date,'diagnosis',lower(regexp_replace(trim(coalesce(p_diagnosis,'')),'\\s+',' ','g')),'items',coalesce(p_items,'[]'::jsonb))::text); $$;


--
-- Name: build_preauth_text_identity_fingerprint(uuid, text, date, text, text, uuid, text, text, text, text, uuid, uuid, date, text, numeric); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.build_preauth_text_identity_fingerprint(p_patient_id uuid, p_client_name text, p_client_date_of_birth date, p_client_identifier text, p_client_membership_number text, p_insurance_company_id uuid, p_insurer_name text, p_insurer_member_number text, p_insurer_plan_name text, p_insurer_policy_reference text, p_doctor_id uuid, p_procedure_id uuid, p_procedure_date date, p_diagnosis text, p_total_cost numeric) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ SELECT md5(jsonb_build_object('patient_id',p_patient_id,'client_name',lower(regexp_replace(trim(coalesce(p_client_name,'')),'\\s+',' ','g')),'client_date_of_birth',p_client_date_of_birth,'client_identifier',lower(trim(coalesce(p_client_identifier,''))),'client_membership_number',lower(trim(coalesce(p_client_membership_number,''))),'insurance_company_id',p_insurance_company_id,'insurer_name',lower(regexp_replace(trim(coalesce(p_insurer_name,'')),'\\s+',' ','g')),'insurer_member_number',lower(trim(coalesce(p_insurer_member_number,''))),'insurer_plan_name',lower(regexp_replace(trim(coalesce(p_insurer_plan_name,'')),'\\s+',' ','g')),'insurer_policy_reference',lower(trim(coalesce(p_insurer_policy_reference,''))),'doctor_id',p_doctor_id,'procedure_id',p_procedure_id,'procedure_date',p_procedure_date,'diagnosis',lower(regexp_replace(trim(coalesce(p_diagnosis,'')),'\\s+',' ','g')),'total_cost',round(coalesce(p_total_cost,0),2))::text); $$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: pre_authorizations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pre_authorizations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    patient_id uuid,
    doctor_id uuid,
    procedure_id uuid,
    diagnosis text,
    procedure_date date,
    insurance_company_id uuid,
    provider_name text,
    provider_address text,
    provider_phone text,
    total_cost numeric(12,2) DEFAULT 0,
    status text DEFAULT 'pending'::text NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    accommodation_days integer,
    clinical_notes text,
    approval_notes text,
    custom_diagnoses text[] DEFAULT '{}'::text[],
    diagnosis_ids uuid[] DEFAULT '{}'::uuid[],
    template_id uuid,
    submitted_at timestamp with time zone,
    approved_at timestamp with time zone,
    approved_by uuid,
    email_sent_at timestamp with time zone,
    rejection_reason text,
    version integer DEFAULT 1 NOT NULL,
    current_state text DEFAULT 'Draft'::text NOT NULL,
    request_number text,
    document_revision integer DEFAULT 1 NOT NULL,
    document_format text DEFAULT 'ghana'::text NOT NULL,
    document_currency text DEFAULT 'GH¢'::text NOT NULL,
    duplicate_signature text,
    document_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    document_finalized_at timestamp with time zone,
    dedup_fingerprint text,
    duplicate_checked_at timestamp with time zone,
    facility_id uuid,
    CONSTRAINT pre_authorizations_document_format_check CHECK ((document_format = ANY (ARRAY['ghana'::text, 'international'::text])))
);


--
-- Name: create_preauthorization_atomic(jsonb, jsonb, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_preauthorization_atomic(p_payload jsonb, p_items jsonb, p_save_client_suggestion boolean DEFAULT true) RETURNS public.pre_authorizations
    LANGUAGE sql
    SET search_path TO ''
    AS $$ select security_internal.create_preauthorization_atomic(p_payload,p_items,p_save_client_suggestion); $$;


--
-- Name: current_user_has_any_role(public.app_role[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.current_user_has_any_role(p_roles public.app_role[]) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$ SELECT EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id = (SELECT auth.uid()) AND ur.role = ANY(p_roles)); $$;


--
-- Name: current_user_has_permission(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.current_user_has_permission(p_permission_key text) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
  SELECT EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id = (SELECT auth.uid()) AND ur.role = ANY(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]))
  OR EXISTS (SELECT 1 FROM public.user_permission_overrides uo WHERE uo.user_id = (SELECT auth.uid()) AND uo.permission_key = p_permission_key AND uo.allowed = true)
  OR (NOT EXISTS (SELECT 1 FROM public.user_permission_overrides uo WHERE uo.user_id = (SELECT auth.uid()) AND uo.permission_key = p_permission_key)
      AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.role_permissions rp ON rp.role = ur.role WHERE ur.user_id = (SELECT auth.uid()) AND rp.permission_key = p_permission_key));
$$;


--
-- Name: finalize_preauthorization_handoff(uuid, jsonb, numeric, jsonb, jsonb, text, text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.finalize_preauthorization_handoff(p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text) RETURNS jsonb
    LANGUAGE sql
    SET search_path TO ''
    AS $_$
  SELECT security_internal.finalize_preauthorization_handoff($1,$2,$3,$4,$5,$6,$7,$8);
$_$;


--
-- Name: FUNCTION finalize_preauthorization_handoff(p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.finalize_preauthorization_handoff(p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text) IS 'Atomically freezes a pre-authorization document revision, rejects facility-scoped duplicate finalization, and records an idempotent email handoff package.';


--
-- Name: find_duplicate_preauthorization(uuid, uuid, uuid, uuid, date, text, jsonb, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.find_duplicate_preauthorization(p_patient_id uuid, p_insurance_company_id uuid, p_doctor_id uuid, p_procedure_id uuid, p_procedure_date date, p_diagnosis text, p_items jsonb, p_exclude_id uuid DEFAULT NULL::uuid) RETURNS TABLE(id uuid, request_number text, status text, current_state text, created_at timestamp with time zone, total_cost numeric, patient_id uuid)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $_$ select * from security_internal.find_duplicate_preauthorization($1,$2,$3,$4,$5,$6,$7,$8); $_$;


--
-- Name: get_my_permissions(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_my_permissions() RETURNS TABLE(permission_key text)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
      SELECT ap.permission_key::text
      FROM public.app_permissions ap
      WHERE EXISTS (
        SELECT 1
        FROM public.user_roles ar
        WHERE ar.user_id = (SELECT auth.uid())
          AND ar.role::text IN ('superuser', 'admin')
      )
      UNION
      SELECT rp.permission_key::text
      FROM public.user_roles ur
      JOIN public.role_permissions rp
        ON rp.role::text = ur.role::text
      WHERE ur.user_id = (SELECT auth.uid())
        AND true
        AND NOT EXISTS (
          SELECT 1 FROM public.user_roles ar
          WHERE ar.user_id = (SELECT auth.uid())
            AND ar.role::text IN ('superuser', 'admin')
        )
        AND NOT EXISTS (
          SELECT 1 FROM public.user_permission_overrides uo
          WHERE uo.user_id = (SELECT auth.uid())
            AND uo.permission_key = rp.permission_key
        )
      UNION
      SELECT uo.permission_key::text
      FROM public.user_permission_overrides uo
      WHERE uo.user_id = (SELECT auth.uid())
        AND uo.allowed = true
        AND NOT EXISTS (
          SELECT 1 FROM public.user_roles ar
          WHERE ar.user_id = (SELECT auth.uid())
            AND ar.role::text IN ('superuser', 'admin')
        );
    $$;


--
-- Name: FUNCTION get_my_permissions(); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_my_permissions() IS 'Returns the full permission catalogue to superuser/admin; ordinary users receive role permissions and allowed overrides minus explicit denials.';


--
-- Name: handle_new_user(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.handle_new_user() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$ BEGIN INSERT INTO public.profiles (id, full_name, email) VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data->>'full_name', ''), NEW.email); INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'viewer'); RETURN NEW; END; $$;


--
-- Name: has_role(uuid, public.app_role); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.has_role(_user_id uuid, _role public.app_role) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$ SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role) $$;


--
-- Name: normalize_preauth_client_name(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.normalize_preauth_client_name(p_name text) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ SELECT lower(regexp_replace(trim(coalesce(p_name,'')), '\\s+', ' ', 'g')); $$;


--
-- Name: pre_auth_complete_fingerprint(uuid, text, date, text, text, uuid, text, text, text, text, uuid, uuid, date, text, numeric, jsonb); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.pre_auth_complete_fingerprint(p_patient_id uuid, p_client_name text, p_client_date_of_birth date, p_client_identifier text, p_client_membership_number text, p_insurance_company_id uuid, p_insurer_name text, p_insurer_member_number text, p_insurer_plan_name text, p_insurer_policy_reference text, p_doctor_id uuid, p_procedure_id uuid, p_procedure_date date, p_diagnosis text, p_total_cost numeric, p_items jsonb) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ SELECT md5(jsonb_build_object('patient_id',p_patient_id,'client_name',public.normalize_preauth_client_name(p_client_name),'client_date_of_birth',p_client_date_of_birth,'client_identifier',lower(trim(coalesce(p_client_identifier,''))),'client_membership_number',lower(trim(coalesce(p_client_membership_number,''))),'insurance_company_id',p_insurance_company_id,'insurer_name',lower(regexp_replace(trim(coalesce(p_insurer_name,'')),'\\s+',' ','g')),'insurer_member_number',lower(trim(coalesce(p_insurer_member_number,''))),'insurer_plan_name',lower(regexp_replace(trim(coalesce(p_insurer_plan_name,'')),'\\s+',' ','g')),'insurer_policy_reference',lower(trim(coalesce(p_insurer_policy_reference,''))),'doctor_id',p_doctor_id,'procedure_id',p_procedure_id,'procedure_date',p_procedure_date,'diagnosis',lower(regexp_replace(trim(coalesce(p_diagnosis,'')),'\\s+',' ','g')),'total_cost',round(coalesce(p_total_cost,0),2),'items',coalesce(p_items,'[]'::jsonb))::text); $$;


--
-- Name: preauth_complete_fingerprint(jsonb, jsonb); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.preauth_complete_fingerprint(p_payload jsonb, p_items jsonb) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ SELECT md5(jsonb_build_object('patient_id',p_payload->>'patient_id','client_name',public.normalize_preauth_client_name(p_payload->>'client_name'),'dob',p_payload->>'client_date_of_birth','identifier',lower(trim(coalesce(p_payload->>'client_identifier',''))),'membership',lower(trim(coalesce(p_payload->>'client_membership_number',''))),'insurance_id',p_payload->>'insurance_company_id','insurer',lower(regexp_replace(trim(coalesce(p_payload->>'insurer_name','')),'\\s+',' ','g')),'member',lower(trim(coalesce(p_payload->>'insurer_member_number',''))),'plan',lower(regexp_replace(trim(coalesce(p_payload->>'insurer_plan_name','')),'\\s+',' ','g')),'policy',lower(trim(coalesce(p_payload->>'insurer_policy_reference',''))),'doctor_id',p_payload->>'doctor_id','procedure_id',p_payload->>'procedure_id','procedure_date',p_payload->>'procedure_date','diagnosis',lower(regexp_replace(trim(coalesce(p_payload->>'diagnosis','')),'\\s+',' ','g')),'total',round(coalesce((p_payload->>'total_cost')::numeric,0),2),'items',coalesce(p_items,'[]'::jsonb))::text); $$;


--
-- Name: preauth_complete_fingerprint(uuid, text, date, text, text, uuid, text, text, text, text, uuid, uuid, date, text, numeric, jsonb); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.preauth_complete_fingerprint(p_patient_id uuid, p_client_name text, p_client_date_of_birth date, p_client_identifier text, p_client_membership_number text, p_insurance_company_id uuid, p_insurer_name text, p_insurer_member_number text, p_insurer_plan_name text, p_insurer_policy_reference text, p_doctor_id uuid, p_procedure_id uuid, p_procedure_date date, p_diagnosis text, p_total_cost numeric, p_items jsonb) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $_$ SELECT public.pre_auth_complete_fingerprint($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16); $_$;


--
-- Name: preauth_snapshot(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.preauth_snapshot(p_id uuid) RETURNS jsonb
    LANGUAGE sql
    SET search_path TO ''
    AS $$ select security_internal.preauth_snapshot(p_id); $$;


--
-- Name: preauth_handoff_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_handoff_log (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    document_id uuid NOT NULL,
    preauth_id uuid NOT NULL,
    version_number integer NOT NULL,
    snapshot_hash text NOT NULL,
    idempotency_key text NOT NULL,
    recipients jsonb DEFAULT '[]'::jsonb NOT NULL,
    subject text NOT NULL,
    message_body text NOT NULL,
    attachment_name text NOT NULL,
    prepared_by uuid,
    facility_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT preauth_handoff_hash_check CHECK ((snapshot_hash ~ '^[0-9a-f]{64}$'::text))
);


--
-- Name: prepare_preauth_handoff(uuid, text, text, jsonb, text, text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.prepare_preauth_handoff(p_document_id uuid, p_snapshot_hash text, p_idempotency_key text, p_recipients jsonb, p_subject text, p_message_body text, p_attachment_name text) RETURNS public.preauth_handoff_log
    LANGUAGE sql
    SET search_path TO ''
    AS $$ select security_internal.prepare_preauth_handoff(p_document_id,p_snapshot_hash,p_idempotency_key,p_recipients,p_subject,p_message_body,p_attachment_name); $$;


--
-- Name: FUNCTION prepare_preauth_handoff(p_document_id uuid, p_snapshot_hash text, p_idempotency_key text, p_recipients jsonb, p_subject text, p_message_body text, p_attachment_name text); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.prepare_preauth_handoff(p_document_id uuid, p_snapshot_hash text, p_idempotency_key text, p_recipients jsonb, p_subject text, p_message_body text, p_attachment_name text) IS 'Prepares an authorization-request email handoff package only; does not send, submit, or report insurer delivery.';


--
-- Name: preauth_document_registry; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_document_registry (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    preauth_id uuid NOT NULL,
    version_number integer NOT NULL,
    snapshot jsonb NOT NULL,
    snapshot_hash text NOT NULL,
    document_name text NOT NULL,
    document_format text DEFAULT 'pdf'::text NOT NULL,
    status text DEFAULT 'prepared'::text NOT NULL,
    created_by uuid,
    facility_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT preauth_document_registry_format_check CHECK ((document_format = 'pdf'::text)),
    CONSTRAINT preauth_document_registry_hash_check CHECK ((snapshot_hash ~ '^[0-9a-f]{64}$'::text)),
    CONSTRAINT preauth_document_registry_status_check CHECK ((status = ANY (ARRAY['prepared'::text, 'superseded'::text])))
);


--
-- Name: register_preauth_document(uuid, integer, jsonb, text, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.register_preauth_document(p_preauth_id uuid, p_version_number integer, p_snapshot jsonb, p_document_name text, p_facility_id uuid) RETURNS public.preauth_document_registry
    LANGUAGE sql
    SET search_path TO ''
    AS $$ select security_internal.register_preauth_document(p_preauth_id,p_version_number,p_snapshot,p_document_name,p_facility_id); $$;


--
-- Name: rls_auto_enable(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.rls_auto_enable() RETURNS event_trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
DECLARE
  cmd record;
  tbl name;
BEGIN
  FOR cmd IN
    SELECT *
    FROM pg_event_trigger_ddl_commands()
    WHERE command_tag IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      AND object_type IN ('table','partitioned table')
  LOOP
     IF cmd.schema_name IS NOT NULL AND cmd.schema_name IN ('public') AND cmd.schema_name NOT IN ('pg_catalog','information_schema') AND cmd.schema_name NOT LIKE 'pg_toast%' AND cmd.schema_name NOT LIKE 'pg_temp%' THEN
      BEGIN
        SELECT c.relname INTO tbl FROM pg_catalog.pg_class c WHERE c.oid = cmd.objid;
        EXECUTE format('alter table if exists %I.%I enable row level security', cmd.schema_name, tbl);
        RAISE LOG 'rls_auto_enable: enabled RLS on %', cmd.object_identity;
      EXCEPTION
        WHEN OTHERS THEN
          RAISE LOG 'rls_auto_enable: failed to enable RLS on %', cmd.object_identity;
      END;
     ELSE
        RAISE LOG 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     END IF;
  END LOOP;
END;
$$;


--
-- Name: transition_preauthorization_atomic(uuid, text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.transition_preauthorization_atomic(p_preauth_id uuid, p_target_state text, p_note text DEFAULT NULL::text) RETURNS public.pre_authorizations
    LANGUAGE sql
    SET search_path TO ''
    AS $$
  select security_internal.transition_preauthorization_atomic(
    p_preauth_id,
    p_target_state,
    p_note
  );
$$;


--
-- Name: update_preauthorization_atomic(uuid, jsonb, jsonb, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_preauthorization_atomic(p_preauth_id uuid, p_payload jsonb, p_items jsonb, p_reason text DEFAULT 'amended'::text) RETURNS public.pre_authorizations
    LANGUAGE sql
    SET search_path TO ''
    AS $$ select security_internal.update_preauthorization_atomic(p_preauth_id,p_payload,p_items,p_reason); $$;


--
-- Name: user_has_facility_access(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.user_has_facility_access(p_facility_id uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
  SELECT security_internal.user_has_facility_access(p_facility_id);
$$;


--
-- Name: FUNCTION user_has_facility_access(p_facility_id uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.user_has_facility_access(p_facility_id uuid) IS 'Public legacy facility helper delegates to the same private, role-authoritative facility-access predicate.';


--
-- Name: apply_rls(jsonb, integer); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.apply_rls(wal jsonb, max_record_bytes integer DEFAULT (1024 * 1024)) RETURNS SETOF realtime.wal_rls
    LANGUAGE plpgsql
    AS $$
declare
    -- Regclass of the table e.g. public.notes
    entity_ regclass = (quote_ident(wal ->> 'schema') || '.' || quote_ident(wal ->> 'table'))::regclass;

    -- I, U, D, T: insert, update ...
    action realtime.action = (
        case wal ->> 'action'
            when 'I' then 'INSERT'
            when 'U' then 'UPDATE'
            when 'D' then 'DELETE'
            else 'ERROR'
        end
    );

    -- Is row level security enabled for the table
    is_rls_enabled bool = relrowsecurity from pg_class where oid = entity_;

    subscriptions realtime.subscription[] = array_agg(subs)
        from
            realtime.subscription subs
        where
            subs.entity = entity_
            -- Filter by action early - only get subscriptions interested in this action
            -- action_filter column can be: '*' (all), 'INSERT', 'UPDATE', or 'DELETE'
            and (subs.action_filter = '*' or subs.action_filter = action::text);

    -- Subscription vars
    working_role regrole;
    working_selected_columns text[];
    claimed_role regrole;

    sub realtime.subscription;
    subscription_has_access bool;
    visible_to_subscription_ids uuid[] = '{}';

    -- structured info for wal's columns
    columns realtime.wal_column[];
    -- previous identity values for update/delete
    old_columns realtime.wal_column[];

    -- the same values as wal2json sent them, which is what filters compare against
    raw_columns realtime.wal_column[] =
        array_agg((x->>'name', x->>'type', x->>'typeoid', x->'value', null, null)::realtime.wal_column)
        from jsonb_array_elements(wal -> 'columns') x;
    raw_old_columns realtime.wal_column[] =
        array_agg((x->>'name', x->>'type', x->>'typeoid', x->'value', null, null)::realtime.wal_column)
        from jsonb_array_elements(wal -> 'identity') x;

    error_record_exceeds_max_size boolean = octet_length(wal::text) > max_record_bytes;

    -- Primary jsonb output for record
    output jsonb;

    -- Loop record for iterating unique roles (outer loop)
    role_record record;
    -- Loop record for iterating unique selected_columns within a role (inner loop)
    cols_record record;
    -- Subscriptions visible at the role level (before fanning out by selected_columns)
    visible_role_subs realtime.subscription[] = '{}';

begin
    perform set_config('role', null, true);

    columns =
        array_agg(
            (
                x->>'name',
                x->>'type',
                x->>'typeoid',
                realtime.cast(
                    (x->'value') #>> '{}',
                    coalesce(
                        (x->>'typeoid')::regtype, -- null when wal2json version <= 2.4
                        (x->>'type')::regtype
                    )
                ),
                (pks ->> 'name') is not null,
                true
            )::realtime.wal_column
        )
        from
            jsonb_array_elements(wal -> 'columns') x
            left join jsonb_array_elements(wal -> 'pk') pks
                on (x ->> 'name') = (pks ->> 'name');

    old_columns =
        array_agg(
            (
                x->>'name',
                x->>'type',
                x->>'typeoid',
                realtime.cast(
                    (x->'value') #>> '{}',
                    coalesce(
                        (x->>'typeoid')::regtype, -- null when wal2json version <= 2.4
                        (x->>'type')::regtype
                    )
                ),
                (pks ->> 'name') is not null,
                true
            )::realtime.wal_column
        )
        from
            jsonb_array_elements(wal -> 'identity') x
            left join jsonb_array_elements(wal -> 'pk') pks
                on (x ->> 'name') = (pks ->> 'name');

    for role_record in
        select claims_role
        from (select distinct claims_role from unnest(subscriptions)) t
        order by claims_role::text
    loop
        working_role := role_record.claims_role;

        -- Update `is_selectable` for columns and old_columns (once per role)
        columns =
            array_agg(
                (
                    c.name,
                    c.type_name,
                    c.type_oid,
                    c.value,
                    c.is_pkey,
                    pg_catalog.has_column_privilege(working_role, entity_, c.name, 'SELECT')
                )::realtime.wal_column
            )
            from
                unnest(columns) c;

        old_columns =
                array_agg(
                    (
                        c.name,
                        c.type_name,
                        c.type_oid,
                        c.value,
                        c.is_pkey,
                        pg_catalog.has_column_privilege(working_role, entity_, c.name, 'SELECT')
                    )::realtime.wal_column
                )
                from
                    unnest(old_columns) c;

        if action <> 'DELETE' and count(1) = 0 from unnest(columns) c where c.is_pkey then
            -- Fan out 400 error per distinct selected_columns for this role
            for cols_record in
                select selected_columns
                from (select distinct selected_columns from unnest(subscriptions) s where s.claims_role = working_role) t
                order by coalesce(array_to_string(selected_columns, ','), '')
            loop
                working_selected_columns := cols_record.selected_columns;
                return next (
                    jsonb_build_object(
                        'schema', wal ->> 'schema',
                        'table', wal ->> 'table',
                        'type', action
                    ),
                    is_rls_enabled,
                    (select array_agg(s.subscription_id) from unnest(subscriptions) as s where s.claims_role = working_role and (s.selected_columns is not distinct from working_selected_columns)),
                    array['Error 400: Bad Request, no primary key']
                )::realtime.wal_rls;
            end loop;

        -- The claims role does not have SELECT permission to the primary key of entity
        elsif action <> 'DELETE' and sum(c.is_selectable::int) <> count(1) from unnest(columns) c where c.is_pkey then
            -- Fan out 401 error per distinct selected_columns for this role
            for cols_record in
                select selected_columns
                from (select distinct selected_columns from unnest(subscriptions) s where s.claims_role = working_role) t
                order by coalesce(array_to_string(selected_columns, ','), '')
            loop
                working_selected_columns := cols_record.selected_columns;
                return next (
                    jsonb_build_object(
                        'schema', wal ->> 'schema',
                        'table', wal ->> 'table',
                        'type', action
                    ),
                    is_rls_enabled,
                    (select array_agg(s.subscription_id) from unnest(subscriptions) as s where s.claims_role = working_role and (s.selected_columns is not distinct from working_selected_columns)),
                    array['Error 401: Unauthorized']
                )::realtime.wal_rls;
            end loop;

        else
            -- Create the prepared statement (once per role)
            if is_rls_enabled and action <> 'DELETE' then
                if (select 1 from pg_prepared_statements where name = 'walrus_rls_stmt' limit 1) > 0 then
                    deallocate walrus_rls_stmt;
                end if;
                execute realtime.build_prepared_statement_sql('walrus_rls_stmt', entity_, columns);
            end if;

            -- Collect all visible subscriptions for this role (filter check + RLS check)
            visible_role_subs = '{}';

            for sub in (
                    select
                        subs.*
                    from
                        unnest(subscriptions) subs
                    where
                        subs.entity = entity_
                        and subs.claims_role = working_role
                        and (
                            realtime.is_visible_through_filters(raw_columns, subs.filters)
                            or (
                              action = 'DELETE'
                              and realtime.is_visible_through_filters(raw_old_columns, subs.filters)
                            )
                        )
            ) loop

                if not is_rls_enabled or action = 'DELETE' then
                    visible_role_subs = visible_role_subs || sub;
                else
                    -- Check if RLS allows the role to see the record
                    perform
                        -- Trim leading and trailing quotes from working_role because set_config
                        -- doesn't recognize the role as valid if they are included
                        set_config('role', trim(both '"' from working_role::text), true),
                        set_config('request.jwt.claims', sub.claims::text, true);

                    execute 'execute walrus_rls_stmt' into subscription_has_access;

                    -- Reset the role on every FOR..LOOP batch execution.
                    -- The first batch of 10 rows is pre-fetched using the current connection role (PG internal behaviour)
                    -- then we have to reset it again otherwise it would use the role defined in the `set_config` above
                    -- to fetch the remaining rows when rows>10, which could be a user-defined role that lacks execution grants.
                    -- The flow is:
                    --   1. run batch with conn role
                    --   2. set_config working_role
                    --   3. execute walrus
                    --   4. reset role (revert)
                    --   5. repeat
                    perform set_config('role', null, true);

                    if subscription_has_access then
                        visible_role_subs = visible_role_subs || sub;
                    end if;
                end if;
            end loop;

            perform set_config('role', null, true);

            -- Inner loop: per distinct selected_columns for this role
            for cols_record in
                select selected_columns
                from (select distinct selected_columns from unnest(subscriptions) s where s.claims_role = working_role) t
                order by coalesce(array_to_string(selected_columns, ','), '')
            loop
                working_selected_columns := cols_record.selected_columns;

                output = jsonb_build_object(
                    'schema', wal ->> 'schema',
                    'table', wal ->> 'table',
                    'type', action,
                    'commit_timestamp', to_char(
                        ((wal ->> 'timestamp')::timestamptz at time zone 'utc'),
                        'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'
                    ),
                    'columns', (
                        select
                            jsonb_agg(
                                jsonb_build_object(
                                    'name', pa.attname,
                                    'type', pt.typname
                                )
                                order by pa.attnum asc
                            )
                        from
                            pg_attribute pa
                            join pg_type pt
                                on pa.atttypid = pt.oid
                            left join (
                                select unnest(conkey) as pkey_attnum
                                from pg_constraint
                                where conrelid = entity_ and contype = 'p'
                            ) pk on pk.pkey_attnum = pa.attnum
                        where
                            attrelid = entity_
                            and attnum > 0
                            and pg_catalog.has_column_privilege(working_role, entity_, pa.attname, 'SELECT')
                            and (working_selected_columns is null or pa.attname = any(working_selected_columns) or pk.pkey_attnum is not null)
                    )
                )
                -- Add "record" key for insert and update
                || case
                    when action in ('INSERT', 'UPDATE') then
                        jsonb_build_object(
                            'record',
                            (
                                select
                                    jsonb_object_agg(
                                        -- if unchanged toast, get column name and value from old record
                                        coalesce((c).name, (oc).name),
                                        case
                                            when (c).name is null then (oc).value
                                            else (c).value
                                        end
                                    )
                                from
                                    unnest(columns) c
                                    full outer join unnest(old_columns) oc
                                        on (c).name = (oc).name
                                where
                                    coalesce((c).is_selectable, (oc).is_selectable)
                                    and (working_selected_columns is null or coalesce((c).name, (oc).name) = any(working_selected_columns) or coalesce((c).is_pkey, (oc).is_pkey))
                                    and ( not error_record_exceeds_max_size or (octet_length((c).value::text) <= 64))
                            )
                        )
                    else '{}'::jsonb
                end
                -- Add "old_record" key for update and delete
                || case
                    when action = 'UPDATE' then
                        jsonb_build_object(
                                'old_record',
                                (
                                    select jsonb_object_agg((c).name, (c).value)
                                    from unnest(old_columns) c
                                    where
                                        (c).is_selectable
                                        and (working_selected_columns is null or (c).name = any(working_selected_columns) or (c).is_pkey)
                                        and ( not error_record_exceeds_max_size or (octet_length((c).value::text) <= 64))
                                )
                            )
                    when action = 'DELETE' then
                        jsonb_build_object(
                            'old_record',
                            (
                                select jsonb_object_agg((c).name, (c).value)
                                from unnest(old_columns) c
                                where
                                    (c).is_selectable
                                    and (working_selected_columns is null or (c).name = any(working_selected_columns) or (c).is_pkey)
                                    and ( not error_record_exceeds_max_size or (octet_length((c).value::text) <= 64))
                                    and ( not is_rls_enabled or (c).is_pkey ) -- if RLS enabled, we can't secure deletes so filter to pkey
                            )
                        )
                    else '{}'::jsonb
                end;

                -- Visible subscriptions of the current selected_columns group
                visible_to_subscription_ids = coalesce(
                    (
                        select array_agg(s.subscription_id)
                        from unnest(visible_role_subs) s
                        where s.selected_columns is not distinct from working_selected_columns
                    ),
                    '{}'::uuid[]
                );

                return next (
                    output,
                    is_rls_enabled,
                    visible_to_subscription_ids,
                    case
                        when error_record_exceeds_max_size then array['Error 413: Payload Too Large']
                        else '{}'
                    end
                )::realtime.wal_rls;
            end loop;

        end if;
    end loop;

    perform set_config('role', null, true);
end;
$$;


--
-- Name: authorize(text, text, text, text, text, text[], text[]); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.authorize(role_name text, topic_name text, claims text, sub text, headers text, read_extensions text[], write_extensions text[], OUT read_allowed boolean[], OUT write_allowed boolean[]) RETURNS record
    LANGUAGE plpgsql
    AS $$
declare
  probe_ids uuid[];
  probe_inserted_at timestamp := now() at time zone 'utc';
  visible_ids uuid[];
  ext text;
  allowed boolean;
begin
  -- The probe inserts are rolled back, but they still give the transaction an xid, so it ends
  -- in a commit. Nothing durable was written, so skip waiting on the WAL flush and sync standbys.
  -- Set outside the block below, whose rollback would undo it.
  perform set_config('synchronous_commit', 'off', true);

  -- The RAISE at the end of this block rolls back everything in it.
  begin
    probe_ids := array(select gen_random_uuid() from unnest(read_extensions));

    insert into realtime.messages (id, topic, extension, inserted_at, updated_at)
    select p.id, topic_name, p.extension, probe_inserted_at, probe_inserted_at
    from unnest(probe_ids, read_extensions) as p(id, extension);

    perform set_config('role', role_name, true),
            set_config('realtime.topic', topic_name, true),
            set_config('request.jwt.claims', claims, true),
            set_config('request.jwt.claim.sub', sub, true),
            set_config('request.jwt.claim.role', role_name, true),
            set_config('request.headers', headers, true);

    -- One lookup for every probe, by the full primary key. Skipped without probes, so the
    -- SELECT policies are not planned for a write.
    if cardinality(probe_ids) > 0 then
      visible_ids := array(
        select m.id
        from realtime.messages m
        where m.inserted_at = probe_inserted_at
          and m.id = any(probe_ids));
    end if;

    read_allowed := array(
      select p.id = any(visible_ids)
      from unnest(probe_ids) with ordinality as p(id, n)
      order by p.n);

    write_allowed := '{}';

    foreach ext in array write_extensions loop
      begin
        insert into realtime.messages (topic, extension, inserted_at, updated_at)
        values (topic_name, ext, now() at time zone 'utc', now() at time zone 'utc');

        allowed := true;
      exception when insufficient_privilege then
        allowed := false;
      end;

      write_allowed := write_allowed || allowed;
    end loop;

    raise sqlstate 'RTA01';
  exception when sqlstate 'RTA01' then
    null;
  end;
end;
$$;


--
-- Name: broadcast_changes(text, text, text, text, text, record, record, text); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.broadcast_changes(topic_name text, event_name text, operation text, table_name text, table_schema text, new record, old record, level text DEFAULT 'ROW'::text) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    -- Declare a variable to hold the JSONB representation of the row
    row_data jsonb := '{}'::jsonb;
BEGIN
    IF level = 'STATEMENT' THEN
        RAISE EXCEPTION 'function can only be triggered for each row, not for each statement';
    END IF;
    -- Check the operation type and handle accordingly
    IF operation = 'INSERT' OR operation = 'UPDATE' OR operation = 'DELETE' THEN
        row_data := jsonb_build_object('old_record', OLD, 'record', NEW, 'operation', operation, 'table', table_name, 'schema', table_schema);
        PERFORM realtime.send (row_data, event_name, topic_name);
    ELSE
        RAISE EXCEPTION 'Unexpected operation type: %', operation;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE EXCEPTION 'Failed to process the row: %', SQLERRM;
END;

$$;


--
-- Name: build_prepared_statement_sql(text, regclass, realtime.wal_column[]); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.build_prepared_statement_sql(prepared_statement_name text, entity regclass, columns realtime.wal_column[]) RETURNS text
    LANGUAGE sql
    AS $$
      /*
      Builds a sql string that, if executed, creates a prepared statement to
      tests retrive a row from *entity* by its primary key columns.
      Example
          select realtime.build_prepared_statement_sql('public.notes', '{"id"}'::text[], '{"bigint"}'::text[])
      */
          select
      'prepare ' || prepared_statement_name || ' as
          select
              exists(
                  select
                      1
                  from
                      ' || entity || '
                  where
                      ' || string_agg(quote_ident(pkc.name) || '=' || quote_nullable(pkc.value #>> '{}') , ' and ') || '
              )'
          from
              unnest(columns) pkc
          where
              pkc.is_pkey
          group by
              entity
      $$;


--
-- Name: cast(text, regtype); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime."cast"(val text, type_ regtype) RETURNS jsonb
    LANGUAGE plpgsql IMMUTABLE
    AS $$
declare
  res jsonb;
begin
  if type_::text = 'bytea' then
    return to_jsonb(val);
  end if;
  execute format('select to_jsonb(%L::'|| pg_catalog.format_type(type_, -1) || ')', val) into res;
  return res;
end
$$;


--
-- Name: check_equality_op(realtime.equality_op, regtype, text, text); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.check_equality_op(op realtime.equality_op, type_ regtype, val_1 text, val_2 text) RETURNS boolean
    LANGUAGE plpgsql IMMUTABLE
    AS $$
/*
Casts *val_1* and *val_2* as type *type_* and check the *op* condition for truthiness
*/
declare
    type_name text = pg_catalog.format_type(type_, -1);
    op_symbol text = (
        case
            when op = 'eq' then '='
            when op = 'neq' then '!='
            when op = 'lt' then '<'
            when op = 'lte' then '<='
            when op = 'gt' then '>'
            when op = 'gte' then '>='
            when op = 'in' then '= any'
            else 'UNKNOWN OP'
        end
    );
    res boolean;
begin
    execute format(
        'select %L::'|| type_name || ' ' || op_symbol
        || ' ( %L::'
        || (
            case
                when op = 'in' then type_name || '[]'
                else type_name end
        )
        || ')', val_1, val_2) into res;
    return res;
end;
$$;


--
-- Name: check_equality_op(realtime.equality_op, regtype, text, text, boolean); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.check_equality_op(op realtime.equality_op, type_ regtype, val_1 text, val_2 text, negate boolean) RETURNS boolean
    LANGUAGE plpgsql STABLE
    AS $$
declare
    type_name text = pg_catalog.format_type(type_, -1);
    op_symbol text;
    res boolean;
begin
    -- IS DISTINCT FROM / IS NOT DISTINCT FROM: infix, both sides typed literals
    if op = 'isdistinct' then
        execute format(
            'select %L::%s %s %L::%s',
            val_1,
            type_name,
            case when negate then 'IS NOT DISTINCT FROM' else 'IS DISTINCT FROM' end,
            val_2,
            type_name
        ) into res;
        return res;
    end if;

    -- IS requires a keyword RHS (NULL, TRUE, FALSE, UNKNOWN), not a typed literal
    if op = 'is' then
        if val_2 not in ('null', 'true', 'false', 'unknown') then
            raise exception 'invalid value for is filter: must be null, true, false, or unknown';
        end if;
        execute format(
            'select %L::%s %s %s',
            val_1,
            type_name,
            case when negate then 'IS NOT' else 'IS' end,
            upper(val_2)
        ) into res;
        return res;
    end if;

    op_symbol = case
        when op = 'eq'    then '='
        when op = 'neq'   then '!='
        when op = 'lt'    then '<'
        when op = 'lte'   then '<='
        when op = 'gt'    then '>'
        when op = 'gte'   then '>='
        when op = 'in'    then '= any'
        when op = 'like'   then 'LIKE'
        when op = 'ilike'  then 'ILIKE'
        when op = 'match'  then '~'
        when op = 'imatch' then '~*'
        else null
    end;

    if op_symbol is null then
        raise exception 'unsupported equality operator: %', op::text;
    end if;

    execute format(
        'select %L::%s %s (%L::%s)',
        val_1,
        type_name,
        op_symbol,
        val_2,
        case when op = 'in' then type_name || '[]' else type_name end
    ) into res;

    return case when negate then not res else res end;
end;
$$;


--
-- Name: filters_hash(realtime.user_defined_filter[]); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.filters_hash(filters realtime.user_defined_filter[]) RETURNS bytea
    LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE
    AS $$
  select pg_catalog.int8send(pg_catalog.hash_array_extended(filters, 0))
      || pg_catalog.int8send(pg_catalog.hash_array_extended(filters, 1))
$$;


--
-- Name: is_visible_through_filters(realtime.wal_column[], realtime.user_defined_filter[]); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.is_visible_through_filters(columns realtime.wal_column[], filters realtime.user_defined_filter[]) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    select
        filters is null
        or array_length(filters, 1) is null
        or coalesce(
            count(col.name) = count(1)
            and sum(
                realtime.check_equality_op(
                    op:=f.op,
                    type_:=coalesce(col.type_oid::regtype, col.type_name::regtype),
                    val_1:=col.value #>> '{}',
                    val_2:=f.value,
                    negate:=coalesce(f.negate, false)
                )::int
            ) filter (where col.name is not null) = count(col.name),
            false
        )
    from
        unnest(filters) f
        left join unnest(columns) col
            on f.column_name = col.name;
$$;


--
-- Name: list_changes(name, name, integer, integer); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.list_changes(publication name, slot_name name, max_changes integer, max_record_bytes integer) RETURNS TABLE(wal jsonb, is_rls_enabled boolean, subscription_ids uuid[], errors text[], slot_changes_count bigint)
    LANGUAGE sql
    SET log_min_messages TO 'fatal'
    AS $$
  WITH pub AS (
    SELECT
      concat_ws(
        ',',
        CASE WHEN bool_or(pubinsert) THEN 'insert' ELSE NULL END,
        CASE WHEN bool_or(pubupdate) THEN 'update' ELSE NULL END,
        CASE WHEN bool_or(pubdelete) THEN 'delete' ELSE NULL END
      ) AS w2j_actions,
      coalesce(
        string_agg(
          realtime.wal2json_escape_identifier(schemaname::text)
          || '.'
          || realtime.wal2json_escape_identifier(tablename::text),
          ','
        ) filter (WHERE ppt.tablename IS NOT NULL),
        ''
      ) AS w2j_add_tables
    FROM pg_publication pp
    LEFT JOIN pg_publication_tables ppt ON pp.pubname = ppt.pubname
    WHERE pp.pubname = publication
    GROUP BY pp.pubname
    LIMIT 1
  ),
  -- MATERIALIZED ensures pg_logical_slot_get_changes is called exactly once
  w2j AS MATERIALIZED (
    SELECT x.*, pub.w2j_add_tables
    FROM pub,
         pg_logical_slot_get_changes(
           slot_name, null, max_changes,
           'include-pk', 'true',
           'include-transaction', 'false',
           'include-timestamp', 'true',
           'include-type-oids', 'true',
           'format-version', '2',
           'actions', pub.w2j_actions,
           'add-tables', pub.w2j_add_tables
         ) x
  ),
  slot_count AS (
    SELECT count(*)::bigint AS cnt
    FROM w2j
    WHERE w2j.w2j_add_tables <> ''
  ),
  rls_filtered AS (
    SELECT xyz.wal, xyz.is_rls_enabled, xyz.subscription_ids, xyz.errors
    FROM w2j,
         realtime.apply_rls(
           wal := w2j.data::jsonb,
           max_record_bytes := max_record_bytes
         ) xyz(wal, is_rls_enabled, subscription_ids, errors)
    WHERE w2j.w2j_add_tables <> ''
      AND xyz.subscription_ids[1] IS NOT NULL
  )
  SELECT rf.wal, rf.is_rls_enabled, rf.subscription_ids, rf.errors, sc.cnt
  FROM rls_filtered rf, slot_count sc

  UNION ALL

  SELECT null, null, null, null, sc.cnt
  FROM slot_count sc
  WHERE NOT EXISTS (SELECT 1 FROM rls_filtered)
$$;


--
-- Name: list_changes_sync(name, name, integer, integer); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.list_changes_sync(publication name, slot_name name, max_changes integer, max_record_bytes integer) RETURNS TABLE(wal jsonb, is_rls_enabled boolean, subscription_ids uuid[], errors text[], slot_changes_count bigint)
    LANGUAGE sql
    SET log_min_messages TO 'fatal'
    AS $$
  WITH pub AS (
    SELECT
      concat_ws(
        ',',
        CASE WHEN bool_or(pubinsert) THEN 'insert' ELSE NULL END,
        CASE WHEN bool_or(pubupdate) THEN 'update' ELSE NULL END,
        CASE WHEN bool_or(pubdelete) THEN 'delete' ELSE NULL END
      ) AS w2j_actions,
      coalesce(
        string_agg(
          realtime.wal2json_escape_identifier(schemaname::text)
          || '.'
          || realtime.wal2json_escape_identifier(tablename::text),
          ','
        ) filter (WHERE ppt.tablename IS NOT NULL),
        ''
      ) AS w2j_add_tables
    FROM pg_publication pp
    LEFT JOIN pg_publication_tables ppt ON pp.pubname = ppt.pubname
    WHERE pp.pubname = publication
    GROUP BY pp.pubname
    LIMIT 1
  ),
  -- MATERIALIZED ensures the slot is read exactly once.
  consumed AS MATERIALIZED (
    SELECT x.*, pub.w2j_add_tables
    FROM pub,
         realtime.settled_changes(
           slot_name, max_changes,
           'include-pk', 'true',
           'include-transaction', 'false',
           'include-timestamp', 'true',
           'include-type-oids', 'true',
           'format-version', '2',
           'actions', pub.w2j_actions,
           'add-tables', pub.w2j_add_tables
         ) x
  ),
  slot_count AS (
    SELECT count(*)::bigint AS cnt
    FROM consumed
    WHERE consumed.w2j_add_tables <> ''
  ),
  rls_filtered AS (
    SELECT xyz.wal, xyz.is_rls_enabled, xyz.subscription_ids, xyz.errors
    FROM consumed,
         realtime.apply_rls(
           wal := consumed.data::jsonb,
           max_record_bytes := max_record_bytes
         ) xyz(wal, is_rls_enabled, subscription_ids, errors)
    WHERE consumed.w2j_add_tables <> ''
      AND xyz.subscription_ids[1] IS NOT NULL
  )
  SELECT rf.wal, rf.is_rls_enabled, rf.subscription_ids, rf.errors, sc.cnt
  FROM rls_filtered rf, slot_count sc

  UNION ALL

  SELECT null, null, null, null, sc.cnt
  FROM slot_count sc
  WHERE NOT EXISTS (SELECT 1 FROM rls_filtered)
$$;


--
-- Name: quote_wal2json(regclass); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.quote_wal2json(entity regclass) RETURNS text
    LANGUAGE sql IMMUTABLE STRICT
    AS $$
  SELECT
    realtime.wal2json_escape_identifier(nsp.nspname::text)
    || '.'
    || realtime.wal2json_escape_identifier(pc.relname::text)
  FROM pg_class pc
  JOIN pg_namespace nsp ON pc.relnamespace = nsp.oid
  WHERE pc.oid = entity
$$;


--
-- Name: send(jsonb, text, text, boolean); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.send(payload jsonb, event text, topic text, private boolean DEFAULT true) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  generated_id uuid;
  final_payload jsonb;
BEGIN
  BEGIN
    generated_id := gen_random_uuid();

    -- Add the generated UUID as 'id' to object payloads that don't have one
    IF jsonb_typeof(payload) <> 'object' OR payload ? 'id' THEN
      final_payload := payload;
    ELSE
      final_payload := jsonb_set(payload, '{id}', to_jsonb(generated_id));
    END IF;

    -- Set the topic configuration
    EXECUTE format('SET LOCAL realtime.topic TO %L', topic);

    INSERT INTO realtime.messages (id, payload, event, topic, private, extension)
    VALUES (generated_id, final_payload, event, topic, private, 'broadcast');
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'WarnSendingBroadcastMessage: %', SQLERRM;
  END;
END;
$$;


--
-- Name: send_binary(bytea, text, text, boolean); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.send_binary(payload bytea, event text, topic text, private boolean DEFAULT true) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  generated_id uuid;
BEGIN
  BEGIN
    generated_id := gen_random_uuid();

    EXECUTE format('SET LOCAL realtime.topic TO %L', topic);

    INSERT INTO realtime.messages (id, binary_payload, event, topic, private, extension)
    VALUES (generated_id, payload, event, topic, private, 'broadcast');
  EXCEPTION
    WHEN OTHERS THEN
      RAISE WARNING 'WarnSendingBroadcastMessage: %', SQLERRM;
  END;
END;
$$;


--
-- Name: settled_changes(name, integer, text[]); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.settled_changes(slot_name name, max_changes integer, VARIADIC opts text[]) RETURNS TABLE(lsn pg_lsn, xid xid, data text)
    LANGUAGE plpgsql
    AS $$
declare
  upto pg_lsn;
  total bigint;
  xids xid[];
  starts bigint[];
  snapshot pg_snapshot;
  running_xids xid[];
  xmax_age int;
  cut bigint;
begin
  -- Each statement in a volatile function takes its own snapshot, which is what lets the
  -- check below see a writer that was still in flight when the peek ran. Under REPEATABLE
  -- READ the snapshot never advances, so a deferred change would never be released.
  if current_setting('transaction_isolation') <> 'read committed' then
    raise exception 'realtime.settled_changes requires READ COMMITTED';
  end if;

  -- The peek and the read below cover the same WAL, so the read cannot reach a commit the
  -- check never saw.
  upto := pg_current_wal_flush_lsn();

  -- One entry per transaction, in commit order: its xid and the position of its first
  -- change. The peek uses the caller's own options, so max_changes counts exactly what the
  -- read counts. A non-transactional logical message is emitted as soon as it is decoded,
  -- tagged with the xid of whatever transaction wrote it, so it does not mark where that
  -- transaction starts.
  select coalesce(sum(g.n), 0),
         array_agg(g.x order by g.first) filter (where g.first is not null),
         array_agg(g.first order by g.first) filter (where g.first is not null)
    into total, xids, starts
    from (
      select p.xid as x, count(*) as n,
             min(p.ord) filter (where not case
               when starts_with(p.data, '{"action":"M"') then (p.data::jsonb->>'transactional')::boolean is false
               else false
             end) as first
      from pg_logical_slot_peek_changes(slot_name, upto, max_changes, variadic opts)
           with ordinality as p(lsn, xid, data, ord)
      group by p.xid
    ) g;

  -- Nothing for the caller, but the slot still has to move past what the peek covered.
  if total = 0 then
    perform pg_replication_slot_advance(slot_name, upto);
    return;
  end if;

  if xids is not null then
    -- Taken after the peek is materialized, so a writer that was still in flight during
    -- decoding is guaranteed to show up here.
    snapshot := pg_current_snapshot();

    -- A commit record reaches the WAL before the writer leaves the proc array, so a change
    -- can be decoded while its row is invisible. apply_rls would resolve a policy against a
    -- row it cannot see and authorize it for nobody, while the read consumed it regardless.
    --
    -- xip lists transactions running when the snapshot was taken. It does not cover a writer
    -- whose xid sits at or beyond xmax, which never appears there, so the horizon is checked
    -- too. age() counts backwards from the current xid and so compares correctly across
    -- wraparound.
    select coalesce(array_agg(running.x::xid), array[]::xid[])
      into running_xids
      from pg_snapshot_xip(snapshot) running(x);
    xmax_age := age(pg_snapshot_xmax(snapshot)::xid);

    select min(u.s) into cut
      from unnest(xids, starts) as u(x, s)
      where u.x = any(running_xids) or age(u.x) <= xmax_age;
  end if;

  -- The read stops right after the commit that brings its count to upto_nchanges, so the
  -- count of changes in front of the first unsettled transaction stops it just before that
  -- transaction.
  if cut is null then
    return query
      select p.* from pg_logical_slot_get_changes(slot_name, upto, max_changes, variadic opts) p;
  elsif cut > 1 then
    return query
      select p.* from pg_logical_slot_get_changes(slot_name, upto, (cut - 1)::int, variadic opts) p;
  end if;
end;
$$;


--
-- Name: subscription_check_filters(); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.subscription_check_filters() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
declare
    col_names text[] = coalesce(
            array_agg(a.attname order by a.attnum),
            '{}'::text[]
        )
        from
            pg_catalog.pg_attribute a
        where
            a.attrelid = new.entity
            and a.attnum > 0
            and not a.attisdropped
            and pg_catalog.has_column_privilege(
                (new.claims ->> 'role'),
                a.attrelid,
                a.attnum,
                'SELECT'
            );
    filter realtime.user_defined_filter;
    col_type regtype;
    in_val jsonb;
    selected_col text;
begin
    for filter in select * from unnest(new.filters) loop
        if not filter.column_name = any(col_names) then
            raise exception 'invalid column for filter %', filter.column_name;
        end if;

        col_type = (
            select atttypid::regtype
            from pg_catalog.pg_attribute
            where attrelid = new.entity
                  and attname = filter.column_name
        );
        if col_type is null then
            raise exception 'failed to lookup type for column %', filter.column_name;
        end if;

        if filter.op = 'in'::realtime.equality_op then
            in_val = realtime.cast(filter.value, (col_type::text || '[]')::regtype);
            if coalesce(jsonb_array_length(in_val), 0) > 100 then
                raise exception 'too many values for `in` filter. Maximum 100';
            end if;
        elsif filter.op = 'is'::realtime.equality_op then
            -- `is` requires a keyword RHS rather than a typed literal
            if filter.value not in ('null', 'true', 'false', 'unknown') then
                raise exception 'invalid value for is filter: must be null, true, false, or unknown';
            end if;
            -- IS NULL works for any type, but IS TRUE/FALSE/UNKNOWN require a boolean
            -- operand. Reject the non-null keywords on non-boolean columns here so they
            -- don't abort apply_rls at WAL time.
            if filter.value <> 'null' and col_type <> 'boolean'::regtype then
                raise exception 'is % filter requires a boolean column, got %', filter.value, col_type::text;
            end if;
        elsif filter.op in ('like'::realtime.equality_op, 'ilike'::realtime.equality_op) then
            -- like/ilike apply the text pattern operator (~~); reject column types that
            -- have no such operator instead of failing at WAL time
            if not exists (
                select 1 from pg_catalog.pg_operator
                where oprname = '~~' and oprleft = col_type
            ) then
                raise exception 'operator % requires a text-compatible column type, got %', filter.op::text, col_type::text;
            end if;
        elsif filter.op in ('match'::realtime.equality_op, 'imatch'::realtime.equality_op) then
            -- match/imatch apply the regex operators ~ / ~*; reject column types that have
            -- no such operator (e.g. integer) instead of failing at WAL time, mirroring the
            -- like/ilike guard above.
            if not exists (
                select 1 from pg_catalog.pg_operator
                where oprname = case when filter.op = 'imatch'::realtime.equality_op then '~*' else '~' end
                  and oprleft = col_type
                  and oprright = col_type
                  and oprresult = 'boolean'::regtype
            ) then
                raise exception 'operator % requires a text-compatible column type, got %', filter.op::text, col_type::text;
            end if;
            -- validate the regex eagerly so a bad pattern is rejected here, not inside
            -- apply_rls where it would abort the WAL stream for the entity
            begin
                perform '' ~ filter.value;
            exception when others then
                raise exception 'invalid regular expression for % filter: %', filter.op::text, sqlerrm;
            end;
        else
            -- eq/neq/lt/lte/gt/gte: value must be coercable to the type
            perform realtime.cast(filter.value, col_type);
        end if;
    end loop;

    if new.selected_columns is not null then
        for selected_col in select * from unnest(new.selected_columns) loop
            if not selected_col = any(col_names) then
                raise exception 'invalid column for select %', selected_col;
            end if;
        end loop;
    end if;

    -- Apply consistent order to filters so the unique constraint can't be tricked by a
    -- different filter order. negate is part of the sort key.
    new.filters = coalesce(
        array_agg(f order by f.column_name, f.op, f.value, f.negate),
        '{}'
    ) from unnest(new.filters) f;

    -- Normalize selected_columns order so ARRAY['a','b'] and ARRAY['b','a'] are treated
    -- as the same subscription group in apply_rls. Preserve an empty array as '{}'
    -- ("primary keys only") so it stays distinct from NULL ("all columns"); array_agg
    -- over an empty set would otherwise collapse '{}' back to NULL.
    if new.selected_columns is not null then
        new.selected_columns = coalesce(
            (
                select array_agg(c order by c)
                from unnest(new.selected_columns) c
            ),
            '{}'::text[]
        );
    end if;

    return new;
end;
$$;


--
-- Name: to_regrole(text); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.to_regrole(role_name text) RETURNS regrole
    LANGUAGE sql IMMUTABLE
    AS $$ select role_name::regrole $$;


--
-- Name: topic(); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.topic() RETURNS text
    LANGUAGE sql STABLE
    AS $$
select nullif(current_setting('realtime.topic', true), '')::text;
$$;


--
-- Name: wal2json_escape_identifier(text); Type: FUNCTION; Schema: realtime; Owner: -
--

CREATE FUNCTION realtime.wal2json_escape_identifier(name text) RETURNS text
    LANGUAGE sql IMMUTABLE STRICT
    AS $$
  -- Prefix `\`, `,`, `.`, and any whitespace with `\`
  SELECT regexp_replace(name, '([\\,.[:space:]])', '\\\1', 'g')
$$;


--
-- Name: create_preauthorization_atomic(jsonb, jsonb, boolean); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.create_preauthorization_atomic(p_payload jsonb, p_items jsonb, p_save_client_suggestion boolean DEFAULT true) RETURNS public.pre_authorizations
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare
  v_preauth public.pre_authorizations;
  v_item jsonb;
  v_fingerprint text;
  v_existing text;
  v_name text := trim(coalesce(p_payload->>'client_name',''));
  v_items jsonb := coalesce(p_items,'[]'::jsonb);
  v_facility uuid := nullif(p_payload->>'facility_id','')::uuid;
  v_total numeric := 0;
  v_qty numeric;
  v_unit numeric;
begin
  if (select auth.uid()) is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
  if not security_internal.current_user_has_permission('preauth.write') then raise exception 'PERMISSION_DENIED' using errcode='42501'; end if;
  if v_facility is null then raise exception 'FACILITY_REQUIRED'; end if;
  if not security_internal.user_has_facility_access(v_facility) then raise exception 'FACILITY_ACCESS_DENIED' using errcode='42501'; end if;
  if v_name='' then raise exception 'CLIENT_NAME_REQUIRED'; end if;
  if trim(coalesce(p_payload->>'insurer_name',''))='' then raise exception 'INSURER_NAME_REQUIRED'; end if;
  if jsonb_typeof(v_items) <> 'array' or jsonb_array_length(v_items)=0 then raise exception 'PREAUTH_ITEMS_REQUIRED'; end if;
  for v_item in select value from jsonb_array_elements(v_items) loop
    if trim(coalesce(v_item->>'description',''))='' then raise exception 'CHARGE_DESCRIPTION_REQUIRED'; end if;
    v_qty := coalesce((v_item->>'quantity')::numeric,0); v_unit := coalesce((v_item->>'unit_price')::numeric,0);
    if v_qty <= 0 or v_unit < 0 then raise exception 'INVALID_CHARGE_VALUE'; end if;
    v_total := v_total + round(v_qty*v_unit,2);
  end loop;
  if round(coalesce((p_payload->>'total_cost')::numeric,v_total),2) <> round(v_total,2) then raise exception 'TOTAL_COST_MISMATCH'; end if;
  v_fingerprint := public.pre_auth_complete_fingerprint(nullif(p_payload->>'patient_id','')::uuid,v_name,nullif(p_payload->>'client_date_of_birth','')::date,nullif(p_payload->>'client_identifier',''),nullif(p_payload->>'client_membership_number',''),nullif(p_payload->>'insurance_company_id','')::uuid,p_payload->>'insurer_name',p_payload->>'insurer_member_number',p_payload->>'insurer_plan_name',p_payload->>'insurer_policy_reference',nullif(p_payload->>'doctor_id','')::uuid,nullif(p_payload->>'procedure_id','')::uuid,nullif(p_payload->>'procedure_date','')::date,p_payload->>'diagnosis',v_total,v_items);
  select pa.request_number into v_existing from public.pre_authorizations pa where pa.facility_id=v_facility and pa.dedup_fingerprint=v_fingerprint and pa.created_at>=now()-interval '30 days' and lower(coalesce(pa.status,''))<>'rejected' order by pa.created_at desc limit 1;
  if v_existing is not null then raise exception 'DUPLICATE_PREAUTH: An equivalent pre-authorization already exists (request #%).',v_existing using errcode='23505',hint='Open the existing request before creating another one.'; end if;
  insert into public.pre_authorizations(patient_id,client_name,client_date_of_birth,client_phone,client_email,client_address,client_identifier,client_membership_number,doctor_id,procedure_id,diagnosis,procedure_date,insurance_company_id,insurer_name,insurer_member_number,insurer_plan_name,insurer_phone,insurer_email,insurer_policy_reference,provider_name,provider_address,provider_phone,total_cost,status,created_by,accommodation_days,clinical_notes,approval_notes,custom_diagnoses,diagnosis_ids,template_id,dedup_fingerprint,duplicate_checked_at,facility_id)
  values(nullif(p_payload->>'patient_id','')::uuid,v_name,nullif(p_payload->>'client_date_of_birth','')::date,nullif(p_payload->>'client_phone',''),nullif(p_payload->>'client_email',''),nullif(p_payload->>'client_address',''),nullif(p_payload->>'client_identifier',''),nullif(p_payload->>'client_membership_number',''),nullif(p_payload->>'doctor_id','')::uuid,nullif(p_payload->>'procedure_id','')::uuid,nullif(p_payload->>'diagnosis',''),nullif(p_payload->>'procedure_date','')::date,nullif(p_payload->>'insurance_company_id','')::uuid,trim(p_payload->>'insurer_name'),nullif(p_payload->>'insurer_member_number',''),nullif(p_payload->>'insurer_plan_name',''),nullif(p_payload->>'insurer_phone',''),nullif(p_payload->>'insurer_email',''),nullif(p_payload->>'insurer_policy_reference',''),nullif(p_payload->>'provider_name',''),nullif(p_payload->>'provider_address',''),nullif(p_payload->>'provider_phone',''),round(v_total,2),coalesce(nullif(p_payload->>'status',''),'pending'),(select auth.uid()),nullif(p_payload->>'accommodation_days','')::integer,nullif(p_payload->>'clinical_notes',''),nullif(p_payload->>'approval_notes',''),coalesce(p_payload->'custom_diagnoses','[]'::jsonb),coalesce(p_payload->'diagnosis_ids','[]'::jsonb),nullif(p_payload->>'template_id','')::uuid,v_fingerprint,now(),v_facility) returning * into v_preauth;
  for v_item in select value from jsonb_array_elements(v_items) loop
    v_qty := (v_item->>'quantity')::numeric; v_unit := (v_item->>'unit_price')::numeric;
    insert into public.preauth_items(preauth_id,description,quantity,unit_price,amount) values(v_preauth.id,trim(v_item->>'description'),v_qty::integer,v_unit,round(v_qty*v_unit,2));
  end loop;
  if p_save_client_suggestion then
    insert into public.preauth_client_suggestions(normalized_name,client_name,date_of_birth,phone,email,address,identifier,membership_number,source_patient_id,created_by,facility_id)
    values(public.normalize_preauth_client_name(v_name),v_name,nullif(p_payload->>'client_date_of_birth','')::date,nullif(p_payload->>'client_phone',''),nullif(p_payload->>'client_email',''),nullif(p_payload->>'client_address',''),nullif(p_payload->>'client_identifier',''),nullif(p_payload->>'client_membership_number',''),nullif(p_payload->>'patient_id','')::uuid,(select auth.uid()),v_facility)
    on conflict (facility_id,normalized_name,coalesce(membership_number,''),coalesce(phone,'')) do update set client_name=excluded.client_name,date_of_birth=coalesce(excluded.date_of_birth,public.preauth_client_suggestions.date_of_birth),phone=coalesce(excluded.phone,public.preauth_client_suggestions.phone),email=coalesce(excluded.email,public.preauth_client_suggestions.email),address=coalesce(excluded.address,public.preauth_client_suggestions.address),identifier=coalesce(excluded.identifier,public.preauth_client_suggestions.identifier),membership_number=coalesce(excluded.membership_number,public.preauth_client_suggestions.membership_number),source_patient_id=coalesce(excluded.source_patient_id,public.preauth_client_suggestions.source_patient_id),use_count=public.preauth_client_suggestions.use_count+1,last_used_at=now(),updated_at=now();
  end if;
  return v_preauth;
end;
$$;


--
-- Name: current_user_has_any_role(public.app_role[]); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.current_user_has_any_role(p_roles public.app_role[]) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$ select exists (select 1 from public.user_roles ur where ur.user_id=(select auth.uid()) and ur.role=any(p_roles)); $$;


--
-- Name: current_user_has_permission(text); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.current_user_has_permission(p_permission_key text) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
      SELECT
        security_internal.current_user_has_any_role(
          ARRAY['superuser','admin']::public.app_role[]
        )
        OR EXISTS (
          SELECT 1
          FROM public.user_permission_overrides uo
          WHERE uo.user_id = (SELECT auth.uid())
            AND uo.permission_key = p_permission_key
            AND uo.allowed = true
        )
        OR (
          NOT EXISTS (
            SELECT 1
            FROM public.user_permission_overrides uo
            WHERE uo.user_id = (SELECT auth.uid())
              AND uo.permission_key = p_permission_key
          )
          AND EXISTS (
            SELECT 1
            FROM public.user_roles ur
            JOIN public.role_permissions rp
              ON rp.role::text = ur.role::text
            WHERE ur.user_id = (SELECT auth.uid())
              AND rp.permission_key = p_permission_key
              AND true
          )
        );
    $$;


--
-- Name: FUNCTION current_user_has_permission(p_permission_key text); Type: COMMENT; Schema: security_internal; Owner: -
--

COMMENT ON FUNCTION security_internal.current_user_has_permission(p_permission_key text) IS 'Effective permission helper: superuser/admin roles bypass ordinary permission overrides; ordinary users retain explicit-denial precedence.';


--
-- Name: finalize_preauthorization_handoff(uuid, jsonb, numeric, jsonb, jsonb, text, text, text); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.finalize_preauthorization_handoff(p_preauth_id uuid, p_snapshot jsonb, p_total_cost numeric, p_recipient_manifest jsonb, p_attachment_manifest jsonb, p_subject text, p_message_body text, p_idempotency_key text) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_row public.pre_authorizations%rowtype;
  v_existing public.preauth_submissions%rowtype;
  v_duplicate public.pre_authorizations%rowtype;
  v_version public.preauthorization_versions%rowtype;
  v_document public.preauth_document_registry%rowtype;
  v_handoff public.preauth_handoff_log%rowtype;
  v_submission public.preauth_submissions%rowtype;
  v_version_number integer;
  v_hash text;
  v_document_name text;
  v_attachment_name text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING errcode='42501'; END IF;
  IF NOT security_internal.current_user_has_permission('preauth.write') THEN RAISE EXCEPTION 'PREAUTH_WRITE_REQUIRED' USING errcode='42501'; END IF;
  IF length(trim(coalesce(p_idempotency_key,''))) < 8 OR length(p_idempotency_key) > 200 THEN RAISE EXCEPTION 'INVALID_IDEMPOTENCY_KEY' USING errcode='22023'; END IF;
  IF jsonb_typeof(p_snapshot) <> 'object' THEN RAISE EXCEPTION 'INVALID_PREAUTH_SNAPSHOT' USING errcode='22023'; END IF;
  IF jsonb_typeof(p_recipient_manifest) <> 'array' OR jsonb_array_length(p_recipient_manifest)=0 THEN RAISE EXCEPTION 'HANDOFF_RECIPIENTS_REQUIRED' USING errcode='22023'; END IF;
  IF jsonb_typeof(coalesce(p_attachment_manifest,'[]'::jsonb)) <> 'array' THEN RAISE EXCEPTION 'INVALID_ATTACHMENT_MANIFEST' USING errcode='22023'; END IF;
  SELECT * INTO v_row FROM public.pre_authorizations WHERE id=p_preauth_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'PREAUTH_NOT_FOUND' USING errcode='P0002'; END IF;
  IF v_row.facility_id IS NULL THEN RAISE EXCEPTION 'FACILITY_REQUIRED'; END IF;
  IF NOT security_internal.user_has_facility_access(v_row.facility_id) THEN RAISE EXCEPTION 'FACILITY_ACCESS_DENIED' USING errcode='42501'; END IF;
  IF p_total_cost IS NULL OR p_total_cost <> v_row.total_cost THEN RAISE EXCEPTION 'TOTAL_COST_MISMATCH' USING errcode='22023'; END IF;
  SELECT * INTO v_existing FROM public.preauth_submissions WHERE preauth_id=p_preauth_id AND idempotency_key=p_idempotency_key FOR UPDATE;
  IF FOUND THEN
    SELECT * INTO v_document FROM public.preauth_document_registry WHERE preauth_id=p_preauth_id AND version_number=v_existing.version_number;
    SELECT * INTO v_handoff FROM public.preauth_handoff_log WHERE preauth_id=p_preauth_id AND version_number=v_existing.version_number AND idempotency_key=p_idempotency_key;
    RETURN jsonb_build_object('version_id',v_document.id,'version_number',v_existing.version_number,'submission_id',v_existing.id,'document_id',v_document.id,'handoff_id',v_handoff.id,'idempotent',true);
  END IF;
  IF nullif(trim(coalesce(v_row.duplicate_signature,'')),'') IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtextextended(v_row.facility_id::text || ':' || v_row.duplicate_signature, 0));
    SELECT * INTO v_duplicate FROM public.pre_authorizations WHERE facility_id=v_row.facility_id AND duplicate_signature=v_row.duplicate_signature AND id<>v_row.id AND status IN ('draft','prepared') ORDER BY created_at ASC LIMIT 1;
    IF FOUND THEN RAISE EXCEPTION 'DUPLICATE_PREAUTH' USING errcode='23505', DETAIL=coalesce(v_duplicate.request_number,v_duplicate.id::text); END IF;
  END IF;
  v_version_number := greatest(coalesce(v_row.document_revision,0),coalesce(v_row.version,0),coalesce((SELECT max(version_number) FROM public.preauthorization_versions WHERE preauth_id=p_preauth_id),0))+1;
  v_hash := encode(extensions.digest(convert_to(p_snapshot::text,'UTF8'),'sha256'),'hex');
  v_document_name := coalesce(nullif(trim(v_row.request_number),''),'pre-authorization-'||p_preauth_id::text)||'-revision-'||v_version_number::text;
  v_attachment_name := v_document_name||'.pdf';
  INSERT INTO public.preauthorization_versions(preauth_id,version_number,action,snapshot,fingerprint,created_by,facility_id) VALUES(p_preauth_id,v_version_number,'prepared',p_snapshot,v_hash,v_uid,v_row.facility_id) RETURNING * INTO v_version;
  v_document := security_internal.register_preauth_document(p_preauth_id,v_version_number,p_snapshot,v_document_name,v_row.facility_id);
  v_handoff := security_internal.prepare_preauth_handoff(v_document.id,v_document.snapshot_hash,p_idempotency_key,p_recipient_manifest,coalesce(p_subject,''),coalesce(p_message_body,''),v_attachment_name);
  INSERT INTO public.pre_auth_submissions(preauth_id,version_number,channel,status,idempotency_key,recipient,submitted_by,facility_id) VALUES(p_preauth_id,v_version_number,'email','queued',p_idempotency_key,(SELECT elem->>'email' FROM jsonb_array_elements(p_recipient_manifest) elem WHERE elem->>'type'='to' LIMIT 1),v_uid,v_row.facility_id) RETURNING * INTO v_submission;
  UPDATE public.pre_authorizations SET document_revision=v_version_number,document_payload=p_snapshot,document_finalized_at=coalesce(document_finalized_at,now()) WHERE id=p_preauth_id;
  RETURN jsonb_build_object('version_id',v_version.id,'version_number',v_version_number,'submission_id',v_submission.id,'document_id',v_document.id,'handoff_id',v_handoff.id,'idempotent',false);
END;
$$;


--
-- Name: find_duplicate_preauthorization(uuid, uuid, uuid, uuid, date, text, jsonb, uuid); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.find_duplicate_preauthorization(p_patient_id uuid, p_insurance_company_id uuid, p_doctor_id uuid, p_procedure_id uuid, p_procedure_date date, p_diagnosis text, p_items jsonb, p_exclude_id uuid DEFAULT NULL::uuid) RETURNS TABLE(id uuid, request_number text, status text, current_state text, created_at timestamp with time zone, total_cost numeric, patient_id uuid)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
  with candidate as (select public.build_preauth_dedup_fingerprint(p_patient_id,p_insurance_company_id,p_doctor_id,p_procedure_id,p_procedure_date,p_diagnosis,p_items) fingerprint)
  select pa.id,pa.request_number,pa.status,pa.current_state,pa.created_at,pa.total_cost,pa.patient_id
  from public.pre_authorizations pa,candidate c
  where pa.dedup_fingerprint=c.fingerprint and pa.id is distinct from p_exclude_id and pa.created_at>=now()-interval '30 days' and lower(coalesce(pa.status,''))<>'rejected'
  order by pa.created_at desc limit 1;
$$;


--
-- Name: guard_duplicate_preauthorization(); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.guard_duplicate_preauthorization() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare fingerprint text; existing_request text;
begin
  if (select auth.uid()) is null then raise exception 'Authentication required' using errcode='42501'; end if;
  fingerprint := public.build_preauth_text_identity_fingerprint(new.patient_id,new.client_name,new.client_date_of_birth,new.client_identifier,new.client_membership_number,new.insurance_company_id,new.insurer_name,new.insurer_member_number,new.insurer_plan_name,new.insurer_policy_reference,new.doctor_id,new.procedure_id,new.procedure_date,new.diagnosis,new.total_cost);
  select pa.request_number into existing_request from public.pre_authorizations pa where pa.dedup_fingerprint=fingerprint and pa.created_at>=now()-interval '30 days' and lower(coalesce(pa.status,''))<>'rejected' order by pa.created_at desc limit 1;
  if existing_request is not null then raise exception 'DUPLICATE_PREAUTH: An equivalent pre-authorization already exists (request #%).',existing_request using errcode='23505',hint='Open the existing request or materially change the request details before creating another one.'; end if;
  new.dedup_fingerprint:=fingerprint; new.duplicate_checked_at:=now(); return new;
end;
$$;


--
-- Name: guard_preauth_lifecycle_mutation(); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.guard_preauth_lifecycle_mutation() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
begin
  if current_setting('app.careflow_preauth_transition', true) = '1' then
    return new;
  end if;
  if new.current_state is distinct from old.current_state
     or new.status is distinct from old.status
     or new.submitted_at is distinct from old.submitted_at
     or new.approved_at is distinct from old.approved_at
     or new.approved_by is distinct from old.approved_by
     or new.rejection_reason is distinct from old.rejection_reason
  then
    raise exception 'PREAUTH_LIFECYCLE_RPC_REQUIRED' using errcode='42501', hint='Use public.transition_preauthorization_atomic for workflow state changes.';
  end if;
  return new;
end;
$$;


--
-- Name: preauth_snapshot(uuid); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.preauth_snapshot(p_id uuid) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare v_header jsonb; v_items jsonb;
begin
  if (select auth.uid()) is null then raise exception 'Authentication required' using errcode='42501'; end if;
  select to_jsonb(p)-'created_by' into v_header from public.pre_authorizations p where p.id=p_id;
  if v_header is null then raise exception 'Pre-authorization not found' using errcode='P0002'; end if;
  select coalesce(jsonb_agg(to_jsonb(i) order by i.id),'[]'::jsonb) into v_items from public.preauth_items i where i.preauth_id=p_id;
  return jsonb_build_object('request',v_header,'items',v_items);
end;
$$;


--
-- Name: prepare_preauth_handoff(uuid, text, text, jsonb, text, text, text); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.prepare_preauth_handoff(p_document_id uuid, p_snapshot_hash text, p_idempotency_key text, p_recipients jsonb, p_subject text, p_message_body text, p_attachment_name text) RETURNS public.preauth_handoff_log
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $_$
declare
  v_uid uuid := auth.uid();
  v_doc public.preauth_document_registry%rowtype;
  v_existing public.preauth_handoff_log%rowtype;
  v_result public.preauth_handoff_log;
begin
  if v_uid is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
  if not security_internal.current_user_has_permission('preauth.write') then raise exception 'PREAUTH_WRITE_REQUIRED' using errcode='42501'; end if;
  if length(trim(coalesce(p_idempotency_key,''))) < 8 or length(p_idempotency_key) > 200 then raise exception 'INVALID_IDEMPOTENCY_KEY' using errcode='22023'; end if;
  if p_snapshot_hash !~ '^[0-9a-f]{64}$' then raise exception 'INVALID_SNAPSHOT_HASH' using errcode='22023'; end if;
  select * into v_doc from public.preauth_document_registry where id=p_document_id for update;
  if not found then raise exception 'PREAUTH_DOCUMENT_NOT_FOUND' using errcode='P0002'; end if;
  if not security_internal.user_has_facility_access(v_doc.facility_id) then raise exception 'FACILITY_ACCESS_DENIED' using errcode='42501'; end if;
  if v_doc.snapshot_hash <> p_snapshot_hash then raise exception 'PREAUTH_HANDOFF_SNAPSHOT_MISMATCH' using errcode='P0001'; end if;
  if jsonb_typeof(p_recipients) <> 'array' or jsonb_array_length(p_recipients)=0 then raise exception 'HANDOFF_RECIPIENTS_REQUIRED' using errcode='22023'; end if;
  select * into v_existing from public.preauth_handoff_log where document_id=p_document_id and idempotency_key=p_idempotency_key for update;
  if found then
    if v_existing.snapshot_hash <> p_snapshot_hash or v_existing.recipients is distinct from p_recipients or v_existing.subject is distinct from p_subject or v_existing.message_body is distinct from p_message_body or v_existing.attachment_name is distinct from p_attachment_name then
      raise exception 'PREAUTH_HANDOFF_CONFLICT' using errcode='P0001';
    end if;
    return v_existing;
  end if;
  insert into public.preauth_handoff_log(document_id,preauth_id,version_number,snapshot_hash,idempotency_key,recipients,subject,message_body,attachment_name,prepared_by,facility_id)
  values(v_doc.id,v_doc.preauth_id,v_doc.version_number,v_doc.snapshot_hash,p_idempotency_key,p_recipients,p_subject,p_message_body,p_attachment_name,v_uid,v_doc.facility_id)
  returning * into v_result;
  return v_result;
end;
$_$;


--
-- Name: register_preauth_document(uuid, integer, jsonb, text, uuid); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.register_preauth_document(p_preauth_id uuid, p_version_number integer, p_snapshot jsonb, p_document_name text, p_facility_id uuid) RETURNS public.preauth_document_registry
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare
  v_uid uuid := auth.uid();
  v_revision public.preauthorization_versions%rowtype;
  v_existing public.preauth_document_registry%rowtype;
  v_hash text;
  v_result public.preauth_document_registry;
begin
  if v_uid is null then raise exception 'AUTH_REQUIRED' using errcode = '42501'; end if;
  if not security_internal.current_user_has_permission('preauth.write') then raise exception 'PREAUTH_WRITE_REQUIRED' using errcode = '42501'; end if;
  if not security_internal.user_has_facility_access(p_facility_id) then raise exception 'FACILITY_ACCESS_DENIED' using errcode = '42501'; end if;
  select * into v_revision from public.preauthorization_versions where preauth_id=p_preauth_id and version_number=p_version_number and facility_id=p_facility_id;
  if not found then raise exception 'PREAUTH_REVISION_NOT_FOUND' using errcode = 'P0002'; end if;
  if p_snapshot is distinct from v_revision.snapshot then raise exception 'PREAUTH_FROZEN_SNAPSHOT_MISMATCH' using errcode = 'P0001'; end if;
  v_hash := encode(extensions.digest(convert_to(p_snapshot::text,'UTF8'),'sha256'),'hex');
  select * into v_existing from public.preauth_document_registry where preauth_id=p_preauth_id and version_number=p_version_number for update;
  if found then
    if v_existing.snapshot_hash <> v_hash or v_existing.snapshot is distinct from p_snapshot or v_existing.document_name <> p_document_name or v_existing.facility_id <> p_facility_id then
      raise exception 'PREAUTH_DOCUMENT_CONFLICT' using errcode = 'P0001';
    end if;
    return v_existing;
  end if;
  insert into public.preauth_document_registry(preauth_id,version_number,snapshot,snapshot_hash,document_name,document_format,status,created_by,facility_id)
  values(p_preauth_id,p_version_number,p_snapshot,v_hash,p_document_name,'pdf','prepared',v_uid,p_facility_id)
  returning * into v_result;
  return v_result;
end;
$$;


--
-- Name: set_preauth_request_number(); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.set_preauth_request_number() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
begin
  if new.request_number is null or btrim(new.request_number)='' then
    new.request_number := 'PA-' || extract(year from coalesce(new.created_at,now()))::text || '-' || upper(substring(replace(new.id::text,'-','') from 1 for 8));
  end if;
  return new;
end;
$$;


--
-- Name: transition_preauthorization_atomic(uuid, text, text); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.transition_preauthorization_atomic(p_preauth_id uuid, p_target_state text, p_note text DEFAULT NULL::text) RETURNS public.pre_authorizations
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare
  v_uid uuid := (select auth.uid());
  v_row public.pre_authorizations;
  v_current text;
  v_target text := trim(coalesce(p_target_state,''));
  v_note text := nullif(trim(coalesce(p_note,'')), '');
  v_items jsonb;
  v_snapshot jsonb;
  v_next_version integer;
  v_status text;
begin
  if v_uid is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
  select * into v_row from public.pre_authorizations where id=p_preauth_id for update;
  if not found then raise exception 'PREAUTH_NOT_FOUND' using errcode='P0002'; end if;
  if v_row.facility_id is null then raise exception 'FACILITY_REQUIRED'; end if;
  if not security_internal.user_has_facility_access(v_row.facility_id) then raise exception 'FACILITY_ACCESS_DENIED' using errcode='42501'; end if;
  v_current := case lower(coalesce(v_row.current_state,v_row.status,''))
    when 'draft' then 'Draft'
    when 'pending' then 'PendingApproval'
    when 'pendingapproval' then 'PendingApproval'
    when 'approved' then 'Approved'
    when 'rejected' then 'Rejected'
    when 'completed' then 'Completed'
    else 'Draft'
  end;
  if v_target not in ('Draft','PendingApproval','Approved','Rejected','Completed') then raise exception 'INVALID_TARGET_STATE' using errcode='22023'; end if;
  if v_target in ('PendingApproval','Draft') then
    if not security_internal.current_user_has_permission('preauth.write') then raise exception 'PREAUTH_WRITE_REQUIRED' using errcode='42501'; end if;
  else
    if not security_internal.current_user_has_permission('preauth.approve') then raise exception 'PREAUTH_APPROVE_REQUIRED' using errcode='42501'; end if;
  end if;
  if not ((v_current='Draft' and v_target='PendingApproval') or (v_current='PendingApproval' and v_target in ('Approved','Rejected','Draft')) or (v_current='Approved' and v_target in ('Completed','Rejected')) or (v_current='Rejected' and v_target='Draft')) then
    raise exception 'INVALID_PREAUTH_TRANSITION: % -> %',v_current,v_target using errcode='22023';
  end if;
  if v_target='Rejected' and v_note is null then raise exception 'REJECTION_REASON_REQUIRED' using errcode='22023'; end if;
  perform set_config('app.careflow_preauth_transition','1',true);
  v_status := case v_target when 'Draft' then 'draft' when 'PendingApproval' then 'pending' when 'Approved' then 'approved' when 'Rejected' then 'rejected' when 'Completed' then 'completed' end;
  update public.pre_authorizations
  set current_state=v_target,
      status=v_status,
      submitted_at=case when v_target='PendingApproval' then coalesce(submitted_at,now()) when v_target='Draft' then null else submitted_at end,
      approved_at=case when v_target='Approved' then now() when v_target in ('Draft','PendingApproval','Rejected') then null else approved_at end,
      approved_by=case when v_target='Approved' then v_uid when v_target in ('Draft','PendingApproval','Rejected') then null else approved_by end,
      rejection_reason=case when v_target='Rejected' then v_note when v_target in ('Draft','PendingApproval','Approved','Completed') then null else rejection_reason end,
      version=coalesce(version,0)+1
  where id=p_preauth_id returning * into v_row;
  select coalesce(jsonb_agg(to_jsonb(i) order by i.id),'[]'::jsonb) into v_items from public.preauth_items i where i.preauth_id=p_preauth_id;
  v_snapshot := jsonb_build_object('request',to_jsonb(v_row),'items',v_items,'transitioned_by',v_uid,'transitioned_at',now());
  -- The parent version is incremented atomically above. Use that exact value for
  -- the immutable history row so the browser's legacy snapshot attempt conflicts
  -- harmlessly instead of creating an extra version on the first transition.
  v_next_version := coalesce(v_row.version, 1);
  insert into public.preauth_versions(preauth_id,version_number,state,snapshot,change_note,edited_by,edited_by_name)
  values(p_preauth_id,v_next_version,v_target,v_snapshot,v_note,v_uid,coalesce((select email from auth.users where id=v_uid),''))
  on conflict (preauth_id,version_number) do nothing;
  return v_row;
end;
$$;


--
-- Name: update_preauthorization_atomic(uuid, jsonb, jsonb, text); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.update_preauthorization_atomic(p_preauth_id uuid, p_payload jsonb, p_items jsonb, p_reason text DEFAULT 'amended'::text) RETURNS public.pre_authorizations
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare
  v_row public.pre_authorizations;
  v_item jsonb;
  v_total numeric := 0;
  v_qty numeric;
  v_unit numeric;
  v_fp text;
  v_existing uuid;
  v_facility uuid;
begin
  if (select auth.uid()) is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
  if not security_internal.current_user_has_permission('preauth.write') then raise exception 'PERMISSION_DENIED' using errcode='42501'; end if;
  select * into v_row from public.pre_authorizations where id=p_preauth_id for update;
  if not found then raise exception 'PREAUTH_NOT_FOUND'; end if;
  v_facility := v_row.facility_id;
  if v_facility is null then raise exception 'FACILITY_REQUIRED'; end if;
  if not security_internal.user_has_facility_access(v_facility) then raise exception 'FACILITY_ACCESS_DENIED' using errcode='42501'; end if;
  if trim(coalesce(p_payload->>'client_name',v_row.client_name,''))='' then raise exception 'CLIENT_NAME_REQUIRED'; end if;
  if trim(coalesce(p_payload->>'insurer_name',v_row.insurer_name,''))='' then raise exception 'INSURER_NAME_REQUIRED'; end if;
  if jsonb_typeof(coalesce(p_items,'[]'::jsonb)) <> 'array' or jsonb_array_length(coalesce(p_items,'[]'::jsonb))=0 then raise exception 'PREAUTH_ITEMS_REQUIRED'; end if;
  for v_item in select value from jsonb_array_elements(p_items) loop
    if trim(coalesce(v_item->>'description',''))='' then raise exception 'CHARGE_DESCRIPTION_REQUIRED'; end if;
    v_qty := coalesce((v_item->>'quantity')::numeric,0); v_unit := coalesce((v_item->>'unit_price')::numeric,0);
    if v_qty <= 0 or v_unit < 0 then raise exception 'INVALID_CHARGE_VALUE'; end if;
    v_total := v_total + round(v_qty*v_unit,2);
  end loop;
  if round(coalesce((p_payload->>'total_cost')::numeric,v_total),2) <> round(v_total,2) then raise exception 'TOTAL_COST_MISMATCH'; end if;
  v_fp := public.pre_auth_complete_fingerprint(nullif(p_payload->>'patient_id','')::uuid,coalesce(nullif(trim(p_payload->>'client_name'),''),v_row.client_name),nullif(p_payload->>'client_date_of_birth','')::date,nullif(p_payload->>'client_identifier',''),nullif(p_payload->>'client_membership_number',''),nullif(p_payload->>'insurance_company_id','')::uuid,p_payload->>'insurer_name',p_payload->>'insurer_member_number',p_payload->>'insurer_plan_name',p_payload->>'insurer_policy_reference',nullif(p_payload->>'doctor_id','')::uuid,nullif(p_payload->>'procedure_id','')::uuid,nullif(p_payload->>'procedure_date','')::date,p_payload->>'diagnosis',v_total,p_items);
  select id into v_existing from public.pre_authorizations where facility_id=v_facility and dedup_fingerprint=v_fp and id<>p_preauth_id and created_at>=now()-interval '30 days' and lower(coalesce(status,''))<>'rejected' order by created_at desc limit 1;
  if v_existing is not null then raise exception 'DUPLICATE_PREAUTH:%',v_existing using errcode='23505'; end if;
  perform set_config('app.careflow_preauth_transition','1',true);
  update public.pre_authorizations set patient_id=nullif(p_payload->>'patient_id','')::uuid,client_name=coalesce(nullif(trim(p_payload->>'client_name'),''),v_row.client_name),client_date_of_birth=nullif(p_payload->>'client_date_of_birth','')::date,client_phone=nullif(p_payload->>'client_phone',''),client_email=nullif(p_payload->>'client_email',''),client_address=nullif(p_payload->>'client_address',''),client_identifier=nullif(p_payload->>'client_identifier',''),client_membership_number=nullif(p_payload->>'client_membership_number',''),doctor_id=nullif(p_payload->>'doctor_id','')::uuid,procedure_id=nullif(p_payload->>'procedure_id','')::uuid,diagnosis=nullif(p_payload->>'diagnosis',''),procedure_date=nullif(p_payload->>'procedure_date','')::date,insurance_company_id=nullif(p_payload->>'insurance_company_id','')::uuid,insurer_name=coalesce(nullif(trim(p_payload->>'insurer_name'),''),v_row.insurer_name),insurer_member_number=nullif(p_payload->>'insurer_member_number',''),insurer_plan_name=nullif(p_payload->>'insurer_plan_name',''),insurer_phone=nullif(p_payload->>'insurer_phone',''),insurer_email=nullif(p_payload->>'insurer_email',''),insurer_policy_reference=nullif(p_payload->>'insurer_policy_reference',''),provider_name=nullif(p_payload->>'provider_name',''),provider_address=nullif(p_payload->>'provider_address',''),provider_phone=nullif(p_payload->>'provider_phone',''),total_cost=round(v_total,2),accommodation_days=nullif(p_payload->>'accommodation_days','')::integer,clinical_notes=nullif(p_payload->>'clinical_notes',''),approval_notes=nullif(p_payload->>'approval_notes',''),custom_diagnoses=coalesce(p_payload->'custom_diagnoses','[]'::jsonb),diagnosis_ids=coalesce(p_payload->'diagnosis_ids','[]'::jsonb),template_id=nullif(p_payload->>'template_id','')::uuid,dedup_fingerprint=v_fp,duplicate_checked_at=now() where id=p_preauth_id returning * into v_row;
  delete from public.preauth_items where preauth_id=p_preauth_id;
  for v_item in select value from jsonb_array_elements(p_items) loop
    v_qty := (v_item->>'quantity')::numeric; v_unit := (v_item->>'unit_price')::numeric;
    insert into public.preauth_items(preauth_id,description,quantity,unit_price,amount) values(p_preauth_id,trim(v_item->>'description'),v_qty::integer,v_unit,round(v_qty*v_unit,2));
  end loop;
  return v_row;
end;
$$;


--
-- Name: user_has_facility_access(uuid); Type: FUNCTION; Schema: security_internal; Owner: -
--

CREATE FUNCTION security_internal.user_has_facility_access(p_facility_id uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
    SELECT
      p_facility_id IS NOT NULL
      AND (
        security_internal.current_user_has_any_role(
          ARRAY['superuser','admin']::public.app_role[]
        )
        OR EXISTS (
          SELECT 1
          FROM public.facility_memberships fm
          WHERE fm.facility_id = p_facility_id
            AND fm.user_id = (SELECT auth.uid())
            AND fm.status = 'active'
        )
      );
  $$;


--
-- Name: FUNCTION user_has_facility_access(p_facility_id uuid); Type: COMMENT; Schema: security_internal; Owner: -
--

COMMENT ON FUNCTION security_internal.user_has_facility_access(p_facility_id uuid) IS 'Facility access helper: superuser/admin roles bypass facility membership; ordinary users require active membership.';


--
-- Name: allow_any_operation(text[]); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.allow_any_operation(expected_operations text[]) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  WITH current_operation AS (
    SELECT storage.operation() AS raw_operation
  ),
  normalized AS (
    SELECT CASE
      WHEN raw_operation LIKE 'storage.%' THEN substr(raw_operation, 9)
      ELSE raw_operation
    END AS current_operation
    FROM current_operation
  )
  SELECT EXISTS (
    SELECT 1
    FROM normalized n
    CROSS JOIN LATERAL unnest(expected_operations) AS expected_operation
    WHERE expected_operation IS NOT NULL
      AND expected_operation <> ''
      AND n.current_operation = CASE
        WHEN expected_operation LIKE 'storage.%' THEN substr(expected_operation, 9)
        ELSE expected_operation
      END
  );
$$;


--
-- Name: allow_only_operation(text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.allow_only_operation(expected_operation text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  WITH current_operation AS (
    SELECT storage.operation() AS raw_operation
  ),
  normalized AS (
    SELECT
      CASE
        WHEN raw_operation LIKE 'storage.%' THEN substr(raw_operation, 9)
        ELSE raw_operation
      END AS current_operation,
      CASE
        WHEN expected_operation LIKE 'storage.%' THEN substr(expected_operation, 9)
        ELSE expected_operation
      END AS requested_operation
    FROM current_operation
  )
  SELECT CASE
    WHEN requested_operation IS NULL OR requested_operation = '' THEN FALSE
    ELSE COALESCE(current_operation = requested_operation, FALSE)
  END
  FROM normalized;
$$;


--
-- Name: can_insert_object(text, text, uuid, jsonb); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.can_insert_object(bucketid text, name text, owner uuid, metadata jsonb) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  INSERT INTO "storage"."objects" ("bucket_id", "name", "owner", "metadata") VALUES (bucketid, name, owner, metadata);
  -- hack to rollback the successful insert
  RAISE sqlstate 'PT200' using
  message = 'ROLLBACK',
  detail = 'rollback successful insert';
END
$$;


--
-- Name: delete_lifecycle_objects(uuid[]); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.delete_lifecycle_objects(object_ids uuid[]) RETURNS TABLE(id uuid, is_delete_marker boolean, metadata jsonb)
    LANGUAGE plpgsql
    AS $$
DECLARE
    object_id uuid;
    deleted_row storage.objects%ROWTYPE;
    deleted_ids uuid[];
    deleted_markers boolean[];
    deleted_metadata jsonb[];
    bulk_deleted boolean := false;
BEGIN
    -- Surface pre-existing deferred violations instead of treating them as blocked rows.
    SET CONSTRAINTS ALL IMMEDIATE;
    PERFORM set_config('storage.allow_delete_query', 'true', true);

    -- One subxact keeps the subxid cache from overflowing; rows return only once it commits.
    BEGIN
        WITH deleted AS (
            DELETE FROM storage.objects AS object_row
              WHERE object_row.id = ANY(object_ids) AND object_row.archived_at IS NOT NULL
              RETURNING object_row.id, object_row.is_delete_marker, object_row.metadata
        )
        SELECT array_agg(deleted.id), array_agg(deleted.is_delete_marker), array_agg(deleted.metadata)
          INTO deleted_ids, deleted_markers, deleted_metadata
          FROM deleted;
        bulk_deleted := true;
    EXCEPTION
        WHEN OTHERS THEN
            -- User triggers may use insufficient_privilege to block a row.
            IF SQLSTATE <> '42501' AND left(SQLSTATE, 2) IN ('08', '40', '42', '53', '55', '57', '58', 'XX') THEN
                RAISE;
            END IF;
    END;
    IF bulk_deleted THEN
        RETURN QUERY SELECT * FROM unnest(deleted_ids, deleted_markers, deleted_metadata);
        RETURN;
    END IF;

    FOREACH object_id IN ARRAY object_ids LOOP
        BEGIN
            DELETE FROM storage.objects AS object_row
              WHERE object_row.id = object_id AND object_row.archived_at IS NOT NULL
              RETURNING object_row.* INTO deleted_row;
            IF FOUND THEN
                id := deleted_row.id;
                is_delete_marker := deleted_row.is_delete_marker;
                metadata := deleted_row.metadata;
                RETURN NEXT;
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLSTATE <> '42501' AND left(SQLSTATE, 2) IN ('08', '40', '42', '53', '55', '57', '58', 'XX') THEN
                    RAISE;
                END IF;
        END;
    END LOOP;
END;
$$;


--
-- Name: enforce_bucket_lifecycle_service_role(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.enforce_bucket_lifecycle_service_role() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog'
    AS $$
BEGIN
  IF current_user::text IS DISTINCT FROM TG_ARGV[0] THEN
    -- Keep this check AFTER caller RLS accepts the proposed row. The API
    -- recognizes this exact signal after rolling back its permission probe.
    RAISE EXCEPTION 'bucket control columns may only be changed by the configured storage service role'
      USING ERRCODE = 'PST01',
            SCHEMA = TG_TABLE_SCHEMA,
            TABLE = TG_TABLE_NAME,
            CONSTRAINT = TG_NAME;
  END IF;

  RETURN NULL;
END;
$$;


--
-- Name: enforce_bucket_name_length(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.enforce_bucket_name_length() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
    if length(new.name) > 100 then
        raise exception 'bucket name "%" is too long (% characters). Max is 100.', new.name, length(new.name);
    end if;
    return new;
end;
$$;


--
-- Name: enforce_versioning_status_transition(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.enforce_versioning_status_transition() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.versioning_status = OLD.versioning_status THEN
        RETURN NEW;
    END IF;

    IF NEW.versioning_status = 'DISABLED' OR
       (OLD.versioning_status = 'DISABLED' AND NEW.versioning_status = 'SUSPENDED') THEN
        RAISE EXCEPTION 'Cannot transition bucket versioning status from % to %',
            OLD.versioning_status, NEW.versioning_status;
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: extension(text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.extension(name text) RETURNS text
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $$
    SELECT reverse(split_part(reverse((string_to_array(name, '/'))[array_length(string_to_array(name, '/'), 1)]), '.', 1))
$$;


--
-- Name: filename(text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.filename(name text) RETURNS text
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $$
    SELECT (string_to_array(name, '/'))[array_length(string_to_array(name, '/'), 1)]
$$;


--
-- Name: foldername(text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.foldername(name text) RETURNS text[]
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $$
    SELECT (string_to_array(name, '/'))[1 : array_length(string_to_array(name, '/'), 1) - 1]
$$;


--
-- Name: get_common_prefix(text, text, text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.get_common_prefix(p_key text, p_prefix text, p_delimiter text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
SELECT CASE
    WHEN p_delimiter <> ''
         AND position(p_delimiter IN substring(p_key FROM length(p_prefix) + 1)) > 0
    THEN left(
        p_key,
        length(p_prefix)
            + position(p_delimiter IN substring(p_key FROM length(p_prefix) + 1))
            + length(p_delimiter) - 1
    )
    ELSE NULL
END;
$$;


--
-- Name: get_size_by_bucket(text, text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.get_size_by_bucket(noncurrent_versions text DEFAULT 'include'::text, delete_markers text DEFAULT 'include'::text) RETURNS TABLE(size bigint, bucket_id text)
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN
    -- COALESCE first: NULL NOT IN (...) evaluates to NULL (not TRUE), so a
    -- bare NOT IN check silently leaves an explicit NULL argument unreset.
    noncurrent_versions := COALESCE(noncurrent_versions, 'include');
    delete_markers := COALESCE(delete_markers, 'include');
    IF noncurrent_versions NOT IN ('exclude', 'only', 'include') THEN
        noncurrent_versions := 'include';
    END IF;
    IF delete_markers NOT IN ('exclude', 'only', 'include') THEN
        delete_markers := 'include';
    END IF;

    return query
        select sum((metadata->>'size')::bigint)::bigint as size, obj.bucket_id
        from "storage".objects as obj
        where (noncurrent_versions != 'exclude' OR obj.archived_at IS NULL)
          and (noncurrent_versions != 'only' OR obj.archived_at IS NOT NULL)
          and (delete_markers != 'exclude' OR NOT obj.is_delete_marker)
          and (delete_markers != 'only' OR obj.is_delete_marker)
        group by obj.bucket_id;
END
$$;


--
-- Name: list_multipart_uploads_with_delimiter(text, text, text, integer, text, text, text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.list_multipart_uploads_with_delimiter(bucket_id text, prefix_param text, delimiter_param text, max_keys integer DEFAULT 100, next_key_token text DEFAULT ''::text, next_upload_token text DEFAULT ''::text, raw_prefix_param text DEFAULT NULL::text) RETURNS TABLE(key text, id text, created_at timestamp with time zone)
    LANGUAGE sql STABLE
    AS $_$
WITH candidates AS (
    SELECT
        upload.key AS object_key,
        CASE
            WHEN position($3 IN substring(upload.key FROM length(coalesce($7, $2)) + 1)) > 0
            THEN left(
                upload.key,
                length(coalesce($7, $2))
                    + position($3 IN substring(upload.key FROM length(coalesce($7, $2)) + 1))
                    + length($3) - 1
            )
            ELSE upload.key
        END AS result_key,
        upload.id,
        upload.created_at,
        position($3 IN substring(upload.key FROM length(coalesce($7, $2)) + 1)) > 0 AS is_common_prefix
    FROM storage.s3_multipart_uploads AS upload
    WHERE upload.bucket_id = $1
      AND upload.key COLLATE "C" LIKE $2 || '%'
), filtered AS (
    SELECT candidate.*
    FROM candidates AS candidate
    WHERE $5 = ''
       OR candidate.result_key COLLATE "C" > $5
       OR (
           candidate.result_key COLLATE "C" = $5
           AND NOT candidate.is_common_prefix
           AND $6 <> ''
           -- A completed or aborted marker repeats the remaining same-key uploads.
           AND COALESCE(
               (candidate.created_at, candidate.id COLLATE "C") > (
                   SELECT marker.created_at, marker.id COLLATE "C"
                   FROM storage.s3_multipart_uploads AS marker
                   WHERE marker.bucket_id = $1
                     AND marker.key COLLATE "C" = $5
                     AND marker.id = $6
               ),
               TRUE
           )
       )
), ranked AS (
    SELECT
        filtered.*,
        row_number() OVER (
            PARTITION BY filtered.result_key COLLATE "C"
            ORDER BY filtered.created_at, filtered.id COLLATE "C"
        ) AS prefix_rank
    FROM filtered
)
SELECT ranked.result_key, ranked.id, ranked.created_at
FROM ranked
WHERE NOT ranked.is_common_prefix OR ranked.prefix_rank = 1
ORDER BY ranked.result_key COLLATE "C", ranked.created_at, ranked.id COLLATE "C"
LIMIT $4;
$_$;


--
-- Name: list_objects_with_delimiter(text, text, text, integer, text, text, text, text, text, timestamp with time zone, text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.list_objects_with_delimiter(_bucket_id text, prefix_param text, delimiter_param text, max_keys integer DEFAULT 100, start_after text DEFAULT ''::text, next_token text DEFAULT ''::text, sort_order text DEFAULT 'asc'::text, noncurrent_versions text DEFAULT 'exclude'::text, delete_markers text DEFAULT 'exclude'::text, next_token_archived_at timestamp with time zone DEFAULT NULL::timestamp with time zone, next_token_version text DEFAULT ''::text) RETURNS TABLE(name text, id uuid, metadata jsonb, updated_at timestamp with time zone, created_at timestamp with time zone, last_accessed_at timestamp with time zone, version text, archived_at timestamp with time zone, is_delete_marker boolean, is_versioned boolean)
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
    v_peek_name TEXT;
    v_current RECORD;
    v_common_prefix TEXT;

    -- Configuration
    v_is_asc BOOLEAN;
    v_prefix TEXT;
    v_start TEXT;
    v_start_relative TEXT;
    v_upper_bound TEXT;
    v_file_batch_size INT;
    v_version_filter TEXT;

    -- true when noncurrent_versions can return >1 row per name; keeps them
    -- ordered most-recent-first and lets pagination resume mid-key
    v_multi_row BOOLEAN;
    v_name_order TEXT;
    v_exact_range_predicate TEXT;
    v_strict_range_predicate TEXT;
    v_inclusive_range_predicate TEXT;

    -- Seek state for the current name. archived_at is normalized to JavaScript's
    -- millisecond precision and version breaks ties within the same millisecond.
    -- Current rows use 'infinity'; NULL means no tiebreak has been established.
    v_next_seek TEXT;
    v_next_seek_at TIMESTAMPTZ;
    v_next_seek_version TEXT;
    v_next_seek_strict BOOLEAN := false;
    v_cursor_is_folder BOOLEAN;
    v_count INT := 0;
    v_previous_seek TEXT;
    v_previous_seek_at TIMESTAMPTZ;
    v_previous_seek_version TEXT;
    v_previous_count INT;

    -- Dynamic SQL for batch query only
    v_batch_query TEXT;
    v_batch_query_strict TEXT;
    v_delete_marker_peek_query TEXT;
    v_delete_marker_peek_query_strict TEXT;

BEGIN
    -- ========================================================================
    -- INITIALIZATION
    -- ========================================================================
    v_is_asc := lower(coalesce(sort_order, 'asc')) = 'asc';
    v_prefix := coalesce(prefix_param, '');
    v_start := CASE WHEN coalesce(next_token, '') <> '' THEN next_token ELSE coalesce(start_after, '') END;
    v_file_batch_size := LEAST(GREATEST(max_keys * 2, 100), 1000);
    v_next_seek_at := NULL;
    v_next_seek_version := '';

    -- COALESCE first: NULL NOT IN (...) evaluates to NULL (not TRUE), so a
    -- bare NOT IN check silently leaves an explicit NULL argument unreset.
    noncurrent_versions := COALESCE(noncurrent_versions, 'exclude');
    delete_markers := COALESCE(delete_markers, 'exclude');
    IF noncurrent_versions NOT IN ('exclude', 'only', 'include') THEN
        noncurrent_versions := 'exclude';
    END IF;
    IF delete_markers NOT IN ('exclude', 'only', 'include') THEN
        delete_markers := 'exclude';
    END IF;

    v_multi_row := noncurrent_versions IN ('only', 'include');
    v_name_order := CASE WHEN v_is_asc THEN 'ASC' ELSE 'DESC' END;

    v_version_filter := '';
    IF noncurrent_versions = 'exclude' THEN
        v_version_filter := v_version_filter || ' AND o.archived_at IS NULL';
    ELSIF noncurrent_versions = 'only' THEN
        v_version_filter := v_version_filter || ' AND o.archived_at IS NOT NULL';
    END IF;
    IF delete_markers = 'exclude' THEN
        v_version_filter := v_version_filter || ' AND NOT o.is_delete_marker';
    ELSIF delete_markers = 'only' THEN
        v_version_filter := v_version_filter || ' AND o.is_delete_marker';
    END IF;

    -- Calculate upper bound for prefix filtering (bytewise, using COLLATE "C")
    IF v_prefix = '' THEN
        v_upper_bound := NULL;
    ELSE
        v_upper_bound := left(v_prefix, -1) || chr(ascii(right(v_prefix, 1)) + 1);
    END IF;

    -- Keep caller-provided cursors inside the requested prefix range.
    IF v_start <> '' AND v_upper_bound IS NOT NULL THEN
        IF v_is_asc THEN
            IF v_start COLLATE "C" < v_prefix COLLATE "C" THEN
                v_start := '';
            ELSIF v_start COLLATE "C" >= v_upper_bound COLLATE "C" THEN
                RETURN;
            END IF;
        ELSE
            IF v_start COLLATE "C" < v_prefix COLLATE "C" THEN
                RETURN;
            ELSIF v_start COLLATE "C" >= v_upper_bound COLLATE "C" THEN
                v_start := '';
            END IF;
        END IF;
    END IF;

    v_start_relative := substring(v_start FROM length(v_prefix) + 1);

    -- Direction affects only the indexed name range and its ordering. Cursor
    -- state transitions and within-key version ordering stay shared.
    IF v_is_asc THEN
        v_exact_range_predicate := 'TRUE';
        v_strict_range_predicate := 'o.name COLLATE "C" > $2';
        v_inclusive_range_predicate := 'o.name COLLATE "C" >= $2';
        IF v_upper_bound IS NOT NULL THEN
            v_exact_range_predicate := 'o.name COLLATE "C" < $3';
            v_strict_range_predicate := v_strict_range_predicate || ' AND o.name COLLATE "C" < $3';
            v_inclusive_range_predicate := v_inclusive_range_predicate || ' AND o.name COLLATE "C" < $3';
        END IF;
    ELSE
        v_exact_range_predicate := 'TRUE';
        v_strict_range_predicate := 'o.name COLLATE "C" < $2';
        v_inclusive_range_predicate := 'o.name COLLATE "C" < $2';
        IF v_prefix <> '' THEN
            v_exact_range_predicate := 'o.name COLLATE "C" >= $3';
            v_strict_range_predicate := v_strict_range_predicate || ' AND o.name COLLATE "C" >= $3';
            v_inclusive_range_predicate := v_inclusive_range_predicate || ' AND o.name COLLATE "C" >= $3';
        END IF;
    END IF;

    -- Build batch query (dynamic SQL - called infrequently, amortized over many rows)
    -- The multi-row order matches the externally serialized cursor exactly:
    -- archived_at at millisecond precision, then version as the final tiebreak.
    --
    -- When v_multi_row, the seek is a keyset tuple comparison ("name > $2 OR
    -- (name = $2 AND tiebreak)") - Postgres won't split that OR into indexable
    -- form (confirmed even with fully literal values), so as one WHERE clause
    -- it forces a full bucket scan filtered row-by-row. Splitting it into two
    -- independently-indexable branches (exact name match with the tiebreak
    -- filter, vs. strictly-past names) combined with UNION ALL lets each
    -- branch keep name as a real index condition; the outer ORDER BY/LIMIT
    -- re-merges them into the same page the single query used to produce.
    IF v_multi_row THEN
        v_batch_query := format(
            $sql$
            SELECT *
            FROM (
                (
                    SELECT o.name, o.id, o.updated_at, o.created_at,
                           o.last_accessed_at, o.metadata, o.version,
                           o.archived_at, o.is_delete_marker, o.is_versioned
                    FROM storage.objects o
                    WHERE o.bucket_id = $1
                      AND o.name COLLATE "C" = $2
                      AND %s
                      AND NOT $7::boolean
                      AND (
                          $5::timestamptz IS NULL
                          OR COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) < $5
                          OR (
                              COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) = $5
                              AND COALESCE(o.version, '') > $6
                          )
                      )
                      %s
                    ORDER BY
                        COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) DESC,
                        COALESCE(o.version, '') ASC
                    LIMIT $4
                )
                UNION ALL
                (
                    SELECT o.name, o.id, o.updated_at, o.created_at,
                           o.last_accessed_at, o.metadata, o.version,
                           o.archived_at, o.is_delete_marker, o.is_versioned
                    FROM storage.objects o
                    WHERE o.bucket_id = $1
                      AND %s
                      %s
                    ORDER BY
                        o.name COLLATE "C" %s,
                        COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) DESC,
                        COALESCE(o.version, '') ASC
                    LIMIT $4
                )
            ) sub
            ORDER BY
                sub.name COLLATE "C" %s,
                COALESCE(date_trunc('milliseconds', sub.archived_at), 'infinity'::timestamptz) DESC,
                COALESCE(sub.version, '') ASC
            LIMIT $4
            $sql$,
            v_exact_range_predicate,
            v_version_filter,
            v_strict_range_predicate,
            v_version_filter,
            v_name_order,
            v_name_order
        );
    ELSE
        v_batch_query := format(
            $sql$
            SELECT o.name, o.id, o.updated_at, o.created_at,
                   o.last_accessed_at, o.metadata, o.version,
                   o.archived_at, o.is_delete_marker, o.is_versioned
            FROM storage.objects o
            WHERE o.bucket_id = $1
              AND %s
              %s
            ORDER BY o.name COLLATE "C" %s, o.archived_at DESC
            LIMIT $4
            $sql$,
            v_inclusive_range_predicate,
            v_version_filter,
            v_name_order
        );

        -- Strict counterpart of the query above: used once the single-row
        -- ASC batch advance (below) has left v_next_seek pointing at the
        -- last row already emitted, so an inclusive predicate would
        -- re-match it forever. Only single-row mode ever sets strict mode,
        -- so this variant is never needed when v_multi_row.
        v_batch_query_strict := format(
            $sql$
            SELECT o.name, o.id, o.updated_at, o.created_at,
                   o.last_accessed_at, o.metadata, o.version,
                   o.archived_at, o.is_delete_marker, o.is_versioned
            FROM storage.objects o
            WHERE o.bucket_id = $1
              AND %s
              %s
            ORDER BY o.name COLLATE "C" %s, o.archived_at DESC
            LIMIT $4
            $sql$,
            v_strict_range_predicate,
            v_version_filter,
            v_name_order
        );
    END IF;

    -- The static peek predicates cannot use the partial delete-marker index
    -- once PL/pgSQL switches to a generic plan because whether
    -- is_delete_marker is required remains parameter-dependent. Reuse the
    -- already-specialized batch query with a one-row limit for this sparse
    -- filter so the plan sees a literal `o.is_delete_marker` predicate.
    IF delete_markers = 'only' THEN
        v_delete_marker_peek_query :=
            'SELECT marker_page.name FROM (' || v_batch_query || ') marker_page LIMIT 1';
        IF NOT v_multi_row THEN
            v_delete_marker_peek_query_strict :=
                'SELECT marker_page.name FROM (' || v_batch_query_strict || ') marker_page LIMIT 1';
        END IF;
    END IF;

    -- ========================================================================
    -- SEEK INITIALIZATION: Determine starting position
    -- ========================================================================
    IF v_start = '' THEN
        IF v_is_asc THEN
            v_next_seek := v_prefix;
        ELSE
            -- DESC without cursor performs one specialized initial seek so
            -- partial current-version and delete-marker indexes remain available.
            EXECUTE format(
                'SELECT o.name FROM storage.objects o WHERE o.bucket_id = $1%s%s ORDER BY o.name COLLATE "C" DESC LIMIT 1',
                CASE WHEN v_upper_bound IS NOT NULL
                    THEN ' AND o.name COLLATE "C" >= $2 AND o.name COLLATE "C" < $3'
                    ELSE ''
                END,
                v_version_filter
            )
            INTO v_next_seek
            USING _bucket_id, v_prefix, v_upper_bound;

            IF v_next_seek IS NOT NULL THEN
                v_next_seek := v_next_seek || delimiter_param;
            ELSE
                RETURN;
            END IF;
        END IF;
    ELSE
        -- Folder continuation tokens retain their trailing delimiter. A
        -- delimiter-less startAfter is always a literal key boundary.
        v_cursor_is_folder := delimiter_param <> ''
            AND v_start_relative <> ''
            AND right(v_start_relative, length(delimiter_param)) = delimiter_param;

        IF v_cursor_is_folder THEN
            v_next_seek := CASE
                WHEN right(v_start, length(delimiter_param)) = delimiter_param
                    THEN v_start
                ELSE v_start || delimiter_param
            END;
            IF v_is_asc THEN
                v_next_seek := left(v_next_seek, -1)
                    || chr(ascii(right(v_next_seek, 1)) + 1);
            END IF;
            v_next_seek_strict := NOT v_is_asc;
        ELSE
            -- leaf object: when v_multi_row, stay on v_start with the
            -- caller-supplied tiebreak so a page boundary mid-key resumes
            -- that key's remaining rows instead of skipping them. Truncate
            -- to milliseconds like every other v_next_seek_at assignment -
            -- harmless today since object.ts's cursor always round-trips
            -- through JS Date first, but this shouldn't rely on that.
            IF v_multi_row THEN
                v_next_seek := v_start;
                v_next_seek_at := date_trunc('milliseconds', next_token_archived_at);
                v_next_seek_version := coalesce(next_token_version, '');
                v_next_seek_strict := coalesce(next_token, '') = '';
            ELSIF v_is_asc THEN
                v_next_seek := v_start;
                v_next_seek_strict := true;
            ELSE
                v_next_seek := v_start;
            END IF;
        END IF;
    END IF;

    -- ========================================================================
    -- MAIN LOOP: Hybrid peek-then-batch algorithm
    -- Uses STATIC SQL for peek (hot path) and DYNAMIC SQL for batch
    -- ========================================================================
    LOOP
        EXIT WHEN v_count >= max_keys;

        v_previous_seek := v_next_seek;
        v_previous_seek_at := v_next_seek_at;
        v_previous_seek_version := v_next_seek_version;
        v_previous_count := v_count;

        -- STEP 1: PEEK using STATIC SQL (plan cached, very fast)
        -- v_multi_row is branched here (rather than folded into the WHERE
        -- clause as a bound parameter) so each concrete query keeps an
        -- unconditional seek predicate - once PL/pgSQL switches to its
        -- cached generic plan (after 5 calls), a parameter-gated
        -- "(NOT v_multi_row AND name >= $x) OR (v_multi_row AND ...)"
        -- predicate stops the planner from using name as an index
        -- condition at all, degrading every subsequent peek to a full
        -- index scan filtered row-by-row instead of a bounded range scan.
        -- v_multi_row's seek predicate is a keyset tuple comparison
        -- ("name > x OR (name = x AND tiebreak)") - Postgres does not
        -- split this OR into indexable form even with fully literal
        -- values, so it falls back to a full scan filtered row-by-row.
        -- Splitting it into two independently-indexable branches (exact
        -- name match with the tiebreak filter, vs. strictly-past name)
        -- combined with UNION ALL lets each branch keep name as a real
        -- index condition; the outer ORDER BY/LIMIT picks whichever of
        -- the (at most 2) rows sorts first.
        IF delete_markers = 'only' THEN
            EXECUTE CASE WHEN v_next_seek_strict AND NOT v_multi_row
                THEN v_delete_marker_peek_query_strict
                ELSE v_delete_marker_peek_query
            END
                INTO v_peek_name
                USING _bucket_id, v_next_seek,
                    CASE WHEN v_is_asc THEN COALESCE(v_upper_bound, v_prefix) ELSE v_prefix END,
                    1, v_next_seek_at, v_next_seek_version, v_next_seek_strict;
        ELSIF v_multi_row THEN
            IF v_is_asc THEN
                IF v_upper_bound IS NOT NULL THEN
                    SELECT sub.name INTO v_peek_name FROM (
                        (SELECT o.name FROM storage.objects o
                         WHERE o.bucket_id = _bucket_id AND o.name COLLATE "C" = v_next_seek
                           AND o.name COLLATE "C" < v_upper_bound
                           AND NOT v_next_seek_strict
                           AND (v_next_seek_at IS NULL
                                OR COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) < v_next_seek_at
                                OR (COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) = v_next_seek_at
                                    AND COALESCE(o.version, '') > v_next_seek_version))
                           AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                           AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                           AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                           AND (delete_markers != 'only' OR o.is_delete_marker)
                         ORDER BY COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) DESC, COALESCE(o.version, '') ASC LIMIT 1)
                        UNION ALL
                        (SELECT o.name FROM storage.objects o
                         WHERE o.bucket_id = _bucket_id AND o.name COLLATE "C" > v_next_seek AND o.name COLLATE "C" < v_upper_bound
                           AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                           AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                           AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                           AND (delete_markers != 'only' OR o.is_delete_marker)
                         ORDER BY o.name COLLATE "C" ASC LIMIT 1)
                    ) sub ORDER BY sub.name COLLATE "C" ASC LIMIT 1;
                ELSE
                    SELECT sub.name INTO v_peek_name FROM (
                        (SELECT o.name FROM storage.objects o
                         WHERE o.bucket_id = _bucket_id AND o.name COLLATE "C" = v_next_seek
                           AND NOT v_next_seek_strict
                           AND (v_next_seek_at IS NULL
                                OR COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) < v_next_seek_at
                                OR (COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) = v_next_seek_at
                                    AND COALESCE(o.version, '') > v_next_seek_version))
                           AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                           AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                           AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                           AND (delete_markers != 'only' OR o.is_delete_marker)
                         ORDER BY COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) DESC, COALESCE(o.version, '') ASC LIMIT 1)
                        UNION ALL
                        (SELECT o.name FROM storage.objects o
                         WHERE o.bucket_id = _bucket_id AND o.name COLLATE "C" > v_next_seek
                           AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                           AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                           AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                           AND (delete_markers != 'only' OR o.is_delete_marker)
                         ORDER BY o.name COLLATE "C" ASC LIMIT 1)
                    ) sub ORDER BY sub.name COLLATE "C" ASC LIMIT 1;
                END IF;
            ELSE
                IF v_upper_bound IS NOT NULL THEN
                    SELECT sub.name INTO v_peek_name FROM (
                        (SELECT o.name FROM storage.objects o
                         WHERE o.bucket_id = _bucket_id AND o.name COLLATE "C" = v_next_seek
                           AND o.name COLLATE "C" >= v_prefix
                           AND NOT v_next_seek_strict
                           AND (v_next_seek_at IS NULL
                                OR COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) < v_next_seek_at
                                OR (COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) = v_next_seek_at
                                    AND COALESCE(o.version, '') > v_next_seek_version))
                           AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                           AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                           AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                           AND (delete_markers != 'only' OR o.is_delete_marker)
                         ORDER BY COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) DESC, COALESCE(o.version, '') ASC LIMIT 1)
                        UNION ALL
                        (SELECT o.name FROM storage.objects o
                         WHERE o.bucket_id = _bucket_id AND o.name COLLATE "C" < v_next_seek AND o.name COLLATE "C" >= v_prefix
                           AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                           AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                           AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                           AND (delete_markers != 'only' OR o.is_delete_marker)
                         ORDER BY o.name COLLATE "C" DESC LIMIT 1)
                    ) sub ORDER BY sub.name COLLATE "C" DESC LIMIT 1;
                ELSE
                    SELECT sub.name INTO v_peek_name FROM (
                        (SELECT o.name FROM storage.objects o
                         WHERE o.bucket_id = _bucket_id AND o.name COLLATE "C" = v_next_seek
                           AND NOT v_next_seek_strict
                           AND (v_next_seek_at IS NULL
                                OR COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) < v_next_seek_at
                                OR (COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) = v_next_seek_at
                                    AND COALESCE(o.version, '') > v_next_seek_version))
                           AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                           AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                           AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                           AND (delete_markers != 'only' OR o.is_delete_marker)
                         ORDER BY COALESCE(date_trunc('milliseconds', o.archived_at), 'infinity'::timestamptz) DESC, COALESCE(o.version, '') ASC LIMIT 1)
                        UNION ALL
                        (SELECT o.name FROM storage.objects o
                         WHERE o.bucket_id = _bucket_id AND o.name COLLATE "C" < v_next_seek
                           AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                           AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                           AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                           AND (delete_markers != 'only' OR o.is_delete_marker)
                         ORDER BY o.name COLLATE "C" DESC LIMIT 1)
                    ) sub ORDER BY sub.name COLLATE "C" DESC LIMIT 1;
                END IF;
            END IF;
        ELSE
            -- Single-row mode is always noncurrent_versions='exclude'. Keep
            -- this predicate literal so generic plans use the current index.
            IF v_is_asc THEN
                IF v_next_seek_strict AND v_upper_bound IS NOT NULL THEN
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = _bucket_id
                      AND o.name COLLATE "C" > v_next_seek
                      AND o.name COLLATE "C" < v_upper_bound
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                      AND (delete_markers != 'only' OR o.is_delete_marker)
                    ORDER BY o.name COLLATE "C" ASC LIMIT 1;
                ELSIF v_next_seek_strict THEN
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = _bucket_id
                      AND o.name COLLATE "C" > v_next_seek
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                      AND (delete_markers != 'only' OR o.is_delete_marker)
                    ORDER BY o.name COLLATE "C" ASC LIMIT 1;
                ELSIF v_upper_bound IS NOT NULL THEN
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = _bucket_id
                      AND o.name COLLATE "C" >= v_next_seek
                      AND o.name COLLATE "C" < v_upper_bound
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                      AND (delete_markers != 'only' OR o.is_delete_marker)
                    ORDER BY o.name COLLATE "C" ASC LIMIT 1;
                ELSE
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = _bucket_id
                      AND o.name COLLATE "C" >= v_next_seek
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                      AND (delete_markers != 'only' OR o.is_delete_marker)
                    ORDER BY o.name COLLATE "C" ASC LIMIT 1;
                END IF;
            ELSE
                IF v_upper_bound IS NOT NULL THEN
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = _bucket_id
                      AND o.name COLLATE "C" < v_next_seek
                      AND o.name COLLATE "C" >= v_prefix
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                      AND (delete_markers != 'only' OR o.is_delete_marker)
                    ORDER BY o.name COLLATE "C" DESC LIMIT 1;
                ELSE
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = _bucket_id
                      AND o.name COLLATE "C" < v_next_seek
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                      AND (delete_markers != 'only' OR o.is_delete_marker)
                    ORDER BY o.name COLLATE "C" DESC LIMIT 1;
                END IF;
            END IF;
        END IF;

        EXIT WHEN v_peek_name IS NULL;

        -- STEP 2: Check if this is a FOLDER or FILE
        v_common_prefix := storage.get_common_prefix(v_peek_name, v_prefix, delimiter_param);

        IF v_common_prefix IS NOT NULL THEN
            -- FOLDER: Emit and skip to next folder (no heap access needed)
            name := v_common_prefix;
            id := NULL;
            updated_at := NULL;
            created_at := NULL;
            last_accessed_at := NULL;
            metadata := NULL;
            version := NULL;
            archived_at := NULL;
            is_delete_marker := NULL;
            is_versioned := NULL;
            RETURN NEXT;
            v_count := v_count + 1;

            -- Advance seek past the folder range
            IF v_is_asc THEN
                v_next_seek := left(v_common_prefix, -1)
                    || chr(ascii(right(v_common_prefix, 1)) + 1);
            ELSE
                v_next_seek := v_common_prefix;
            END IF;
            v_next_seek_at := NULL;
            v_next_seek_version := '';
            v_next_seek_strict := NOT v_is_asc;
        ELSE
            -- FILE: Batch fetch using DYNAMIC SQL (overhead amortized over many rows)
            -- For ASC: upper_bound is the exclusive upper limit (< condition)
            -- For DESC: prefix is the inclusive lower limit (>= condition)
            FOR v_current IN EXECUTE CASE WHEN v_next_seek_strict AND NOT v_multi_row THEN v_batch_query_strict ELSE v_batch_query END
                USING _bucket_id, v_next_seek,
                CASE WHEN v_is_asc THEN COALESCE(v_upper_bound, v_prefix) ELSE v_prefix END, v_file_batch_size, v_next_seek_at, v_next_seek_version,
                v_next_seek_strict
            LOOP
                v_common_prefix := storage.get_common_prefix(v_current.name, v_prefix, delimiter_param);

                IF v_common_prefix IS NOT NULL THEN
                    -- Hit a folder: exit batch, let peek handle it. Reset
                    -- strict mode too it may have been set by an earlier
                    -- row in this same batch (see the single-row ASC advance
                    -- below), and v_next_seek here is the folder-triggering
                    -- row's own name, which the next peek must find inclusively.
                    v_next_seek := CASE
                        WHEN v_is_asc THEN v_current.name
                        ELSE v_current.name || delimiter_param
                    END;
                    v_next_seek_at := NULL;
                    v_next_seek_version := '';
                    v_next_seek_strict := false;
                    EXIT;
                END IF;

                -- Emit file
                name := v_current.name;
                id := v_current.id;
                updated_at := v_current.updated_at;
                created_at := v_current.created_at;
                last_accessed_at := v_current.last_accessed_at;
                metadata := v_current.metadata;
                version := v_current.version;
                archived_at := v_current.archived_at;
                is_delete_marker := v_current.is_delete_marker;
                is_versioned := v_current.is_versioned;
                RETURN NEXT;
                v_count := v_count + 1;

                -- when v_multi_row, stay on this name and record its
                -- archived_at as the new tiebreak so remaining rows for the
                -- same key are picked up before moving to the next name
                IF v_multi_row THEN
                    v_next_seek := v_current.name;
                    v_next_seek_at := COALESCE(date_trunc('milliseconds', v_current.archived_at), 'infinity'::timestamptz);
                    v_next_seek_version := COALESCE(v_current.version, '');
                    v_next_seek_strict := false;
                ELSIF v_is_asc THEN
                    -- Appending the delimiter as a fake lexical successor
                    -- would skip a real key like `name || '!'` (or any
                    -- character sorting below the delimiter), which sorts
                    -- between `name` and `name || delimiter`. Track the real
                    -- name and mark the next comparison strict instead.
                    v_next_seek := v_current.name;
                    v_next_seek_strict := true;
                ELSE
                    v_next_seek := v_current.name;
                END IF;

                EXIT WHEN v_count >= max_keys;
            END LOOP;
        END IF;

        IF v_count = v_previous_count
           AND v_next_seek IS NOT DISTINCT FROM v_previous_seek
           AND v_next_seek_at IS NOT DISTINCT FROM v_previous_seek_at
           AND v_next_seek_version IS NOT DISTINCT FROM v_previous_seek_version THEN
            RAISE EXCEPTION 'storage.list_objects_with_delimiter made no progress at seek (%, %, %)',
                v_next_seek, v_next_seek_at, v_next_seek_version;
        END IF;
    END LOOP;
END;
$_$;


--
-- Name: operation(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.operation() RETURNS text
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN
    RETURN current_setting('storage.operation', true);
END;
$$;


--
-- Name: protect_active_lifecycle_states(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.protect_active_lifecycle_states() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM storage.bucket_lifecycle_states
        WHERE bucket_id = OLD.id
          AND NOT (
              continuation IS NULL
              OR (continuation @> '{"continuationVersion": 1}' AND continuation #> '{batch,inFlight}' IS NULL)
          )
    ) THEN
        RAISE EXCEPTION 'update or delete on table "buckets" violates foreign key constraint "bucket_lifecycle_states_bucket_id_fkey" on table "bucket_lifecycle_states"'
            USING ERRCODE = 'foreign_key_violation',
                  DETAIL = format('Key (id)=(%s) is still referenced from table "bucket_lifecycle_states".', OLD.id),
                  SCHEMA = 'storage',
                  TABLE = 'bucket_lifecycle_states',
                  CONSTRAINT = 'bucket_lifecycle_states_bucket_id_fkey';
    END IF;
    RETURN OLD;
END;
$$;


--
-- Name: protect_bucket_control_columns(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.protect_bucket_control_columns() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'pg_catalog'
    AS $$
DECLARE
  configuration_changed boolean;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.lifecycle_configuration IS NOT NULL
       OR NEW.lifecycle_configuration_generation IS NOT NULL THEN
      IF NOT pg_has_role(current_user, TG_ARGV[0], 'MEMBER') THEN
        RAISE EXCEPTION 'only members of the configured storage service role may insert lifecycle policy state'
          USING ERRCODE = '42501',
                HINT = format(
                  'Insert with both lifecycle columns NULL and configure lifecycle through the Storage API afterward, or insert as a member of %I.',
                  TG_ARGV[0]
                );
      END IF;
    END IF;

    RETURN NEW;
  END IF;

  configuration_changed =
    OLD.lifecycle_configuration IS DISTINCT FROM NEW.lifecycle_configuration
    OR OLD.lifecycle_configuration_generation IS DISTINCT FROM NEW.lifecycle_configuration_generation;

  IF NOT configuration_changed THEN
    RETURN NEW;
  END IF;

  IF NEW.type IS DISTINCT FROM 'STANDARD' THEN
    RAISE EXCEPTION 'bucket versioning and lifecycle controls require a Standard bucket'
      USING ERRCODE = '0A000';
  END IF;

  IF NEW.lifecycle_configuration IS NULL
     AND NEW.lifecycle_configuration_generation IS NULL THEN
    RETURN NEW;
  END IF;

  IF NEW.lifecycle_configuration IS NULL
     OR NEW.lifecycle_configuration_generation IS NULL
     OR OLD.lifecycle_configuration IS NOT DISTINCT FROM NEW.lifecycle_configuration
     OR OLD.lifecycle_configuration_generation IS NOT DISTINCT FROM NEW.lifecycle_configuration_generation THEN
    RAISE EXCEPTION 'a changed lifecycle policy requires a new non-null generation'
      USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END;
$$;


--
-- Name: protect_delete(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.protect_delete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- Check if storage.allow_delete_query is set to 'true'
    IF COALESCE(current_setting('storage.allow_delete_query', true), 'false') != 'true' THEN
        RAISE EXCEPTION 'Direct deletion from storage tables is not allowed. Use the Storage API instead.'
            USING HINT = 'This prevents accidental data loss from orphaned objects.',
                  ERRCODE = '42501';
    END IF;
    RETURN NULL;
END;
$$;


--
-- Name: reconcile_lifecycle_state(text, boolean); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.reconcile_lifecycle_state(target_bucket_id text, policy_changed boolean) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
DECLARE
    bucket storage.buckets%ROWTYPE;
    active boolean;
    idle boolean;
    state_generation uuid;
BEGIN
    SELECT * INTO bucket FROM storage.buckets WHERE id = target_bucket_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RETURN;
    END IF;

    SELECT continuation IS NULL OR (
               continuation @> '{"continuationVersion": 1}'
               AND continuation #> '{batch,inFlight}' IS NULL
           ), generation
    INTO idle, state_generation
    FROM storage.bucket_lifecycle_states
    WHERE bucket_id = target_bucket_id
    FOR UPDATE;

    IF bucket.lifecycle_configuration IS NULL THEN
        DELETE FROM storage.bucket_lifecycle_states
        WHERE bucket_id = target_bucket_id
          AND idle IS TRUE;

        UPDATE storage.bucket_lifecycle_states
        SET next_run_at = clock_timestamp(), updated_at = clock_timestamp()
        WHERE bucket_id = target_bucket_id
          AND idle IS NOT TRUE;
        RETURN;
    END IF;

    active := bucket.versioning_status <> 'DISABLED'
        AND bucket.lifecycle_configuration @> '{"rules":[{"status":"Enabled"}]}'::jsonb;

    -- The state row records the generation it was reconciled with so callers need not detect
    -- policy changes. Rows without a recorded generation keep their work.
    policy_changed := policy_changed OR (
        state_generation IS NOT NULL AND state_generation <> bucket.lifecycle_configuration_generation
    );

    INSERT INTO storage.bucket_lifecycle_states AS state (bucket_id, generation, next_run_at)
    VALUES (bucket.id, bucket.lifecycle_configuration_generation, CASE WHEN active THEN clock_timestamp() END)
    ON CONFLICT (bucket_id) DO UPDATE
    SET next_run_at = CASE
            WHEN policy_changed THEN
                CASE WHEN active OR idle IS NOT TRUE THEN clock_timestamp() END
            ELSE EXCLUDED.next_run_at
        END,
        generation = EXCLUDED.generation,
        claim_id = CASE WHEN policy_changed AND idle IS TRUE
                        THEN NULL ELSE state.claim_id END,
        claim_until = CASE WHEN policy_changed AND idle IS TRUE
                           THEN NULL ELSE state.claim_until END,
        continuation = CASE WHEN policy_changed AND idle IS TRUE
                            THEN NULL ELSE state.continuation END,
        failure_count = CASE WHEN policy_changed AND idle IS TRUE
                             THEN 0 ELSE state.failure_count END,
        last_error = CASE WHEN policy_changed AND idle IS TRUE
                          THEN NULL ELSE state.last_error END,
        updated_at = clock_timestamp()
    WHERE policy_changed OR (state.next_run_at IS NULL AND EXCLUDED.next_run_at IS NOT NULL);
END;
$$;


--
-- Name: search(text, text, integer, integer, integer, text, text, text, text, text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.search(prefix text, bucketname text, limits integer DEFAULT 100, levels integer DEFAULT 1, offsets integer DEFAULT 0, search text DEFAULT ''::text, sortcolumn text DEFAULT 'name'::text, sortorder text DEFAULT 'asc'::text, noncurrent_versions text DEFAULT 'exclude'::text, delete_markers text DEFAULT 'exclude'::text) RETURNS TABLE(name text, id uuid, updated_at timestamp with time zone, created_at timestamp with time zone, last_accessed_at timestamp with time zone, metadata jsonb, version text, archived_at timestamp with time zone, is_delete_marker boolean, is_versioned boolean)
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
    v_peek_name TEXT;
    v_current RECORD;
    v_common_prefix TEXT;
    v_delimiter CONSTANT TEXT := '/';

    -- Configuration
    v_limit INT;
    v_prefix TEXT;
    v_prefix_lower TEXT;
    v_prefix_len INT;
    v_prefix_start INT;
    v_combined_levels INT;
    v_is_asc BOOLEAN;
    v_order_by TEXT;
    v_sort_order TEXT;
    v_upper_bound TEXT;
    v_file_batch_size INT;
    v_version_filter TEXT;
    v_multi_row BOOLEAN;

    -- Dynamic SQL for batch query only
    v_batch_query TEXT;
    v_delete_marker_peek_query TEXT;
    v_delete_marker_peek_query_strict TEXT;

    -- Seek state
    v_next_seek TEXT;
    v_next_seek_at TIMESTAMPTZ;
    v_next_seek_version TEXT;
    v_next_seek_strict BOOLEAN := false;
    v_count INT := 0;
    v_skipped INT := 0;
    v_previous_seek TEXT;
    v_previous_seek_at TIMESTAMPTZ;
    v_previous_seek_version TEXT;
    v_previous_count INT;
    v_previous_skipped INT;
BEGIN
    -- ========================================================================
    -- INITIALIZATION
    -- ========================================================================
    v_limit := LEAST(coalesce(limits, 100), 1500);
    v_prefix := coalesce(prefix, '') || coalesce(search, '');
    v_prefix_lower := lower(v_prefix);
    v_prefix_len := length(coalesce(prefix, ''));
    v_prefix_start := coalesce(array_length(string_to_array(coalesce(prefix, ''), v_delimiter), 1), 1);
    v_combined_levels := coalesce(array_length(string_to_array(v_prefix, v_delimiter), 1), 1);
    v_is_asc := lower(coalesce(sortorder, 'asc')) = 'asc';
    v_file_batch_size := LEAST(GREATEST(v_limit * 2, 100), 1000);
    v_next_seek_at := NULL;
    v_next_seek_version := '';

    -- COALESCE first: NULL NOT IN (...) evaluates to NULL (not TRUE), so a
    -- bare NOT IN check silently leaves an explicit NULL argument unreset.
    noncurrent_versions := COALESCE(noncurrent_versions, 'exclude');
    delete_markers := COALESCE(delete_markers, 'exclude');
    IF noncurrent_versions NOT IN ('exclude', 'only', 'include') THEN
        noncurrent_versions := 'exclude';
    END IF;
    IF delete_markers NOT IN ('exclude', 'only', 'include') THEN
        delete_markers := 'exclude';
    END IF;

    v_multi_row := noncurrent_versions IN ('only', 'include');

    v_version_filter := '';
    IF noncurrent_versions = 'exclude' THEN
        v_version_filter := v_version_filter || ' AND o.archived_at IS NULL';
    ELSIF noncurrent_versions = 'only' THEN
        v_version_filter := v_version_filter || ' AND o.archived_at IS NOT NULL';
    END IF;
    IF delete_markers = 'exclude' THEN
        v_version_filter := v_version_filter || ' AND NOT o.is_delete_marker';
    ELSIF delete_markers = 'only' THEN
        v_version_filter := v_version_filter || ' AND o.is_delete_marker';
    END IF;

    -- Validate sort column
    CASE lower(coalesce(sortcolumn, 'name'))
        WHEN 'name' THEN v_order_by := 'name';
        WHEN 'updated_at' THEN v_order_by := 'updated_at';
        WHEN 'created_at' THEN v_order_by := 'created_at';
        WHEN 'last_accessed_at' THEN v_order_by := 'last_accessed_at';
        ELSE v_order_by := 'name';
    END CASE;

    v_sort_order := CASE WHEN v_is_asc THEN 'asc' ELSE 'desc' END;

    -- ========================================================================
    -- NON-NAME SORTING: Use path_tokens approach
    -- ========================================================================
    IF v_order_by != 'name' THEN
        RETURN QUERY EXECUTE format(
            $sql$
            WITH folders AS (
                SELECT array_to_string(path_tokens[$1:$2], '/') AS folder
                FROM storage.objects
                WHERE objects.name ILIKE $3 || '%%'
                  AND bucket_id = $4
                  AND array_length(objects.path_tokens, 1) <> $2
                  AND ($7 != 'exclude' OR objects.archived_at IS NULL)
                  AND ($7 != 'only' OR objects.archived_at IS NOT NULL)
                  AND ($8 != 'exclude' OR NOT objects.is_delete_marker)
                  AND ($8 != 'only' OR objects.is_delete_marker)
                GROUP BY folder
                ORDER BY folder %s
            )
            (SELECT folder AS "name",
                   NULL::uuid AS id,
                   NULL::timestamptz AS updated_at,
                   NULL::timestamptz AS created_at,
                   NULL::timestamptz AS last_accessed_at,
                   NULL::jsonb AS metadata,
                   NULL::text AS version,
                   NULL::timestamptz AS archived_at,
                   NULL::boolean AS is_delete_marker,
                   NULL::boolean AS is_versioned FROM folders)
            UNION ALL
            (SELECT array_to_string(path_tokens[$1:$2], '/') AS "name",
                   id, updated_at, created_at, last_accessed_at, metadata,
                   version, archived_at, is_delete_marker, is_versioned
             FROM storage.objects
             WHERE objects.name ILIKE $3 || '%%'
               AND bucket_id = $4
               AND array_length(objects.path_tokens, 1) = $2
               AND ($7 != 'exclude' OR objects.archived_at IS NULL)
               AND ($7 != 'only' OR objects.archived_at IS NOT NULL)
               AND ($8 != 'exclude' OR NOT objects.is_delete_marker)
               AND ($8 != 'only' OR objects.is_delete_marker)
             -- name, then version, as tiebreaks so two versions of the same
             -- key tying on the sort column still sort deterministically
             ORDER BY %I %s, name COLLATE "C" %s, COALESCE(version, '') %s)
            LIMIT $5 OFFSET $6
            $sql$, v_sort_order, v_order_by, v_sort_order, v_sort_order, v_sort_order
        ) USING v_prefix_start, v_combined_levels, v_prefix, bucketname, v_limit, offsets, noncurrent_versions, delete_markers;
        RETURN;
    END IF;

    -- ========================================================================
    -- NAME SORTING: Hybrid skip-scan with batch optimization
    -- ========================================================================

    -- Calculate upper bound for prefix filtering
    IF v_prefix_lower = '' THEN
        v_upper_bound := NULL;
    ELSIF right(v_prefix_lower, 1) = v_delimiter THEN
        v_upper_bound := left(v_prefix_lower, -1) || chr(ascii(v_delimiter) + 1);
    ELSE
        v_upper_bound := left(v_prefix_lower, -1) || chr(ascii(right(v_prefix_lower, 1)) + 1);
    END IF;

    -- Build a resume-safe batch query. The exact-name branch returns remaining
    -- versions after the current (archived_at, version) boundary; the strict
    -- name branch returns subsequent keys. UNION ALL keeps both predicates
    -- independently indexable.
    IF v_is_asc THEN
        IF v_upper_bound IS NOT NULL THEN
            v_batch_query := 'SELECT * FROM (' ||
                '(SELECT o.name, o.id, o.updated_at, o.created_at, o.last_accessed_at, o.metadata, o.version, o.archived_at, o.is_delete_marker, o.is_versioned FROM storage.objects o ' ||
                'WHERE o.bucket_id = $1 AND lower(o.name) COLLATE "C" = $2 AND ($5::timestamptz IS NULL OR COALESCE(o.archived_at, ''infinity''::timestamptz) < $5 OR (COALESCE(o.archived_at, ''infinity''::timestamptz) = $5 AND COALESCE(o.version, '''') > $6))' ||
                v_version_filter || ' ORDER BY COALESCE(o.archived_at, ''infinity''::timestamptz) DESC, COALESCE(o.version, '''') ASC LIMIT $4) UNION ALL ' ||
                '(SELECT o.name, o.id, o.updated_at, o.created_at, o.last_accessed_at, o.metadata, o.version, o.archived_at, o.is_delete_marker, o.is_versioned FROM storage.objects o ' ||
                'WHERE o.bucket_id = $1 AND lower(o.name) COLLATE "C" > $2 AND lower(o.name) COLLATE "C" < $3' || v_version_filter ||
                ' ORDER BY lower(o.name) COLLATE "C" ASC, COALESCE(o.archived_at, ''infinity''::timestamptz) DESC, COALESCE(o.version, '''') ASC LIMIT $4)' ||
                ') sub ORDER BY lower(sub.name) COLLATE "C" ASC, COALESCE(sub.archived_at, ''infinity''::timestamptz) DESC, COALESCE(sub.version, '''') ASC LIMIT $4';
        ELSE
            v_batch_query := 'SELECT * FROM (' ||
                '(SELECT o.name, o.id, o.updated_at, o.created_at, o.last_accessed_at, o.metadata, o.version, o.archived_at, o.is_delete_marker, o.is_versioned FROM storage.objects o ' ||
                'WHERE o.bucket_id = $1 AND lower(o.name) COLLATE "C" = $2 AND ($5::timestamptz IS NULL OR COALESCE(o.archived_at, ''infinity''::timestamptz) < $5 OR (COALESCE(o.archived_at, ''infinity''::timestamptz) = $5 AND COALESCE(o.version, '''') > $6))' ||
                v_version_filter || ' ORDER BY COALESCE(o.archived_at, ''infinity''::timestamptz) DESC, COALESCE(o.version, '''') ASC LIMIT $4) UNION ALL ' ||
                '(SELECT o.name, o.id, o.updated_at, o.created_at, o.last_accessed_at, o.metadata, o.version, o.archived_at, o.is_delete_marker, o.is_versioned FROM storage.objects o ' ||
                'WHERE o.bucket_id = $1 AND lower(o.name) COLLATE "C" > $2' || v_version_filter ||
                ' ORDER BY lower(o.name) COLLATE "C" ASC, COALESCE(o.archived_at, ''infinity''::timestamptz) DESC, COALESCE(o.version, '''') ASC LIMIT $4)' ||
                ') sub ORDER BY lower(sub.name) COLLATE "C" ASC, COALESCE(sub.archived_at, ''infinity''::timestamptz) DESC, COALESCE(sub.version, '''') ASC LIMIT $4';
        END IF;
    ELSE
        IF v_upper_bound IS NOT NULL THEN
            v_batch_query := 'SELECT * FROM (' ||
                '(SELECT o.name, o.id, o.updated_at, o.created_at, o.last_accessed_at, o.metadata, o.version, o.archived_at, o.is_delete_marker, o.is_versioned FROM storage.objects o ' ||
                'WHERE o.bucket_id = $1 AND lower(o.name) COLLATE "C" = $2 AND ($5::timestamptz IS NULL OR COALESCE(o.archived_at, ''infinity''::timestamptz) < $5 OR (COALESCE(o.archived_at, ''infinity''::timestamptz) = $5 AND COALESCE(o.version, '''') > $6))' ||
                v_version_filter || ' ORDER BY COALESCE(o.archived_at, ''infinity''::timestamptz) DESC, COALESCE(o.version, '''') ASC LIMIT $4) UNION ALL ' ||
                '(SELECT o.name, o.id, o.updated_at, o.created_at, o.last_accessed_at, o.metadata, o.version, o.archived_at, o.is_delete_marker, o.is_versioned FROM storage.objects o ' ||
                'WHERE o.bucket_id = $1 AND lower(o.name) COLLATE "C" < $2 AND lower(o.name) COLLATE "C" >= $3' || v_version_filter ||
                ' ORDER BY lower(o.name) COLLATE "C" DESC, COALESCE(o.archived_at, ''infinity''::timestamptz) DESC, COALESCE(o.version, '''') ASC LIMIT $4)' ||
                ') sub ORDER BY lower(sub.name) COLLATE "C" DESC, COALESCE(sub.archived_at, ''infinity''::timestamptz) DESC, COALESCE(sub.version, '''') ASC LIMIT $4';
        ELSE
            v_batch_query := 'SELECT * FROM (' ||
                '(SELECT o.name, o.id, o.updated_at, o.created_at, o.last_accessed_at, o.metadata, o.version, o.archived_at, o.is_delete_marker, o.is_versioned FROM storage.objects o ' ||
                'WHERE o.bucket_id = $1 AND lower(o.name) COLLATE "C" = $2 AND ($5::timestamptz IS NULL OR COALESCE(o.archived_at, ''infinity''::timestamptz) < $5 OR (COALESCE(o.archived_at, ''infinity''::timestamptz) = $5 AND COALESCE(o.version, '''') > $6))' ||
                v_version_filter || ' ORDER BY COALESCE(o.archived_at, ''infinity''::timestamptz) DESC, COALESCE(o.version, '''') ASC LIMIT $4) UNION ALL ' ||
                '(SELECT o.name, o.id, o.updated_at, o.created_at, o.last_accessed_at, o.metadata, o.version, o.archived_at, o.is_delete_marker, o.is_versioned FROM storage.objects o ' ||
                'WHERE o.bucket_id = $1 AND lower(o.name) COLLATE "C" < $2' || v_version_filter ||
                ' ORDER BY lower(o.name) COLLATE "C" DESC, COALESCE(o.archived_at, ''infinity''::timestamptz) DESC, COALESCE(o.version, '''') ASC LIMIT $4)' ||
                ') sub ORDER BY lower(sub.name) COLLATE "C" DESC, COALESCE(sub.archived_at, ''infinity''::timestamptz) DESC, COALESCE(sub.version, '''') ASC LIMIT $4';
        END IF;
    END IF;

    -- Keep the delete-marker predicate literal so the cached generic
    -- plan can use idx_objects_delete_markers during the main-loop peek.
    IF delete_markers = 'only' THEN
        IF v_multi_row THEN
            v_delete_marker_peek_query :=
                'SELECT marker_page.name FROM (' || v_batch_query || ') marker_page LIMIT 1';
        ELSIF v_is_asc THEN
            -- Two separate literal query strings, not one gated by a bound
            -- boolean: folding "$n AND op1 OR NOT $n AND op2" into a single
            -- query defeats the generic plan's ability to push either
            -- comparison into the index. Branching in PL/pgSQL control flow
            -- instead keeps each query's index condition intact.
            v_delete_marker_peek_query :=
                'SELECT o.name FROM storage.objects o WHERE o.bucket_id = $1 ' ||
                'AND lower(o.name) COLLATE "C" >= $2' ||
                CASE WHEN v_upper_bound IS NOT NULL
                    THEN ' AND lower(o.name) COLLATE "C" < $3'
                    ELSE ''
                END ||
                v_version_filter ||
                ' ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1';
            -- Strict variant: used once the single-row ASC batch advance
            -- (below) has left v_next_seek pointing at the last row already
            -- emitted, so a plain >= would re-match it forever.
            v_delete_marker_peek_query_strict :=
                'SELECT o.name FROM storage.objects o WHERE o.bucket_id = $1 ' ||
                'AND lower(o.name) COLLATE "C" > $2' ||
                CASE WHEN v_upper_bound IS NOT NULL
                    THEN ' AND lower(o.name) COLLATE "C" < $3'
                    ELSE ''
                END ||
                v_version_filter ||
                ' ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1';
        ELSE
            v_delete_marker_peek_query :=
                'SELECT o.name FROM storage.objects o WHERE o.bucket_id = $1 ' ||
                'AND lower(o.name) COLLATE "C" < $2' ||
                CASE WHEN v_upper_bound IS NOT NULL
                    THEN ' AND lower(o.name) COLLATE "C" >= $3'
                    ELSE ''
                END ||
                v_version_filter ||
                ' ORDER BY lower(o.name) COLLATE "C" DESC LIMIT 1';
        END IF;
    END IF;

    -- Initialize seek position
    IF v_is_asc THEN
        v_next_seek := v_prefix_lower;
    ELSE
        -- DESC performs one specialized initial seek so partial current-version
        -- and delete-marker indexes remain available.
        EXECUTE format(
            'SELECT o.name FROM storage.objects o WHERE o.bucket_id = $1%s%s ORDER BY lower(o.name) COLLATE "C" DESC LIMIT 1',
            CASE WHEN v_upper_bound IS NOT NULL
                THEN ' AND lower(o.name) COLLATE "C" >= $2 AND lower(o.name) COLLATE "C" < $3'
                ELSE ''
            END,
            v_version_filter
        )
        INTO v_peek_name
        USING bucketname, v_prefix_lower, v_upper_bound;

        IF v_peek_name IS NOT NULL THEN
            v_next_seek := lower(v_peek_name) || v_delimiter;
        ELSE
            RETURN;
        END IF;
    END IF;

    -- ========================================================================
    -- MAIN LOOP: Hybrid peek-then-batch algorithm
    -- Uses STATIC SQL for peek (hot path) and DYNAMIC SQL for batch and
    -- the delete-marker-only path
    -- ========================================================================
    LOOP
        EXIT WHEN v_count >= v_limit;

        v_previous_seek := v_next_seek;
        v_previous_seek_at := v_next_seek_at;
        v_previous_seek_version := v_next_seek_version;
        v_previous_count := v_count;
        v_previous_skipped := v_skipped;

        -- STEP 1: PEEK
        v_peek_name := NULL;
        IF delete_markers = 'only' THEN
            EXECUTE CASE WHEN v_next_seek_strict
                THEN v_delete_marker_peek_query_strict
                ELSE v_delete_marker_peek_query
            END
                INTO v_peek_name
                USING bucketname, v_next_seek,
                    CASE WHEN v_is_asc THEN COALESCE(v_upper_bound, v_prefix_lower) ELSE v_prefix_lower END,
                    1, v_next_seek_at, v_next_seek_version;
        ELSIF v_multi_row AND v_next_seek_at IS NOT NULL THEN
            SELECT o.name INTO v_peek_name
            FROM storage.objects o
            WHERE o.bucket_id = bucketname
              AND lower(o.name) COLLATE "C" = v_next_seek
              AND (COALESCE(o.archived_at, 'infinity'::timestamptz) < v_next_seek_at
                   OR (COALESCE(o.archived_at, 'infinity'::timestamptz) = v_next_seek_at
                       AND COALESCE(o.version, '') > v_next_seek_version))
              AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
              AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
              AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
              AND (delete_markers != 'only' OR o.is_delete_marker)
            ORDER BY COALESCE(o.archived_at, 'infinity'::timestamptz) DESC,
                     COALESCE(o.version, '') ASC
            LIMIT 1;

            -- The current key is exhausted. Clear its version boundary and
            -- make the following ASC name peek strict. Appending '/' is not a
            -- valid lexical successor because keys ending in characters such
            -- as '!' sort between the exhausted name and name || '/'.
            IF v_peek_name IS NULL THEN
                IF v_is_asc THEN
                    v_next_seek_strict := true;
                END IF;
                v_next_seek_at := NULL;
                v_next_seek_version := '';
            END IF;
        END IF;

        -- Single-row mode is always noncurrent_versions='exclude'. Keep the
        -- current-row predicate literal so generic plans use the current index.
        IF delete_markers != 'only' AND v_peek_name IS NULL AND NOT v_multi_row THEN
            IF v_is_asc THEN
                IF v_next_seek_strict AND v_upper_bound IS NOT NULL THEN
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" > v_next_seek AND lower(o.name) COLLATE "C" < v_upper_bound
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                    ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1;
                ELSIF v_next_seek_strict THEN
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" > v_next_seek
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                    ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1;
                ELSIF v_upper_bound IS NOT NULL THEN
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" >= v_next_seek AND lower(o.name) COLLATE "C" < v_upper_bound
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                    ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1;
                ELSE
                    SELECT o.name INTO v_peek_name FROM storage.objects o
                    WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" >= v_next_seek
                      AND o.archived_at IS NULL
                      AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                    ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1;
                END IF;
            ELSIF v_upper_bound IS NOT NULL THEN
                SELECT o.name INTO v_peek_name FROM storage.objects o
                WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" < v_next_seek AND lower(o.name) COLLATE "C" >= v_prefix_lower
                  AND o.archived_at IS NULL
                  AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                ORDER BY lower(o.name) COLLATE "C" DESC LIMIT 1;
            ELSE
                SELECT o.name INTO v_peek_name FROM storage.objects o
                WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" < v_next_seek
                  AND o.archived_at IS NULL
                  AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                ORDER BY lower(o.name) COLLATE "C" DESC LIMIT 1;
            END IF;
        ELSIF delete_markers != 'only' AND v_peek_name IS NULL AND v_is_asc THEN
            IF v_next_seek_strict AND v_upper_bound IS NOT NULL THEN
                SELECT o.name INTO v_peek_name FROM storage.objects o
                WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" > v_next_seek AND lower(o.name) COLLATE "C" < v_upper_bound
                  AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                  AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                  AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                  AND (delete_markers != 'only' OR o.is_delete_marker)
                ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1;
            ELSIF v_next_seek_strict THEN
                SELECT o.name INTO v_peek_name FROM storage.objects o
                WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" > v_next_seek
                  AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                  AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                  AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                  AND (delete_markers != 'only' OR o.is_delete_marker)
                ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1;
            ELSIF v_upper_bound IS NOT NULL THEN
                SELECT o.name INTO v_peek_name FROM storage.objects o
                WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" >= v_next_seek AND lower(o.name) COLLATE "C" < v_upper_bound
                  AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                  AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                  AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                  AND (delete_markers != 'only' OR o.is_delete_marker)
                ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1;
            ELSE
                SELECT o.name INTO v_peek_name FROM storage.objects o
                WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" >= v_next_seek
                  AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                  AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                  AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                  AND (delete_markers != 'only' OR o.is_delete_marker)
                ORDER BY lower(o.name) COLLATE "C" ASC LIMIT 1;
            END IF;
        ELSIF delete_markers != 'only' AND v_peek_name IS NULL THEN
            IF v_upper_bound IS NOT NULL THEN
                SELECT o.name INTO v_peek_name FROM storage.objects o
                WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" < v_next_seek AND lower(o.name) COLLATE "C" >= v_prefix_lower
                  AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                  AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                  AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                  AND (delete_markers != 'only' OR o.is_delete_marker)
                ORDER BY lower(o.name) COLLATE "C" DESC LIMIT 1;
            ELSE
                SELECT o.name INTO v_peek_name FROM storage.objects o
                WHERE o.bucket_id = bucketname AND lower(o.name) COLLATE "C" < v_next_seek
                  AND (noncurrent_versions != 'exclude' OR o.archived_at IS NULL)
                  AND (noncurrent_versions != 'only' OR o.archived_at IS NOT NULL)
                  AND (delete_markers != 'exclude' OR NOT o.is_delete_marker)
                  AND (delete_markers != 'only' OR o.is_delete_marker)
                ORDER BY lower(o.name) COLLATE "C" DESC LIMIT 1;
            END IF;
        END IF;

        EXIT WHEN v_peek_name IS NULL;

        -- If the peek landed on a different key than we were tracking, any
        -- version boundary belongs to the OLD key and must not leak into the
        -- new one - e.g. the deleteMarkers='only' peek doesn't know or care
        -- whether it's continuing the same key or jumping to a new one, so
        -- it never clears these itself.
        IF lower(v_peek_name) IS DISTINCT FROM v_next_seek THEN
            v_next_seek_at := NULL;
            v_next_seek_version := '';
        END IF;

        -- The peek is authoritative for the next key to process. This is
        -- especially important after exhausting a multi-version key: the
        -- version boundary has been cleared, so executing the batch against
        -- a stale v_next_seek would replay every version of that old key.
        v_next_seek := lower(v_peek_name);
        v_next_seek_strict := false;

        -- STEP 2: Check if this is a FOLDER or FILE
        v_common_prefix := storage.get_common_prefix(lower(v_peek_name), v_prefix_lower, v_delimiter);

        IF v_common_prefix IS NOT NULL THEN
            -- FOLDER: Handle offset, emit if needed, skip to next folder
            IF v_skipped < offsets THEN
                v_skipped := v_skipped + 1;
            ELSE
                name := substring(rtrim(storage.get_common_prefix(v_peek_name, v_prefix, v_delimiter), v_delimiter) from v_prefix_len + 1);
                id := NULL;
                updated_at := NULL;
                created_at := NULL;
                last_accessed_at := NULL;
                metadata := NULL;
                version := NULL;
                archived_at := NULL;
                is_delete_marker := NULL;
                is_versioned := NULL;
                RETURN NEXT;
                v_count := v_count + 1;
            END IF;

            -- Advance seek past the folder range
            IF v_is_asc THEN
                v_next_seek := lower(left(v_common_prefix, -1)) || chr(ascii(v_delimiter) + 1);
            ELSE
                v_next_seek := lower(v_common_prefix);
            END IF;
            v_next_seek_at := NULL;
            v_next_seek_version := '';
        ELSE
            -- FILE: Batch fetch using DYNAMIC SQL (overhead amortized over many rows)
            -- For ASC: upper_bound is the exclusive upper limit (< condition)
            -- For DESC: prefix_lower is the inclusive lower limit (>= condition)
            FOR v_current IN EXECUTE v_batch_query
                USING bucketname, v_next_seek,
                    CASE WHEN v_is_asc THEN COALESCE(v_upper_bound, v_prefix_lower) ELSE v_prefix_lower END, v_file_batch_size,
                    v_next_seek_at, v_next_seek_version
            LOOP
                v_common_prefix := storage.get_common_prefix(lower(v_current.name), v_prefix_lower, v_delimiter);

                IF v_common_prefix IS NOT NULL THEN
                    -- Hit a folder: exit batch, let peek handle it. Reset
                    -- strict mode too - it may have been set by an earlier
                    -- row in this same batch (see the single-row ASC advance
                    -- below), and v_next_seek here is the folder-triggering
                    -- row's own name, which the next peek must find inclusively.
                    v_next_seek := CASE
                        WHEN v_is_asc THEN lower(v_current.name)
                        ELSE lower(v_current.name) || v_delimiter
                    END;
                    v_next_seek_at := NULL;
                    v_next_seek_version := '';
                    v_next_seek_strict := false;
                    EXIT;
                END IF;

                -- Handle offset skipping
                IF v_skipped < offsets THEN
                    v_skipped := v_skipped + 1;
                ELSE
                    -- Emit file
                    name := substring(v_current.name from v_prefix_len + 1);
                    id := v_current.id;
                    updated_at := v_current.updated_at;
                    created_at := v_current.created_at;
                    last_accessed_at := v_current.last_accessed_at;
                    metadata := v_current.metadata;
                    version := v_current.version;
                    archived_at := v_current.archived_at;
                    is_delete_marker := v_current.is_delete_marker;
                    is_versioned := v_current.is_versioned;
                    RETURN NEXT;
                    v_count := v_count + 1;
                END IF;

                -- Multi-row mode must remain on this key until all of its
                -- versions have crossed the internal batch boundary.
                IF v_multi_row THEN
                    v_next_seek := lower(v_current.name);
                    v_next_seek_at := COALESCE(v_current.archived_at, 'infinity'::timestamptz);
                    v_next_seek_version := COALESCE(v_current.version, '');
                ELSIF v_is_asc THEN
                    -- Appending the delimiter as a fake lexical successor would
                    -- skip a real key like `name || '!'` (or any character
                    -- sorting below the delimiter), which sorts between `name`
                    -- and `name || delimiter`. Track the real name and mark the
                    -- next comparison strict instead - same fix as the
                    -- exhausted-key case above.
                    v_next_seek := lower(v_current.name);
                    v_next_seek_strict := true;
                ELSE
                    v_next_seek := lower(v_current.name);
                END IF;

                EXIT WHEN v_count >= v_limit;
            END LOOP;
        END IF;

        IF v_count = v_previous_count
           AND v_skipped = v_previous_skipped
           AND v_next_seek IS NOT DISTINCT FROM v_previous_seek
           AND v_next_seek_at IS NOT DISTINCT FROM v_previous_seek_at
           AND v_next_seek_version IS NOT DISTINCT FROM v_previous_seek_version THEN
            RAISE EXCEPTION 'storage.search made no progress at seek (%, %, %)',
                v_next_seek, v_next_seek_at, v_next_seek_version;
        END IF;
    END LOOP;
END;
$_$;


--
-- Name: search_by_timestamp(text, text, integer, integer, text, text, text, text, text, text, text); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.search_by_timestamp(p_prefix text, p_bucket_id text, p_limit integer, p_level integer, p_start_after text, p_sort_order text, p_sort_column text, p_sort_column_after text, noncurrent_versions text DEFAULT 'exclude'::text, delete_markers text DEFAULT 'exclude'::text, p_start_after_version text DEFAULT ''::text) RETURNS TABLE(key text, name text, id uuid, updated_at timestamp with time zone, created_at timestamp with time zone, last_accessed_at timestamp with time zone, metadata jsonb, version text, archived_at timestamp with time zone, is_delete_marker boolean, is_versioned boolean)
    LANGUAGE plpgsql STABLE
    AS $_$
DECLARE
    v_cursor_op text;
    v_query text;
    v_prefix text;
    v_prefix_pattern text;
    v_sort_order text;
    v_sort_column text;
    v_version_tiebreak text;
BEGIN
    v_prefix := coalesce(p_prefix, '');
    -- Keep the raw prefix for common-prefix calculations and escape only LIKE metacharacters.
    v_prefix_pattern := replace(v_prefix, chr(92), chr(92) || chr(92));
    v_prefix_pattern := replace(v_prefix_pattern, '%', chr(92) || '%');
    v_prefix_pattern := replace(v_prefix_pattern, '_', chr(92) || '_');

    -- COALESCE first: NULL NOT IN (...) evaluates to NULL (not TRUE), so a
    -- bare NOT IN check silently leaves an explicit NULL argument unreset.
    noncurrent_versions := COALESCE(noncurrent_versions, 'exclude');
    delete_markers := COALESCE(delete_markers, 'exclude');
    IF noncurrent_versions NOT IN ('exclude', 'only', 'include') THEN
        noncurrent_versions := 'exclude';
    END IF;
    IF delete_markers NOT IN ('exclude', 'only', 'include') THEN
        delete_markers := 'exclude';
    END IF;

    -- $9 is only populated in multi-row mode; it's always '' otherwise, so
    -- only use each row's real version as a tiebreak in multi-row mode.
    v_version_tiebreak := CASE WHEN noncurrent_versions IN ('only', 'include') THEN 'COALESCE(version, '''')' ELSE '''''' END;

    -- Defense-in-depth: this function is independently reachable and must
    -- not trust p_sort_order/p_sort_column to already be validated by a
    -- caller. Normalize to the same strict allow-list storage.search_v2
    -- uses before interpolating anything into dynamic SQL below.
    v_sort_order := lower(coalesce(p_sort_order, 'asc'));
    IF v_sort_order NOT IN ('asc', 'desc') THEN
        v_sort_order := 'asc';
    END IF;

    v_sort_column := lower(coalesce(p_sort_column, 'updated_at'));
    IF v_sort_column NOT IN ('updated_at', 'created_at') THEN
        v_sort_column := 'updated_at';
    END IF;

    IF v_sort_order = 'asc' THEN
        v_cursor_op := '>';
    ELSE
        v_cursor_op := '<';
    END IF;

    v_query := format($sql$
        WITH raw_objects AS (
            SELECT
                o.name AS obj_name,
                o.id AS obj_id,
                o.updated_at AS obj_updated_at,
                o.created_at AS obj_created_at,
                o.last_accessed_at AS obj_last_accessed_at,
                o.metadata AS obj_metadata,
                o.version AS obj_version,
                o.archived_at AS obj_archived_at,
                o.is_delete_marker AS obj_is_delete_marker,
                o.is_versioned AS obj_is_versioned,
                storage.get_common_prefix(o.name, $1, '/') AS common_prefix
            FROM storage.objects o
            WHERE o.bucket_id = $2
              AND o.name COLLATE "C" LIKE $10 || '%%'
              AND ($7 != 'exclude' OR o.archived_at IS NULL)
              AND ($7 != 'only' OR o.archived_at IS NOT NULL)
              AND ($8 != 'exclude' OR NOT o.is_delete_marker)
              AND ($8 != 'only' OR o.is_delete_marker)
        ),
        -- Aggregate common prefixes (folders)
        -- Both created_at and updated_at use MIN(obj_created_at) to match the old prefixes table behavior
        aggregated_prefixes AS (
            SELECT
                common_prefix AS name,
                NULL::uuid AS id,
                MIN(obj_created_at) AS updated_at,
                MIN(obj_created_at) AS created_at,
                NULL::timestamptz AS last_accessed_at,
                NULL::jsonb AS metadata,
                NULL::text AS version,
                NULL::timestamptz AS archived_at,
                NULL::boolean AS is_delete_marker,
                NULL::boolean AS is_versioned,
                TRUE AS is_prefix
            FROM raw_objects
            WHERE common_prefix IS NOT NULL
            GROUP BY common_prefix
        ),
        leaf_objects AS (
            SELECT
                obj_name AS name,
                obj_id AS id,
                obj_updated_at AS updated_at,
                obj_created_at AS created_at,
                obj_last_accessed_at AS last_accessed_at,
                obj_metadata AS metadata,
                obj_version AS version,
                obj_archived_at AS archived_at,
                obj_is_delete_marker AS is_delete_marker,
                obj_is_versioned AS is_versioned,
                FALSE AS is_prefix
            FROM raw_objects
            WHERE common_prefix IS NULL
        ),
        combined AS (
            SELECT * FROM aggregated_prefixes
            UNION ALL
            SELECT * FROM leaf_objects
        ),
        filtered AS (
            SELECT *
            FROM combined
            WHERE (
                $5 = ''
                OR ROW(
                    COALESCE(date_trunc('milliseconds', %I), 'epoch'::timestamptz),
                    name COLLATE "C",
                    %s
                ) %s ROW(
                    -- truncated the same way as the stored value above
                    date_trunc('milliseconds', COALESCE(NULLIF($6, '')::timestamptz, 'epoch'::timestamptz)),
                    $5,
                    $9
                )
            )
        )
        SELECT
            split_part(name, '/', $3) AS key,
            name,
            id,
            updated_at,
            created_at,
            last_accessed_at,
            metadata,
            version,
            archived_at,
            is_delete_marker,
            is_versioned
        FROM filtered
        ORDER BY
            COALESCE(date_trunc('milliseconds', %I), 'epoch'::timestamptz) %s,
            name COLLATE "C" %s,
            COALESCE(version, '') %s
        LIMIT $4
    $sql$,
        v_sort_column,
        v_version_tiebreak,
        v_cursor_op,
        v_sort_column,
        v_sort_order,
        v_sort_order,
        v_sort_order
    );

    -- version is the third tiebreak component for two versions of the same
    -- key tying on both timestamp and name (see filtered CTE / ORDER BY above)
    RETURN QUERY EXECUTE v_query
    USING v_prefix, p_bucket_id, p_level, p_limit, p_start_after, p_sort_column_after, noncurrent_versions, delete_markers, coalesce(p_start_after_version, ''), v_prefix_pattern;
END;
$_$;


--
-- Name: search_v2(text, text, integer, integer, text, text, text, text, text, text, timestamp with time zone, text, boolean); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.search_v2(prefix text, bucket_name text, limits integer DEFAULT 100, levels integer DEFAULT 1, start_after text DEFAULT ''::text, sort_order text DEFAULT 'asc'::text, sort_column text DEFAULT 'name'::text, sort_column_after text DEFAULT ''::text, noncurrent_versions text DEFAULT 'exclude'::text, delete_markers text DEFAULT 'exclude'::text, start_after_archived_at timestamp with time zone DEFAULT NULL::timestamp with time zone, start_after_version text DEFAULT ''::text, start_after_is_continuation boolean DEFAULT false) RETURNS TABLE(key text, name text, id uuid, updated_at timestamp with time zone, created_at timestamp with time zone, last_accessed_at timestamp with time zone, metadata jsonb, version text, archived_at timestamp with time zone, is_delete_marker boolean, is_versioned boolean)
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
    v_sort_col text;
    v_sort_ord text;
    v_limit int;
BEGIN
    -- Cap limit to maximum of 1500 records
    v_limit := LEAST(coalesce(limits, 100), 1500);

    -- Validate and normalize sort_order
    v_sort_ord := lower(coalesce(sort_order, 'asc'));
    IF v_sort_ord NOT IN ('asc', 'desc') THEN
        v_sort_ord := 'asc';
    END IF;

    -- Validate and normalize sort_column
    v_sort_col := lower(coalesce(sort_column, 'name'));
    IF v_sort_col NOT IN ('name', 'updated_at', 'created_at') THEN
        v_sort_col := 'name';
    END IF;

    -- Route to appropriate implementation
    IF v_sort_col = 'name' THEN
        -- Use list_objects_with_delimiter for name sorting (most efficient: O(k * log n))
        RETURN QUERY
        SELECT
            split_part(l.name, '/', levels) AS key,
            l.name AS name,
            l.id,
            l.updated_at,
            l.created_at,
            l.last_accessed_at,
            l.metadata,
            l.version,
            l.archived_at,
            l.is_delete_marker,
            l.is_versioned
        FROM storage.list_objects_with_delimiter(
            bucket_name,
            coalesce(prefix, ''),
            '/',
            v_limit,
            CASE WHEN start_after_is_continuation THEN '' ELSE start_after END,
            CASE WHEN start_after_is_continuation THEN start_after ELSE '' END,
            v_sort_ord,
            noncurrent_versions,
            delete_markers,
            start_after_archived_at,
            start_after_version
        ) l;
    ELSE
        -- Use aggregation approach for timestamp sorting
        -- Not efficient for large datasets but supports correct pagination
        RETURN QUERY SELECT * FROM storage.search_by_timestamp(
            prefix, bucket_name, v_limit, levels, start_after,
            v_sort_ord, v_sort_col, sort_column_after,
            noncurrent_versions, delete_markers, start_after_version
        );
    END IF;
END;
$$;


--
-- Name: update_updated_at_column(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.update_updated_at_column() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW; 
END;
$$;


--
-- Name: wake_lifecycle_state(); Type: FUNCTION; Schema: storage; Owner: -
--

CREATE FUNCTION storage.wake_lifecycle_state() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog'
    AS $$
BEGIN
    IF TG_OP = 'INSERT' AND NEW.lifecycle_configuration IS NULL THEN
        RETURN NEW;
    END IF;

    PERFORM storage.reconcile_lifecycle_state(NEW.id, false);
    RETURN NEW;
END;
$$;


--
-- Name: audit_log_entries; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.audit_log_entries (
    instance_id uuid,
    id uuid NOT NULL,
    payload json,
    created_at timestamp with time zone,
    ip_address character varying(64) DEFAULT ''::character varying NOT NULL
);


--
-- Name: TABLE audit_log_entries; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.audit_log_entries IS 'Auth: Audit trail for user actions.';


--
-- Name: custom_oauth_providers; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.custom_oauth_providers (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    provider_type text NOT NULL,
    identifier text NOT NULL,
    name text NOT NULL,
    client_id text NOT NULL,
    client_secret text NOT NULL,
    acceptable_client_ids text[] DEFAULT '{}'::text[] NOT NULL,
    scopes text[] DEFAULT '{}'::text[] NOT NULL,
    pkce_enabled boolean DEFAULT true NOT NULL,
    attribute_mapping jsonb DEFAULT '{}'::jsonb NOT NULL,
    authorization_params jsonb DEFAULT '{}'::jsonb NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    email_optional boolean DEFAULT false NOT NULL,
    issuer text,
    discovery_url text,
    skip_nonce_check boolean DEFAULT false NOT NULL,
    cached_discovery jsonb,
    discovery_cached_at timestamp with time zone,
    authorization_url text,
    token_url text,
    userinfo_url text,
    jwks_uri text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    custom_claims_allowlist text[] DEFAULT '{}'::text[] NOT NULL,
    client_auth_method text DEFAULT 'client_secret'::text NOT NULL,
    client_assertion_audience text,
    CONSTRAINT custom_oauth_providers_authorization_url_https CHECK (((authorization_url IS NULL) OR (authorization_url ~~ 'https://%'::text))),
    CONSTRAINT custom_oauth_providers_authorization_url_length CHECK (((authorization_url IS NULL) OR (char_length(authorization_url) <= 2048))),
    CONSTRAINT custom_oauth_providers_client_id_length CHECK (((char_length(client_id) >= 1) AND (char_length(client_id) <= 512))),
    CONSTRAINT custom_oauth_providers_discovery_url_length CHECK (((discovery_url IS NULL) OR (char_length(discovery_url) <= 2048))),
    CONSTRAINT custom_oauth_providers_identifier_format CHECK ((identifier ~ '^[a-z0-9][a-z0-9:-]{0,48}[a-z0-9]$'::text)),
    CONSTRAINT custom_oauth_providers_issuer_length CHECK (((issuer IS NULL) OR ((char_length(issuer) >= 1) AND (char_length(issuer) <= 2048)))),
    CONSTRAINT custom_oauth_providers_jwks_uri_https CHECK (((jwks_uri IS NULL) OR (jwks_uri ~~ 'https://%'::text))),
    CONSTRAINT custom_oauth_providers_jwks_uri_length CHECK (((jwks_uri IS NULL) OR (char_length(jwks_uri) <= 2048))),
    CONSTRAINT custom_oauth_providers_name_length CHECK (((char_length(name) >= 1) AND (char_length(name) <= 100))),
    CONSTRAINT custom_oauth_providers_oauth2_requires_endpoints CHECK (((provider_type <> 'oauth2'::text) OR ((authorization_url IS NOT NULL) AND (token_url IS NOT NULL) AND (userinfo_url IS NOT NULL)))),
    CONSTRAINT custom_oauth_providers_oidc_discovery_url_https CHECK (((provider_type <> 'oidc'::text) OR (discovery_url IS NULL) OR (discovery_url ~~ 'https://%'::text))),
    CONSTRAINT custom_oauth_providers_oidc_issuer_https CHECK (((provider_type <> 'oidc'::text) OR (issuer IS NULL) OR (issuer ~~ 'https://%'::text))),
    CONSTRAINT custom_oauth_providers_oidc_requires_issuer CHECK (((provider_type <> 'oidc'::text) OR (issuer IS NOT NULL))),
    CONSTRAINT custom_oauth_providers_provider_type_check CHECK ((provider_type = ANY (ARRAY['oauth2'::text, 'oidc'::text]))),
    CONSTRAINT custom_oauth_providers_token_url_https CHECK (((token_url IS NULL) OR (token_url ~~ 'https://%'::text))),
    CONSTRAINT custom_oauth_providers_token_url_length CHECK (((token_url IS NULL) OR (char_length(token_url) <= 2048))),
    CONSTRAINT custom_oauth_providers_userinfo_url_https CHECK (((userinfo_url IS NULL) OR (userinfo_url ~~ 'https://%'::text))),
    CONSTRAINT custom_oauth_providers_userinfo_url_length CHECK (((userinfo_url IS NULL) OR (char_length(userinfo_url) <= 2048)))
);


--
-- Name: flow_state; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.flow_state (
    id uuid NOT NULL,
    user_id uuid,
    auth_code text,
    code_challenge_method auth.code_challenge_method,
    code_challenge text,
    provider_type text NOT NULL,
    provider_access_token text,
    provider_refresh_token text,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    authentication_method text NOT NULL,
    auth_code_issued_at timestamp with time zone,
    invite_token text,
    referrer text,
    oauth_client_state_id uuid,
    linking_target_id uuid,
    email_optional boolean DEFAULT false NOT NULL
);


--
-- Name: TABLE flow_state; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.flow_state IS 'Stores metadata for all OAuth/SSO login flows';


--
-- Name: identities; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.identities (
    provider_id text NOT NULL,
    user_id uuid NOT NULL,
    identity_data jsonb NOT NULL,
    provider text NOT NULL,
    last_sign_in_at timestamp with time zone,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    email text GENERATED ALWAYS AS (lower((identity_data ->> 'email'::text))) STORED,
    id uuid DEFAULT gen_random_uuid() NOT NULL
);


--
-- Name: TABLE identities; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.identities IS 'Auth: Stores identities associated to a user.';


--
-- Name: COLUMN identities.email; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.identities.email IS 'Auth: Email is a generated column that references the optional email property in the identity_data';


--
-- Name: instances; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.instances (
    id uuid NOT NULL,
    uuid uuid,
    raw_base_config text,
    created_at timestamp with time zone,
    updated_at timestamp with time zone
);


--
-- Name: TABLE instances; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.instances IS 'Auth: Manages users across multiple sites.';


--
-- Name: mfa_amr_claims; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.mfa_amr_claims (
    session_id uuid NOT NULL,
    created_at timestamp with time zone NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    authentication_method text NOT NULL,
    id uuid NOT NULL
);


--
-- Name: TABLE mfa_amr_claims; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.mfa_amr_claims IS 'auth: stores authenticator method reference claims for multi factor authentication';


--
-- Name: mfa_challenges; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.mfa_challenges (
    id uuid NOT NULL,
    factor_id uuid NOT NULL,
    created_at timestamp with time zone NOT NULL,
    verified_at timestamp with time zone,
    ip_address inet NOT NULL,
    otp_code text,
    web_authn_session_data jsonb
);


--
-- Name: TABLE mfa_challenges; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.mfa_challenges IS 'auth: stores metadata about challenge requests made';


--
-- Name: mfa_factors; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.mfa_factors (
    id uuid NOT NULL,
    user_id uuid NOT NULL,
    friendly_name text,
    factor_type auth.factor_type NOT NULL,
    status auth.factor_status NOT NULL,
    created_at timestamp with time zone NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    secret text,
    phone text,
    last_challenged_at timestamp with time zone,
    web_authn_credential jsonb,
    web_authn_aaguid uuid,
    last_webauthn_challenge_data jsonb
);


--
-- Name: TABLE mfa_factors; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.mfa_factors IS 'auth: stores metadata about factors';


--
-- Name: COLUMN mfa_factors.last_webauthn_challenge_data; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.mfa_factors.last_webauthn_challenge_data IS 'Stores the latest WebAuthn challenge data including attestation/assertion for customer verification';


--
-- Name: mfa_recovery_code_sets; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.mfa_recovery_code_sets (
    id uuid NOT NULL,
    user_id uuid NOT NULL,
    mfa_factor_id uuid NOT NULL,
    failed_verification_count integer DEFAULT 0 NOT NULL,
    verification_locked_until timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT mfa_recovery_code_sets_failed_verification_count_check CHECK ((failed_verification_count >= 0))
);


--
-- Name: mfa_recovery_codes; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.mfa_recovery_codes (
    id uuid NOT NULL,
    mfa_recovery_code_set_id uuid NOT NULL,
    code_hash text NOT NULL,
    consumed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: oauth_authorizations; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.oauth_authorizations (
    id uuid NOT NULL,
    authorization_id text NOT NULL,
    client_id uuid NOT NULL,
    user_id uuid,
    redirect_uri text NOT NULL,
    scope text NOT NULL,
    state text,
    resource text,
    code_challenge text,
    code_challenge_method auth.code_challenge_method,
    response_type auth.oauth_response_type DEFAULT 'code'::auth.oauth_response_type NOT NULL,
    status auth.oauth_authorization_status DEFAULT 'pending'::auth.oauth_authorization_status NOT NULL,
    authorization_code text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone DEFAULT (now() + '00:03:00'::interval) NOT NULL,
    approved_at timestamp with time zone,
    nonce text,
    CONSTRAINT oauth_authorizations_authorization_code_length CHECK ((char_length(authorization_code) <= 255)),
    CONSTRAINT oauth_authorizations_code_challenge_length CHECK ((char_length(code_challenge) <= 128)),
    CONSTRAINT oauth_authorizations_expires_at_future CHECK ((expires_at > created_at)),
    CONSTRAINT oauth_authorizations_nonce_length CHECK ((char_length(nonce) <= 255)),
    CONSTRAINT oauth_authorizations_redirect_uri_length CHECK ((char_length(redirect_uri) <= 2048)),
    CONSTRAINT oauth_authorizations_resource_length CHECK ((char_length(resource) <= 2048)),
    CONSTRAINT oauth_authorizations_scope_length CHECK ((char_length(scope) <= 4096)),
    CONSTRAINT oauth_authorizations_state_length CHECK ((char_length(state) <= 4096))
);


--
-- Name: oauth_client_states; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.oauth_client_states (
    id uuid NOT NULL,
    provider_type text NOT NULL,
    code_verifier text,
    created_at timestamp with time zone NOT NULL
);


--
-- Name: TABLE oauth_client_states; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.oauth_client_states IS 'Stores OAuth states for third-party provider authentication flows where Supabase acts as the OAuth client.';


--
-- Name: oauth_clients; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.oauth_clients (
    id uuid NOT NULL,
    client_secret_hash text,
    registration_type auth.oauth_registration_type NOT NULL,
    redirect_uris text NOT NULL,
    grant_types text NOT NULL,
    client_name text,
    client_uri text,
    logo_uri text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone,
    client_type auth.oauth_client_type DEFAULT 'confidential'::auth.oauth_client_type NOT NULL,
    token_endpoint_auth_method text NOT NULL,
    CONSTRAINT oauth_clients_client_name_length CHECK ((char_length(client_name) <= 1024)),
    CONSTRAINT oauth_clients_client_uri_length CHECK ((char_length(client_uri) <= 2048)),
    CONSTRAINT oauth_clients_logo_uri_length CHECK ((char_length(logo_uri) <= 2048)),
    CONSTRAINT oauth_clients_token_endpoint_auth_method_check CHECK ((token_endpoint_auth_method = ANY (ARRAY['client_secret_basic'::text, 'client_secret_post'::text, 'none'::text])))
);


--
-- Name: oauth_consents; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.oauth_consents (
    id uuid NOT NULL,
    user_id uuid NOT NULL,
    client_id uuid NOT NULL,
    scopes text NOT NULL,
    granted_at timestamp with time zone DEFAULT now() NOT NULL,
    revoked_at timestamp with time zone,
    CONSTRAINT oauth_consents_revoked_after_granted CHECK (((revoked_at IS NULL) OR (revoked_at >= granted_at))),
    CONSTRAINT oauth_consents_scopes_length CHECK ((char_length(scopes) <= 2048)),
    CONSTRAINT oauth_consents_scopes_not_empty CHECK ((char_length(TRIM(BOTH FROM scopes)) > 0))
);


--
-- Name: one_time_tokens; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.one_time_tokens (
    id uuid NOT NULL,
    user_id uuid NOT NULL,
    token_type auth.one_time_token_type NOT NULL,
    token_hash text NOT NULL,
    relates_to text NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone,
    link_token_hash text,
    CONSTRAINT one_time_tokens_token_hash_check CHECK ((char_length(token_hash) > 0))
);


--
-- Name: refresh_tokens; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.refresh_tokens (
    instance_id uuid,
    id bigint NOT NULL,
    token character varying(255),
    user_id character varying(255),
    revoked boolean,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    parent character varying(255),
    session_id uuid
);


--
-- Name: TABLE refresh_tokens; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.refresh_tokens IS 'Auth: Store of tokens used to refresh JWT tokens once they expire.';


--
-- Name: refresh_tokens_id_seq; Type: SEQUENCE; Schema: auth; Owner: -
--

CREATE SEQUENCE auth.refresh_tokens_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: refresh_tokens_id_seq; Type: SEQUENCE OWNED BY; Schema: auth; Owner: -
--

ALTER SEQUENCE auth.refresh_tokens_id_seq OWNED BY auth.refresh_tokens.id;


--
-- Name: saml_providers; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.saml_providers (
    id uuid NOT NULL,
    sso_provider_id uuid NOT NULL,
    entity_id text NOT NULL,
    metadata_xml text NOT NULL,
    metadata_url text,
    attribute_mapping jsonb,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    name_id_format text,
    dedicated_scope boolean,
    CONSTRAINT "entity_id not empty" CHECK ((char_length(entity_id) > 0)),
    CONSTRAINT "metadata_url not empty" CHECK (((metadata_url = NULL::text) OR (char_length(metadata_url) > 0))),
    CONSTRAINT "metadata_xml not empty" CHECK ((char_length(metadata_xml) > 0))
);


--
-- Name: TABLE saml_providers; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.saml_providers IS 'Auth: Manages SAML Identity Provider connections.';


--
-- Name: saml_relay_states; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.saml_relay_states (
    id uuid NOT NULL,
    sso_provider_id uuid NOT NULL,
    request_id text NOT NULL,
    for_email text,
    redirect_to text,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    flow_state_id uuid,
    CONSTRAINT "request_id not empty" CHECK ((char_length(request_id) > 0))
);


--
-- Name: TABLE saml_relay_states; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.saml_relay_states IS 'Auth: Contains SAML Relay State information for each Service Provider initiated login.';


--
-- Name: schema_migrations; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.schema_migrations (
    version character varying(255) NOT NULL
);


--
-- Name: TABLE schema_migrations; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.schema_migrations IS 'Auth: Manages updates to the auth system.';


--
-- Name: scim_tokens; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.scim_tokens (
    id uuid NOT NULL,
    sso_provider_id uuid NOT NULL,
    token_hash text NOT NULL,
    prefix text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone,
    revoked_at timestamp with time zone,
    last_used_at timestamp with time zone,
    CONSTRAINT scim_tokens_expires_at_future CHECK (((expires_at IS NULL) OR (expires_at > created_at))),
    CONSTRAINT scim_tokens_revoked_after_created CHECK (((revoked_at IS NULL) OR (revoked_at >= created_at))),
    CONSTRAINT scim_tokens_token_hash_check CHECK ((token_hash ~ '^[0-9a-f]{64}$'::text))
);


--
-- Name: scim_users; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.scim_users (
    id uuid NOT NULL,
    sso_provider_id uuid NOT NULL,
    user_id uuid,
    resource jsonb NOT NULL,
    user_name text GENERATED ALWAYS AS (lower((resource ->> 'userName'::text))) STORED NOT NULL,
    external_id text GENERATED ALWAYS AS ((resource ->> 'externalId'::text)) STORED,
    active boolean GENERATED ALWAYS AS (COALESCE(((resource ->> 'active'::text))::boolean, true)) STORED NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone
);


--
-- Name: sessions; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.sessions (
    id uuid NOT NULL,
    user_id uuid NOT NULL,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    factor_id uuid,
    aal auth.aal_level,
    not_after timestamp with time zone,
    refreshed_at timestamp without time zone,
    user_agent text,
    ip inet,
    tag text,
    oauth_client_id uuid,
    refresh_token_hmac_key text,
    refresh_token_counter bigint,
    scopes text,
    CONSTRAINT sessions_scopes_length CHECK ((char_length(scopes) <= 4096))
);


--
-- Name: TABLE sessions; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.sessions IS 'Auth: Stores session data associated to a user.';


--
-- Name: COLUMN sessions.not_after; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.sessions.not_after IS 'Auth: Not after is a nullable column that contains a timestamp after which the session should be regarded as expired.';


--
-- Name: COLUMN sessions.refresh_token_hmac_key; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.sessions.refresh_token_hmac_key IS 'Holds a HMAC-SHA256 key used to sign refresh tokens for this session.';


--
-- Name: COLUMN sessions.refresh_token_counter; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.sessions.refresh_token_counter IS 'Holds the ID (counter) of the last issued refresh token.';


--
-- Name: sso_domains; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.sso_domains (
    id uuid NOT NULL,
    sso_provider_id uuid NOT NULL,
    domain text NOT NULL,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    CONSTRAINT "domain not empty" CHECK ((char_length(domain) > 0))
);


--
-- Name: TABLE sso_domains; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.sso_domains IS 'Auth: Manages SSO email address domain mapping to an SSO Identity Provider.';


--
-- Name: sso_providers; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.sso_providers (
    id uuid NOT NULL,
    resource_id text,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    disabled boolean,
    CONSTRAINT "resource_id not empty" CHECK (((resource_id = NULL::text) OR (char_length(resource_id) > 0)))
);


--
-- Name: TABLE sso_providers; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.sso_providers IS 'Auth: Manages SSO identity provider information; see saml_providers for SAML.';


--
-- Name: COLUMN sso_providers.resource_id; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.sso_providers.resource_id IS 'Auth: Uniquely identifies a SSO provider according to a user-chosen resource ID (case insensitive), useful in infrastructure as code.';


--
-- Name: users; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.users (
    instance_id uuid,
    id uuid NOT NULL,
    aud character varying(255),
    role character varying(255),
    email character varying(255),
    encrypted_password character varying(255),
    email_confirmed_at timestamp with time zone,
    invited_at timestamp with time zone,
    confirmation_token character varying(255),
    confirmation_sent_at timestamp with time zone,
    recovery_token character varying(255),
    recovery_sent_at timestamp with time zone,
    email_change_token_new character varying(255),
    email_change character varying(255),
    email_change_sent_at timestamp with time zone,
    last_sign_in_at timestamp with time zone,
    raw_app_meta_data jsonb,
    raw_user_meta_data jsonb,
    is_super_admin boolean,
    created_at timestamp with time zone,
    updated_at timestamp with time zone,
    phone text DEFAULT NULL::character varying,
    phone_confirmed_at timestamp with time zone,
    phone_change text DEFAULT ''::character varying,
    phone_change_token character varying(255) DEFAULT ''::character varying,
    phone_change_sent_at timestamp with time zone,
    confirmed_at timestamp with time zone GENERATED ALWAYS AS (LEAST(email_confirmed_at, phone_confirmed_at)) STORED,
    email_change_token_current character varying(255) DEFAULT ''::character varying,
    email_change_confirm_status smallint DEFAULT 0,
    banned_until timestamp with time zone,
    reauthentication_token character varying(255) DEFAULT ''::character varying,
    reauthentication_sent_at timestamp with time zone,
    is_sso_user boolean DEFAULT false NOT NULL,
    deleted_at timestamp with time zone,
    is_anonymous boolean DEFAULT false NOT NULL,
    CONSTRAINT users_email_change_confirm_status_check CHECK (((email_change_confirm_status >= 0) AND (email_change_confirm_status <= 2)))
);


--
-- Name: TABLE users; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON TABLE auth.users IS 'Auth: Stores user login data within a secure schema.';


--
-- Name: COLUMN users.is_sso_user; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON COLUMN auth.users.is_sso_user IS 'Auth: Set this column to true when the account comes from SSO. These accounts can have duplicate emails.';


--
-- Name: webauthn_challenges; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.webauthn_challenges (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    challenge_type text NOT NULL,
    session_data jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    CONSTRAINT webauthn_challenges_challenge_type_check CHECK ((challenge_type = ANY (ARRAY['signup'::text, 'registration'::text, 'authentication'::text])))
);


--
-- Name: webauthn_credentials; Type: TABLE; Schema: auth; Owner: -
--

CREATE TABLE auth.webauthn_credentials (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    credential_id bytea NOT NULL,
    public_key bytea NOT NULL,
    attestation_type text DEFAULT ''::text NOT NULL,
    aaguid uuid,
    sign_count bigint DEFAULT 0 NOT NULL,
    transports jsonb DEFAULT '[]'::jsonb NOT NULL,
    backup_eligible boolean DEFAULT false NOT NULL,
    backed_up boolean DEFAULT false NOT NULL,
    friendly_name text DEFAULT ''::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    last_used_at timestamp with time zone
);


--
-- Name: app_permissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.app_permissions (
    permission_key text NOT NULL,
    label text NOT NULL,
    description text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.audit_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    table_name text NOT NULL,
    record_id text,
    action text NOT NULL,
    old_data jsonb,
    new_data jsonb,
    changed_by uuid,
    changed_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: chat_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.chat_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    sender_id uuid NOT NULL,
    recipient_id uuid,
    subject text,
    body text NOT NULL,
    is_broadcast boolean DEFAULT false NOT NULL,
    thread_key text,
    read_by uuid[] DEFAULT '{}'::uuid[] NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

ALTER TABLE ONLY public.chat_messages REPLICA IDENTITY FULL;


--
-- Name: claims; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claims (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    preauth_id uuid,
    insurance_company_id uuid NOT NULL,
    patient_name text,
    procedure_name text,
    claim_amount numeric(12,2) DEFAULT 0 NOT NULL,
    submission_date date DEFAULT CURRENT_DATE NOT NULL,
    claim_month integer,
    claim_year integer,
    status text DEFAULT 'submitted'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    submitted_at timestamp with time zone,
    approved_at timestamp with time zone,
    paid_at timestamp with time zone,
    expected_payment_date date,
    denial_category text,
    denial_reason text,
    root_cause text,
    denial_notes text,
    appeal_status text,
    appeal_outcome text,
    appeal_filed_at timestamp with time zone
);


--
-- Name: payments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    claim_id uuid,
    insurance_company_id uuid,
    amount_paid numeric(12,2) DEFAULT 0 NOT NULL,
    payment_date date DEFAULT CURRENT_DATE NOT NULL,
    payment_method text,
    reference_number text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    claim_month integer,
    claim_year integer
);


--
-- Name: withholding_tax; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.withholding_tax (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    insurance_company_id uuid NOT NULL,
    month integer NOT NULL,
    year integer NOT NULL,
    claim_total numeric(12,2) DEFAULT 0,
    tax_rate numeric(5,2) DEFAULT 5.00,
    tax_amount numeric(12,2) DEFAULT 0,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    is_actual boolean DEFAULT false NOT NULL
);


--
-- Name: claims_outstanding_periods; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.claims_outstanding_periods WITH (security_invoker='true') AS
 WITH claim_periods AS (
         SELECT c.insurance_company_id,
            c.claim_year AS period_year,
            c.claim_month AS period_month,
            sum(COALESCE(c.claim_amount, (0)::numeric)) AS submitted_amount,
            sum(
                CASE
                    WHEN (lower(COALESCE(c.status, ''::text)) = 'rejected'::text) THEN COALESCE(c.claim_amount, (0)::numeric)
                    ELSE (0)::numeric
                END) AS rejected_amount
           FROM public.claims c
          WHERE ((c.claim_year IS NOT NULL) AND ((c.claim_month >= 1) AND (c.claim_month <= 12)))
          GROUP BY c.insurance_company_id, c.claim_year, c.claim_month
        ), payment_periods AS (
         SELECT COALESCE(c.insurance_company_id, p_1.insurance_company_id) AS insurance_company_id,
            COALESCE(c.claim_year, p_1.claim_year) AS period_year,
            COALESCE(c.claim_month, p_1.claim_month) AS period_month,
            sum(COALESCE(p_1.amount_paid, (0)::numeric)) AS paid_amount,
            count(*) AS payment_entry_count
           FROM (public.payments p_1
             LEFT JOIN public.claims c ON ((c.id = p_1.claim_id)))
          WHERE ((COALESCE(c.claim_year, p_1.claim_year) IS NOT NULL) AND ((COALESCE(c.claim_month, p_1.claim_month) >= 1) AND (COALESCE(c.claim_month, p_1.claim_month) <= 12)))
          GROUP BY COALESCE(c.insurance_company_id, p_1.insurance_company_id), COALESCE(c.claim_year, p_1.claim_year), COALESCE(c.claim_month, p_1.claim_month)
        ), tax_periods AS (
         SELECT withholding_tax.insurance_company_id,
            withholding_tax.year AS period_year,
            withholding_tax.month AS period_month,
            sum(COALESCE(withholding_tax.tax_amount, (0)::numeric)) AS withholding_tax_amount,
            count(*) FILTER (WHERE (withholding_tax.is_actual = true)) AS withholding_tax_entry_count
           FROM public.withholding_tax
          WHERE ((withholding_tax.year IS NOT NULL) AND ((withholding_tax.month >= 1) AND (withholding_tax.month <= 12)))
          GROUP BY withholding_tax.insurance_company_id, withholding_tax.year, withholding_tax.month
        ), periods AS (
         SELECT claim_periods.insurance_company_id,
            claim_periods.period_year,
            claim_periods.period_month
           FROM claim_periods
        UNION
         SELECT payment_periods.insurance_company_id,
            payment_periods.period_year,
            payment_periods.period_month
           FROM payment_periods
        UNION
         SELECT tax_periods.insurance_company_id,
            tax_periods.period_year,
            tax_periods.period_month
           FROM tax_periods
        )
 SELECT p.insurance_company_id,
    p.period_year,
    p.period_month,
    COALESCE(cp.submitted_amount, (0)::numeric) AS submitted_amount,
    COALESCE(cp.rejected_amount, (0)::numeric) AS rejected_amount,
    GREATEST((COALESCE(cp.submitted_amount, (0)::numeric) - COALESCE(cp.rejected_amount, (0)::numeric)), (0)::numeric) AS net_claim_amount,
    COALESCE(pp.paid_amount, (0)::numeric) AS paid_amount,
    COALESCE(tp.withholding_tax_amount, (0)::numeric) AS withholding_tax_amount,
    GREATEST((((COALESCE(cp.submitted_amount, (0)::numeric) - COALESCE(cp.rejected_amount, (0)::numeric)) - COALESCE(pp.paid_amount, (0)::numeric)) - COALESCE(tp.withholding_tax_amount, (0)::numeric)), (0)::numeric) AS outstanding_amount,
        CASE
            WHEN ((COALESCE(pp.payment_entry_count, (0)::bigint) > 0) AND (COALESCE(tp.withholding_tax_entry_count, (0)::bigint) > 0)) THEN 'actual'::text
            ELSE 'provisional'::text
        END AS outstanding_status,
    (COALESCE(pp.payment_entry_count, (0)::bigint))::integer AS payment_entry_count,
    (COALESCE(tp.withholding_tax_entry_count, (0)::bigint))::integer AS withholding_tax_entry_count
   FROM (((periods p
     LEFT JOIN claim_periods cp USING (insurance_company_id, period_year, period_month))
     LEFT JOIN payment_periods pp USING (insurance_company_id, period_year, period_month))
     LEFT JOIN tax_periods tp USING (insurance_company_id, period_year, period_month));


--
-- Name: VIEW claims_outstanding_periods; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON VIEW public.claims_outstanding_periods IS 'Canonical system-calculated claims outstanding by insurer and claim period. Outstanding = submitted - rejected - payments - withholding tax, floored at zero. A period is actual only when both payment and withholding-tax entries have been recorded; otherwise it is provisional.';


--
-- Name: claims_settlement_periods; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claims_settlement_periods (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    facility_id uuid NOT NULL,
    insurance_company_id uuid NOT NULL,
    period_start date NOT NULL,
    period_end date NOT NULL,
    period_type text DEFAULT 'month'::text NOT NULL,
    total_claims_submitted numeric(14,2) DEFAULT 0 NOT NULL,
    withholding_tax_rate numeric(7,4) DEFAULT 5.0000 NOT NULL,
    provisional_withholding_tax numeric(14,2) GENERATED ALWAYS AS (round(((total_claims_submitted * withholding_tax_rate) / (100)::numeric), 2)) STORED,
    payment_received numeric(14,2),
    rejection_amount numeric(14,2),
    actual_withholding_tax numeric(14,2),
    payment_advice_reference text,
    payment_advice_date date,
    settlement_status text DEFAULT 'awaiting_payment'::text NOT NULL,
    withholding_tax_variance numeric(14,2) GENERATED ALWAYS AS (
CASE
    WHEN (actual_withholding_tax IS NULL) THEN NULL::numeric
    ELSE round((actual_withholding_tax - round(((total_claims_submitted * withholding_tax_rate) / (100)::numeric), 2)), 2)
END) STORED,
    confirmed_by uuid,
    confirmed_at timestamp with time zone,
    created_by uuid DEFAULT auth.uid() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT claims_settlement_actual_wht_ck CHECK (((actual_withholding_tax IS NULL) OR (actual_withholding_tax >= (0)::numeric))),
    CONSTRAINT claims_settlement_advice_fields_ck CHECK (((settlement_status = 'awaiting_payment'::text) OR ((payment_received IS NOT NULL) AND (rejection_amount IS NOT NULL) AND (actual_withholding_tax IS NOT NULL) AND (NULLIF(btrim(payment_advice_reference), ''::text) IS NOT NULL)))),
    CONSTRAINT claims_settlement_claim_total_ck CHECK ((total_claims_submitted >= (0)::numeric)),
    CONSTRAINT claims_settlement_confirmation_ck CHECK (((settlement_status <> 'reconciled'::text) OR ((confirmed_by IS NOT NULL) AND (confirmed_at IS NOT NULL)))),
    CONSTRAINT claims_settlement_payment_ck CHECK (((payment_received IS NULL) OR (payment_received >= (0)::numeric))),
    CONSTRAINT claims_settlement_period_dates_ck CHECK ((period_end >= period_start)),
    CONSTRAINT claims_settlement_period_type_ck CHECK ((period_type = ANY (ARRAY['month'::text, 'quarter'::text, 'custom'::text]))),
    CONSTRAINT claims_settlement_rejection_ck CHECK (((rejection_amount IS NULL) OR (rejection_amount >= (0)::numeric))),
    CONSTRAINT claims_settlement_status_ck CHECK ((settlement_status = ANY (ARRAY['awaiting_payment'::text, 'payment_advice_received'::text, 'reconciled'::text]))),
    CONSTRAINT claims_settlement_wht_rate_ck CHECK (((withholding_tax_rate >= (0)::numeric) AND (withholding_tax_rate <= (100)::numeric)))
);


--
-- Name: TABLE claims_settlement_periods; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.claims_settlement_periods IS 'Period-level settlement summary sourced from the external claims/payment platform. CareFlow stores figures and a payment-advice reference, not the payment advice document.';


--
-- Name: COLUMN claims_settlement_periods.total_claims_submitted; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claims_settlement_periods.total_claims_submitted IS 'External-platform total for the reporting period; CareFlow does not mirror detailed claim transactions.';


--
-- Name: COLUMN claims_settlement_periods.provisional_withholding_tax; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claims_settlement_periods.provisional_withholding_tax IS 'System estimate only; calculated from total claims submitted and the captured WHT rate and must not be presented as actual.';


--
-- Name: COLUMN claims_settlement_periods.actual_withholding_tax; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claims_settlement_periods.actual_withholding_tax IS 'Confirmed amount transcribed from the external payment advice.';


--
-- Name: COLUMN claims_settlement_periods.payment_advice_reference; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claims_settlement_periods.payment_advice_reference IS 'Reference/identifier for the external payment advice. The document itself is not stored.';


--
-- Name: client_companies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.client_companies (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    company_name text NOT NULL,
    insurance_company_id uuid,
    contact_person text,
    email text,
    phone text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: diagnosis_codes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.diagnosis_codes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    code text NOT NULL,
    description text NOT NULL,
    category text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    archived boolean DEFAULT false NOT NULL
);


--
-- Name: doctors; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.doctors (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    doctor_name text NOT NULL,
    specialty text,
    hospital text,
    contact text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: facilities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.facilities (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    country_code character(2),
    timezone text DEFAULT 'UTC'::text NOT NULL,
    default_currency character(3) DEFAULT 'USD'::bpchar NOT NULL,
    date_format text DEFAULT 'YYYY-MM-DD'::text NOT NULL,
    active boolean DEFAULT true NOT NULL,
    settings jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT facilities_country_ck CHECK (((country_code IS NULL) OR (country_code ~ '^[A-Z]{2}$'::text))),
    CONSTRAINT facilities_currency_ck CHECK ((default_currency ~ '^[A-Z]{3}$'::text))
);


--
-- Name: facility_memberships; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.facility_memberships (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    facility_id uuid NOT NULL,
    user_id uuid NOT NULL,
    role text DEFAULT 'member'::text NOT NULL,
    status text DEFAULT 'active'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT facility_membership_status_ck CHECK ((status = ANY (ARRAY['active'::text, 'invited'::text, 'suspended'::text])))
);


--
-- Name: insurance_companies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.insurance_companies (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    company_name text NOT NULL,
    email text,
    phone text,
    address text,
    contact_person text,
    color text DEFAULT '#3b82f6'::text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    additional_emails text[] DEFAULT '{}'::text[]
);


--
-- Name: ledger_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ledger_entries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    entry_date date DEFAULT CURRENT_DATE NOT NULL,
    account_debit text NOT NULL,
    account_credit text NOT NULL,
    amount numeric DEFAULT 0 NOT NULL,
    reference text,
    description text,
    insurance_company_id uuid,
    claim_month integer,
    claim_year integer,
    entry_type text DEFAULT 'claim_submission'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    title text NOT NULL,
    message text,
    read boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: patients; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.patients (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    patient_name text NOT NULL,
    phone text,
    membership_number text,
    insurance_company_id uuid,
    client_company_id uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: preauth_catalog_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_catalog_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    item_name text NOT NULL,
    unit_price numeric DEFAULT 0 NOT NULL,
    category text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    archived boolean DEFAULT false NOT NULL
);


--
-- Name: preauth_client_suggestions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_client_suggestions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    normalized_name text NOT NULL,
    client_name text NOT NULL,
    date_of_birth date,
    phone text,
    email text,
    address text,
    identifier text,
    membership_number text,
    source_patient_id uuid,
    use_count integer DEFAULT 1 NOT NULL,
    last_used_at timestamp with time zone DEFAULT now() NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    facility_id uuid
);


--
-- Name: preauth_email_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_email_log (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    preauth_id uuid,
    to_email text NOT NULL,
    cc_emails text[] DEFAULT '{}'::text[],
    subject text,
    status text DEFAULT 'pending'::text NOT NULL,
    provider_response text,
    error_message text,
    attempted_by uuid,
    attempted_by_name text,
    sent_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    is_test boolean DEFAULT false NOT NULL
);


--
-- Name: preauth_insurer_tariffs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_insurer_tariffs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    insurance_company_id uuid NOT NULL,
    procedure_id uuid,
    catalog_item_id uuid,
    negotiated_unit_price numeric(14,2) NOT NULL,
    currency_code text DEFAULT 'GHS'::text NOT NULL,
    effective_from date,
    effective_to date,
    notes text,
    is_active boolean DEFAULT true NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT preauth_insurer_tariffs_dates_check CHECK (((effective_to IS NULL) OR (effective_from IS NULL) OR (effective_to >= effective_from))),
    CONSTRAINT preauth_insurer_tariffs_negotiated_unit_price_check CHECK ((negotiated_unit_price >= (0)::numeric)),
    CONSTRAINT preauth_insurer_tariffs_one_target CHECK ((((procedure_id IS NOT NULL) AND (catalog_item_id IS NULL)) OR ((procedure_id IS NULL) AND (catalog_item_id IS NOT NULL))))
);


--
-- Name: preauth_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    preauth_id uuid NOT NULL,
    description text NOT NULL,
    quantity integer DEFAULT 1 NOT NULL,
    unit_price numeric(12,2) DEFAULT 0 NOT NULL,
    amount numeric(12,2) DEFAULT 0 NOT NULL,
    category text DEFAULT 'procedure'::text NOT NULL,
    CONSTRAINT preauth_items_category_check CHECK ((category = ANY (ARRAY['procedure'::text, 'laboratory'::text, 'drugs'::text, 'accommodation'::text, 'other'::text])))
);


--
-- Name: preauth_request_number_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.preauth_request_number_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: preauth_submissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_submissions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    preauth_id uuid NOT NULL,
    version_number integer NOT NULL,
    channel text NOT NULL,
    status text DEFAULT 'queued'::text NOT NULL,
    idempotency_key text NOT NULL,
    recipient text,
    external_reference text,
    provider_message text,
    submitted_by uuid,
    submitted_at timestamp with time zone DEFAULT now() NOT NULL,
    completed_at timestamp with time zone,
    retry_count integer DEFAULT 0 NOT NULL,
    facility_id uuid
);


--
-- Name: TABLE preauth_submissions; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.preauth_submissions IS 'Historical request-preparation/handoff records only. External insurer submission execution is disabled.';


--
-- Name: preauth_versions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauth_versions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    preauth_id uuid NOT NULL,
    version_number integer NOT NULL,
    state text NOT NULL,
    snapshot jsonb NOT NULL,
    change_note text,
    edited_by uuid,
    edited_by_name text,
    pdf_url text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: preauthorization_versions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.preauthorization_versions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    preauth_id uuid NOT NULL,
    version_number integer NOT NULL,
    action text DEFAULT 'created'::text NOT NULL,
    snapshot jsonb NOT NULL,
    fingerprint text,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    facility_id uuid
);


--
-- Name: procedure_templates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.procedure_templates (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    template_name text NOT NULL,
    procedure_id uuid,
    diagnosis_code_id uuid,
    items jsonb DEFAULT '[]'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    diagnosis_code_ids uuid[] DEFAULT '{}'::uuid[],
    total_amount numeric(14,2) DEFAULT 0,
    notes text,
    archived boolean DEFAULT false NOT NULL
);


--
-- Name: procedures; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.procedures (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    procedure_name text NOT NULL,
    procedure_code text,
    default_tariff numeric(12,2) DEFAULT 0 NOT NULL,
    description text,
    category text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.profiles (
    id uuid NOT NULL,
    full_name text DEFAULT ''::text NOT NULL,
    email text,
    phone text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: role_permissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.role_permissions (
    role public.app_role NOT NULL,
    permission_key text NOT NULL
);


--
-- Name: security_audit_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.security_audit_log (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    actor_user_id uuid,
    target_user_id uuid,
    action text NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: system_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.system_settings (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    key text NOT NULL,
    value text,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_permission_overrides; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_permission_overrides (
    user_id uuid NOT NULL,
    permission_key text NOT NULL,
    allowed boolean NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_roles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_roles (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    role public.app_role DEFAULT 'viewer'::public.app_role NOT NULL
);


--
-- Name: messages; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.messages (
    topic text NOT NULL,
    extension text NOT NULL,
    payload jsonb,
    event text,
    private boolean DEFAULT false,
    updated_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    inserted_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    binary_payload bytea,
    skip_broadcast boolean DEFAULT false NOT NULL,
    expires_at timestamp without time zone
)
PARTITION BY RANGE (inserted_at);


--
-- Name: messages_2026_12_15; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.messages_2026_12_15 (
    topic text NOT NULL,
    extension text NOT NULL,
    payload jsonb,
    event text,
    private boolean DEFAULT false,
    updated_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    inserted_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    binary_payload bytea,
    skip_broadcast boolean DEFAULT false NOT NULL,
    expires_at timestamp without time zone,
    CONSTRAINT messages_payload_exclusive CHECK (((payload IS NULL) OR (binary_payload IS NULL)))
);


--
-- Name: messages_2026_12_17; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.messages_2026_12_17 (
    topic text NOT NULL,
    extension text NOT NULL,
    payload jsonb,
    event text,
    private boolean DEFAULT false,
    updated_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    inserted_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    binary_payload bytea,
    skip_broadcast boolean DEFAULT false NOT NULL,
    expires_at timestamp without time zone,
    CONSTRAINT messages_payload_exclusive CHECK (((payload IS NULL) OR (binary_payload IS NULL)))
);


--
-- Name: messages_2026_12_18; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.messages_2026_12_18 (
    topic text NOT NULL,
    extension text NOT NULL,
    payload jsonb,
    event text,
    private boolean DEFAULT false,
    updated_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    inserted_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    binary_payload bytea,
    skip_broadcast boolean DEFAULT false NOT NULL,
    expires_at timestamp without time zone,
    CONSTRAINT messages_payload_exclusive CHECK (((payload IS NULL) OR (binary_payload IS NULL)))
);


--
-- Name: messages_2026_12_19; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.messages_2026_12_19 (
    topic text NOT NULL,
    extension text NOT NULL,
    payload jsonb,
    event text,
    private boolean DEFAULT false,
    updated_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    inserted_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    binary_payload bytea,
    skip_broadcast boolean DEFAULT false NOT NULL,
    expires_at timestamp without time zone,
    CONSTRAINT messages_payload_exclusive CHECK (((payload IS NULL) OR (binary_payload IS NULL)))
);


--
-- Name: messages_2026_12_20; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.messages_2026_12_20 (
    topic text NOT NULL,
    extension text NOT NULL,
    payload jsonb,
    event text,
    private boolean DEFAULT false,
    updated_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    inserted_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    binary_payload bytea,
    skip_broadcast boolean DEFAULT false NOT NULL,
    expires_at timestamp without time zone,
    CONSTRAINT messages_payload_exclusive CHECK (((payload IS NULL) OR (binary_payload IS NULL)))
);


--
-- Name: messages_2026_12_21; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.messages_2026_12_21 (
    topic text NOT NULL,
    extension text NOT NULL,
    payload jsonb,
    event text,
    private boolean DEFAULT false,
    updated_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    inserted_at timestamp without time zone DEFAULT timezone('utc'::text, clock_timestamp()) NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    binary_payload bytea,
    skip_broadcast boolean DEFAULT false NOT NULL,
    expires_at timestamp without time zone,
    CONSTRAINT messages_payload_exclusive CHECK (((payload IS NULL) OR (binary_payload IS NULL)))
);


--
-- Name: schema_migrations; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.schema_migrations (
    version bigint NOT NULL,
    inserted_at timestamp(0) without time zone DEFAULT now()
);


--
-- Name: subscription; Type: TABLE; Schema: realtime; Owner: -
--

CREATE TABLE realtime.subscription (
    id bigint NOT NULL,
    subscription_id uuid NOT NULL,
    entity regclass NOT NULL,
    filters realtime.user_defined_filter[] DEFAULT '{}'::realtime.user_defined_filter[] NOT NULL,
    claims jsonb NOT NULL,
    claims_role regrole GENERATED ALWAYS AS (realtime.to_regrole((claims ->> 'role'::text))) STORED NOT NULL,
    created_at timestamp without time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    action_filter text DEFAULT '*'::text,
    selected_columns text[],
    CONSTRAINT subscription_action_filter_check CHECK ((action_filter = ANY (ARRAY['*'::text, 'INSERT'::text, 'UPDATE'::text, 'DELETE'::text])))
);


--
-- Name: subscription_id_seq; Type: SEQUENCE; Schema: realtime; Owner: -
--

ALTER TABLE realtime.subscription ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME realtime.subscription_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: bucket_lifecycle_states; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.bucket_lifecycle_states (
    bucket_id text NOT NULL,
    generation uuid,
    next_run_at timestamp with time zone,
    claim_id uuid,
    claim_until timestamp with time zone,
    continuation jsonb,
    last_started_at timestamp with time zone,
    last_completed_at timestamp with time zone,
    last_success_at timestamp with time zone,
    last_result jsonb,
    failure_count integer DEFAULT 0 NOT NULL,
    last_error jsonb,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT bucket_lifecycle_continuation_object_check CHECK (((continuation IS NULL) OR (jsonb_typeof(continuation) = 'object'::text))),
    CONSTRAINT bucket_lifecycle_failure_count_check CHECK ((failure_count >= 0)),
    CONSTRAINT bucket_lifecycle_last_result_object_check CHECK (((last_result IS NULL) OR (jsonb_typeof(last_result) = 'object'::text))),
    CONSTRAINT bucket_lifecycle_recovery_due_check CHECK (((next_run_at IS NOT NULL) OR (NOT jsonb_path_exists(COALESCE(continuation, '{}'::jsonb), '$."batch"."inFlight"'::jsonpath))))
);


--
-- Name: buckets; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.buckets (
    id text NOT NULL,
    name text NOT NULL,
    owner uuid,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    public boolean DEFAULT false,
    avif_autodetection boolean DEFAULT false,
    file_size_limit bigint,
    allowed_mime_types text[],
    owner_id text,
    type storage.buckettype DEFAULT 'STANDARD'::storage.buckettype NOT NULL,
    versioning_status text DEFAULT 'DISABLED'::text NOT NULL,
    lifecycle_configuration jsonb,
    lifecycle_configuration_generation uuid,
    CONSTRAINT buckets_lifecycle_configuration_pair_check CHECK (((lifecycle_configuration IS NULL) = (lifecycle_configuration_generation IS NULL))),
    CONSTRAINT buckets_lifecycle_configuration_shape_check CHECK (((lifecycle_configuration IS NULL) OR ((jsonb_typeof(lifecycle_configuration) = 'object'::text) AND (lifecycle_configuration ? 'rules'::text) AND
CASE
    WHEN (jsonb_typeof((lifecycle_configuration -> 'rules'::text)) = 'array'::text) THEN ((jsonb_array_length((lifecycle_configuration -> 'rules'::text)) >= 1) AND (jsonb_array_length((lifecycle_configuration -> 'rules'::text)) <= 1000))
    ELSE false
END))),
    CONSTRAINT buckets_lifecycle_configuration_standard_only_check CHECK (((type = 'STANDARD'::storage.buckettype) OR ((lifecycle_configuration IS NULL) AND (lifecycle_configuration_generation IS NULL)))),
    CONSTRAINT buckets_versioning_standard_only_check CHECK (((type = 'STANDARD'::storage.buckettype) OR (versioning_status = 'DISABLED'::text))),
    CONSTRAINT buckets_versioning_status_check CHECK ((versioning_status = ANY (ARRAY['DISABLED'::text, 'ENABLED'::text, 'SUSPENDED'::text])))
);


--
-- Name: COLUMN buckets.owner; Type: COMMENT; Schema: storage; Owner: -
--

COMMENT ON COLUMN storage.buckets.owner IS 'Field is deprecated, use owner_id instead';


--
-- Name: buckets_analytics; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.buckets_analytics (
    name text NOT NULL,
    type storage.buckettype DEFAULT 'ANALYTICS'::storage.buckettype NOT NULL,
    format text DEFAULT 'ICEBERG'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    deleted_at timestamp with time zone
);


--
-- Name: buckets_vectors; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.buckets_vectors (
    id text NOT NULL,
    type storage.buckettype DEFAULT 'VECTOR'::storage.buckettype NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: lifecycle_abandoned_artifacts; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.lifecycle_abandoned_artifacts (
    bucket_id text NOT NULL,
    key text NOT NULL,
    name text NOT NULL,
    version text,
    attempted_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: migrations; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.migrations (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    hash character varying(40) NOT NULL,
    executed_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: objects; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.objects (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    bucket_id text,
    name text,
    owner uuid,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    last_accessed_at timestamp with time zone DEFAULT now(),
    metadata jsonb,
    path_tokens text[] GENERATED ALWAYS AS (string_to_array(name, '/'::text)) STORED,
    version text,
    owner_id text,
    user_metadata jsonb,
    archived_at timestamp with time zone,
    is_delete_marker boolean DEFAULT false NOT NULL,
    is_versioned boolean DEFAULT false NOT NULL
);


--
-- Name: COLUMN objects.owner; Type: COMMENT; Schema: storage; Owner: -
--

COMMENT ON COLUMN storage.objects.owner IS 'Field is deprecated, use owner_id instead';


--
-- Name: s3_multipart_uploads; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.s3_multipart_uploads (
    id text NOT NULL,
    in_progress_size bigint DEFAULT 0 NOT NULL,
    upload_signature text NOT NULL,
    bucket_id text NOT NULL,
    key text NOT NULL COLLATE pg_catalog."C",
    version text NOT NULL,
    owner_id text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    user_metadata jsonb,
    metadata jsonb
);


--
-- Name: s3_multipart_uploads_parts; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.s3_multipart_uploads_parts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    upload_id text NOT NULL,
    size bigint DEFAULT 0 NOT NULL,
    part_number integer NOT NULL,
    bucket_id text NOT NULL,
    key text NOT NULL COLLATE pg_catalog."C",
    etag text NOT NULL,
    owner_id text,
    version text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: vector_indexes; Type: TABLE; Schema: storage; Owner: -
--

CREATE TABLE storage.vector_indexes (
    id text DEFAULT gen_random_uuid() NOT NULL,
    name text NOT NULL COLLATE pg_catalog."C",
    bucket_id text NOT NULL,
    data_type text NOT NULL,
    dimension integer NOT NULL,
    distance_metric text NOT NULL,
    metadata_configuration jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: schema_migrations; Type: TABLE; Schema: supabase_migrations; Owner: -
--

CREATE TABLE supabase_migrations.schema_migrations (
    version text NOT NULL,
    statements text[],
    name text,
    created_by text,
    idempotency_key text,
    rollback text[]
);


--
-- Name: messages_2026_12_15; Type: TABLE ATTACH; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages ATTACH PARTITION realtime.messages_2026_12_15 FOR VALUES FROM ('2026-12-15 00:00:00') TO ('2026-12-16 00:00:00');


--
-- Name: messages_2026_12_17; Type: TABLE ATTACH; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages ATTACH PARTITION realtime.messages_2026_12_17 FOR VALUES FROM ('2026-12-17 00:00:00') TO ('2026-12-18 00:00:00');


--
-- Name: messages_2026_12_18; Type: TABLE ATTACH; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages ATTACH PARTITION realtime.messages_2026_12_18 FOR VALUES FROM ('2026-12-18 00:00:00') TO ('2026-12-19 00:00:00');


--
-- Name: messages_2026_12_19; Type: TABLE ATTACH; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages ATTACH PARTITION realtime.messages_2026_12_19 FOR VALUES FROM ('2026-12-19 00:00:00') TO ('2026-12-20 00:00:00');


--
-- Name: messages_2026_12_20; Type: TABLE ATTACH; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages ATTACH PARTITION realtime.messages_2026_12_20 FOR VALUES FROM ('2026-12-20 00:00:00') TO ('2026-12-21 00:00:00');


--
-- Name: messages_2026_12_21; Type: TABLE ATTACH; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages ATTACH PARTITION realtime.messages_2026_12_21 FOR VALUES FROM ('2026-12-21 00:00:00') TO ('2026-12-22 00:00:00');


--
-- Name: refresh_tokens id; Type: DEFAULT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.refresh_tokens ALTER COLUMN id SET DEFAULT nextval('auth.refresh_tokens_id_seq'::regclass);


--
-- Name: mfa_amr_claims amr_id_pk; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_amr_claims
    ADD CONSTRAINT amr_id_pk PRIMARY KEY (id);


--
-- Name: audit_log_entries audit_log_entries_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.audit_log_entries
    ADD CONSTRAINT audit_log_entries_pkey PRIMARY KEY (id);


--
-- Name: custom_oauth_providers custom_oauth_providers_identifier_key; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.custom_oauth_providers
    ADD CONSTRAINT custom_oauth_providers_identifier_key UNIQUE (identifier);


--
-- Name: custom_oauth_providers custom_oauth_providers_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.custom_oauth_providers
    ADD CONSTRAINT custom_oauth_providers_pkey PRIMARY KEY (id);


--
-- Name: flow_state flow_state_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.flow_state
    ADD CONSTRAINT flow_state_pkey PRIMARY KEY (id);


--
-- Name: identities identities_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.identities
    ADD CONSTRAINT identities_pkey PRIMARY KEY (id);


--
-- Name: identities identities_provider_id_provider_unique; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.identities
    ADD CONSTRAINT identities_provider_id_provider_unique UNIQUE (provider_id, provider);


--
-- Name: instances instances_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.instances
    ADD CONSTRAINT instances_pkey PRIMARY KEY (id);


--
-- Name: mfa_amr_claims mfa_amr_claims_session_id_authentication_method_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_amr_claims
    ADD CONSTRAINT mfa_amr_claims_session_id_authentication_method_pkey UNIQUE (session_id, authentication_method);


--
-- Name: mfa_challenges mfa_challenges_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_challenges
    ADD CONSTRAINT mfa_challenges_pkey PRIMARY KEY (id);


--
-- Name: mfa_factors mfa_factors_last_challenged_at_key; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_factors
    ADD CONSTRAINT mfa_factors_last_challenged_at_key UNIQUE (last_challenged_at);


--
-- Name: mfa_factors mfa_factors_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_factors
    ADD CONSTRAINT mfa_factors_pkey PRIMARY KEY (id);


--
-- Name: mfa_recovery_code_sets mfa_recovery_code_sets_mfa_factor_id_key; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_recovery_code_sets
    ADD CONSTRAINT mfa_recovery_code_sets_mfa_factor_id_key UNIQUE (mfa_factor_id);


--
-- Name: mfa_recovery_code_sets mfa_recovery_code_sets_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_recovery_code_sets
    ADD CONSTRAINT mfa_recovery_code_sets_pkey PRIMARY KEY (id);


--
-- Name: mfa_recovery_code_sets mfa_recovery_code_sets_user_id_key; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_recovery_code_sets
    ADD CONSTRAINT mfa_recovery_code_sets_user_id_key UNIQUE (user_id);


--
-- Name: mfa_recovery_codes mfa_recovery_codes_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_recovery_codes
    ADD CONSTRAINT mfa_recovery_codes_pkey PRIMARY KEY (id);


--
-- Name: oauth_authorizations oauth_authorizations_authorization_code_key; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_authorizations
    ADD CONSTRAINT oauth_authorizations_authorization_code_key UNIQUE (authorization_code);


--
-- Name: oauth_authorizations oauth_authorizations_authorization_id_key; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_authorizations
    ADD CONSTRAINT oauth_authorizations_authorization_id_key UNIQUE (authorization_id);


--
-- Name: oauth_authorizations oauth_authorizations_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_authorizations
    ADD CONSTRAINT oauth_authorizations_pkey PRIMARY KEY (id);


--
-- Name: oauth_client_states oauth_client_states_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_client_states
    ADD CONSTRAINT oauth_client_states_pkey PRIMARY KEY (id);


--
-- Name: oauth_clients oauth_clients_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_clients
    ADD CONSTRAINT oauth_clients_pkey PRIMARY KEY (id);


--
-- Name: oauth_consents oauth_consents_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_consents
    ADD CONSTRAINT oauth_consents_pkey PRIMARY KEY (id);


--
-- Name: oauth_consents oauth_consents_user_client_unique; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_consents
    ADD CONSTRAINT oauth_consents_user_client_unique UNIQUE (user_id, client_id);


--
-- Name: one_time_tokens one_time_tokens_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.one_time_tokens
    ADD CONSTRAINT one_time_tokens_pkey PRIMARY KEY (id);


--
-- Name: refresh_tokens refresh_tokens_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.refresh_tokens
    ADD CONSTRAINT refresh_tokens_pkey PRIMARY KEY (id);


--
-- Name: refresh_tokens refresh_tokens_token_unique; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.refresh_tokens
    ADD CONSTRAINT refresh_tokens_token_unique UNIQUE (token);


--
-- Name: saml_providers saml_providers_entity_id_key; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.saml_providers
    ADD CONSTRAINT saml_providers_entity_id_key UNIQUE (entity_id);


--
-- Name: saml_providers saml_providers_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.saml_providers
    ADD CONSTRAINT saml_providers_pkey PRIMARY KEY (id);


--
-- Name: saml_relay_states saml_relay_states_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.saml_relay_states
    ADD CONSTRAINT saml_relay_states_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: scim_tokens scim_tokens_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.scim_tokens
    ADD CONSTRAINT scim_tokens_pkey PRIMARY KEY (id);


--
-- Name: scim_users scim_users_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.scim_users
    ADD CONSTRAINT scim_users_pkey PRIMARY KEY (id);


--
-- Name: sessions sessions_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.sessions
    ADD CONSTRAINT sessions_pkey PRIMARY KEY (id);


--
-- Name: sso_domains sso_domains_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.sso_domains
    ADD CONSTRAINT sso_domains_pkey PRIMARY KEY (id);


--
-- Name: sso_providers sso_providers_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.sso_providers
    ADD CONSTRAINT sso_providers_pkey PRIMARY KEY (id);


--
-- Name: users users_phone_key; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.users
    ADD CONSTRAINT users_phone_key UNIQUE (phone);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: webauthn_challenges webauthn_challenges_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.webauthn_challenges
    ADD CONSTRAINT webauthn_challenges_pkey PRIMARY KEY (id);


--
-- Name: webauthn_credentials webauthn_credentials_pkey; Type: CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.webauthn_credentials
    ADD CONSTRAINT webauthn_credentials_pkey PRIMARY KEY (id);


--
-- Name: app_permissions app_permissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_permissions
    ADD CONSTRAINT app_permissions_pkey PRIMARY KEY (permission_key);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (id);


--
-- Name: chat_messages chat_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages
    ADD CONSTRAINT chat_messages_pkey PRIMARY KEY (id);


--
-- Name: claims claims_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims
    ADD CONSTRAINT claims_pkey PRIMARY KEY (id);


--
-- Name: claims_settlement_periods claims_settlement_periods_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims_settlement_periods
    ADD CONSTRAINT claims_settlement_periods_pkey PRIMARY KEY (id);


--
-- Name: client_companies client_companies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.client_companies
    ADD CONSTRAINT client_companies_pkey PRIMARY KEY (id);


--
-- Name: diagnosis_codes diagnosis_codes_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.diagnosis_codes
    ADD CONSTRAINT diagnosis_codes_code_key UNIQUE (code);


--
-- Name: diagnosis_codes diagnosis_codes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.diagnosis_codes
    ADD CONSTRAINT diagnosis_codes_pkey PRIMARY KEY (id);


--
-- Name: doctors doctors_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.doctors
    ADD CONSTRAINT doctors_pkey PRIMARY KEY (id);


--
-- Name: facilities facilities_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facilities
    ADD CONSTRAINT facilities_code_key UNIQUE (code);


--
-- Name: facilities facilities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facilities
    ADD CONSTRAINT facilities_pkey PRIMARY KEY (id);


--
-- Name: facility_memberships facility_membership_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facility_memberships
    ADD CONSTRAINT facility_membership_unique UNIQUE (facility_id, user_id);


--
-- Name: facility_memberships facility_memberships_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facility_memberships
    ADD CONSTRAINT facility_memberships_pkey PRIMARY KEY (id);


--
-- Name: insurance_companies insurance_companies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.insurance_companies
    ADD CONSTRAINT insurance_companies_pkey PRIMARY KEY (id);


--
-- Name: ledger_entries ledger_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT ledger_entries_pkey PRIMARY KEY (id);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: patients patients_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT patients_pkey PRIMARY KEY (id);


--
-- Name: payments payments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_pkey PRIMARY KEY (id);


--
-- Name: pre_authorizations pre_authorizations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pre_authorizations
    ADD CONSTRAINT pre_authorizations_pkey PRIMARY KEY (id);


--
-- Name: preauth_catalog_items preauth_catalog_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_catalog_items
    ADD CONSTRAINT preauth_catalog_items_pkey PRIMARY KEY (id);


--
-- Name: preauth_client_suggestions preauth_client_suggestions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_client_suggestions
    ADD CONSTRAINT preauth_client_suggestions_pkey PRIMARY KEY (id);


--
-- Name: preauth_document_registry preauth_document_registry_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_document_registry
    ADD CONSTRAINT preauth_document_registry_pkey PRIMARY KEY (id);


--
-- Name: preauth_document_registry preauth_document_registry_preauth_id_version_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_document_registry
    ADD CONSTRAINT preauth_document_registry_preauth_id_version_number_key UNIQUE (preauth_id, version_number);


--
-- Name: preauth_email_log preauth_email_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_email_log
    ADD CONSTRAINT preauth_email_log_pkey PRIMARY KEY (id);


--
-- Name: preauth_handoff_log preauth_handoff_log_document_id_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_handoff_log
    ADD CONSTRAINT preauth_handoff_log_document_id_idempotency_key_key UNIQUE (document_id, idempotency_key);


--
-- Name: preauth_handoff_log preauth_handoff_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_handoff_log
    ADD CONSTRAINT preauth_handoff_log_pkey PRIMARY KEY (id);


--
-- Name: preauth_insurer_tariffs preauth_insurer_tariffs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_insurer_tariffs
    ADD CONSTRAINT preauth_insurer_tariffs_pkey PRIMARY KEY (id);


--
-- Name: preauth_items preauth_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_items
    ADD CONSTRAINT preauth_items_pkey PRIMARY KEY (id);


--
-- Name: preauth_submissions preauth_submissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_submissions
    ADD CONSTRAINT preauth_submissions_pkey PRIMARY KEY (id);


--
-- Name: preauth_submissions preauth_submissions_preauth_id_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_submissions
    ADD CONSTRAINT preauth_submissions_preauth_id_idempotency_key_key UNIQUE (preauth_id, idempotency_key);


--
-- Name: preauth_versions preauth_versions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_versions
    ADD CONSTRAINT preauth_versions_pkey PRIMARY KEY (id);


--
-- Name: preauthorization_versions preauthorization_versions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauthorization_versions
    ADD CONSTRAINT preauthorization_versions_pkey PRIMARY KEY (id);


--
-- Name: preauthorization_versions preauthorization_versions_preauth_id_version_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauthorization_versions
    ADD CONSTRAINT preauthorization_versions_preauth_id_version_number_key UNIQUE (preauth_id, version_number);


--
-- Name: procedure_templates procedure_templates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.procedure_templates
    ADD CONSTRAINT procedure_templates_pkey PRIMARY KEY (id);


--
-- Name: procedures procedures_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.procedures
    ADD CONSTRAINT procedures_pkey PRIMARY KEY (id);


--
-- Name: procedures procedures_procedure_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.procedures
    ADD CONSTRAINT procedures_procedure_code_key UNIQUE (procedure_code);


--
-- Name: profiles profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_pkey PRIMARY KEY (id);


--
-- Name: role_permissions role_permissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.role_permissions
    ADD CONSTRAINT role_permissions_pkey PRIMARY KEY (role, permission_key);


--
-- Name: security_audit_log security_audit_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.security_audit_log
    ADD CONSTRAINT security_audit_log_pkey PRIMARY KEY (id);


--
-- Name: system_settings system_settings_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_settings
    ADD CONSTRAINT system_settings_key_key UNIQUE (key);


--
-- Name: system_settings system_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.system_settings
    ADD CONSTRAINT system_settings_pkey PRIMARY KEY (id);


--
-- Name: user_permission_overrides user_permission_overrides_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_permission_overrides
    ADD CONSTRAINT user_permission_overrides_pkey PRIMARY KEY (user_id, permission_key);


--
-- Name: user_roles user_roles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_roles
    ADD CONSTRAINT user_roles_pkey PRIMARY KEY (id);


--
-- Name: user_roles user_roles_user_id_role_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_roles
    ADD CONSTRAINT user_roles_user_id_role_key UNIQUE (user_id, role);


--
-- Name: withholding_tax withholding_tax_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.withholding_tax
    ADD CONSTRAINT withholding_tax_pkey PRIMARY KEY (id);


--
-- Name: messages messages_pkey; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages
    ADD CONSTRAINT messages_pkey PRIMARY KEY (id, inserted_at);


--
-- Name: messages_2026_12_15 messages_2026_12_15_pkey; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages_2026_12_15
    ADD CONSTRAINT messages_2026_12_15_pkey PRIMARY KEY (id, inserted_at);


--
-- Name: messages_2026_12_17 messages_2026_12_17_pkey; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages_2026_12_17
    ADD CONSTRAINT messages_2026_12_17_pkey PRIMARY KEY (id, inserted_at);


--
-- Name: messages_2026_12_18 messages_2026_12_18_pkey; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages_2026_12_18
    ADD CONSTRAINT messages_2026_12_18_pkey PRIMARY KEY (id, inserted_at);


--
-- Name: messages_2026_12_19 messages_2026_12_19_pkey; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages_2026_12_19
    ADD CONSTRAINT messages_2026_12_19_pkey PRIMARY KEY (id, inserted_at);


--
-- Name: messages_2026_12_20 messages_2026_12_20_pkey; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages_2026_12_20
    ADD CONSTRAINT messages_2026_12_20_pkey PRIMARY KEY (id, inserted_at);


--
-- Name: messages_2026_12_21 messages_2026_12_21_pkey; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.messages_2026_12_21
    ADD CONSTRAINT messages_2026_12_21_pkey PRIMARY KEY (id, inserted_at);


--
-- Name: messages messages_payload_exclusive; Type: CHECK CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE realtime.messages
    ADD CONSTRAINT messages_payload_exclusive CHECK (((payload IS NULL) OR (binary_payload IS NULL))) NOT VALID;


--
-- Name: subscription pk_subscription; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.subscription
    ADD CONSTRAINT pk_subscription PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: realtime; Owner: -
--

ALTER TABLE ONLY realtime.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: bucket_lifecycle_states bucket_lifecycle_states_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.bucket_lifecycle_states
    ADD CONSTRAINT bucket_lifecycle_states_pkey PRIMARY KEY (bucket_id);


--
-- Name: buckets_analytics buckets_analytics_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.buckets_analytics
    ADD CONSTRAINT buckets_analytics_pkey PRIMARY KEY (id);


--
-- Name: buckets buckets_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.buckets
    ADD CONSTRAINT buckets_pkey PRIMARY KEY (id);


--
-- Name: buckets_vectors buckets_vectors_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.buckets_vectors
    ADD CONSTRAINT buckets_vectors_pkey PRIMARY KEY (id);


--
-- Name: lifecycle_abandoned_artifacts lifecycle_abandoned_artifacts_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.lifecycle_abandoned_artifacts
    ADD CONSTRAINT lifecycle_abandoned_artifacts_pkey PRIMARY KEY (bucket_id, key);


--
-- Name: migrations migrations_name_key; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.migrations
    ADD CONSTRAINT migrations_name_key UNIQUE (name);


--
-- Name: migrations migrations_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.migrations
    ADD CONSTRAINT migrations_pkey PRIMARY KEY (id);


--
-- Name: objects objects_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.objects
    ADD CONSTRAINT objects_pkey PRIMARY KEY (id);


--
-- Name: s3_multipart_uploads_parts s3_multipart_uploads_parts_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.s3_multipart_uploads_parts
    ADD CONSTRAINT s3_multipart_uploads_parts_pkey PRIMARY KEY (id);


--
-- Name: s3_multipart_uploads s3_multipart_uploads_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.s3_multipart_uploads
    ADD CONSTRAINT s3_multipart_uploads_pkey PRIMARY KEY (id);


--
-- Name: vector_indexes vector_indexes_pkey; Type: CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.vector_indexes
    ADD CONSTRAINT vector_indexes_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_idempotency_key_key; Type: CONSTRAINT; Schema: supabase_migrations; Owner: -
--

ALTER TABLE ONLY supabase_migrations.schema_migrations
    ADD CONSTRAINT schema_migrations_idempotency_key_key UNIQUE (idempotency_key);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: supabase_migrations; Owner: -
--

ALTER TABLE ONLY supabase_migrations.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: audit_logs_instance_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX audit_logs_instance_id_idx ON auth.audit_log_entries USING btree (instance_id);


--
-- Name: confirmation_token_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX confirmation_token_idx ON auth.users USING btree (confirmation_token) WHERE ((confirmation_token)::text !~ '^[0-9 ]*$'::text);


--
-- Name: custom_oauth_providers_created_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX custom_oauth_providers_created_at_idx ON auth.custom_oauth_providers USING btree (created_at);


--
-- Name: custom_oauth_providers_enabled_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX custom_oauth_providers_enabled_idx ON auth.custom_oauth_providers USING btree (enabled);


--
-- Name: custom_oauth_providers_identifier_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX custom_oauth_providers_identifier_idx ON auth.custom_oauth_providers USING btree (identifier);


--
-- Name: custom_oauth_providers_provider_type_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX custom_oauth_providers_provider_type_idx ON auth.custom_oauth_providers USING btree (provider_type);


--
-- Name: email_change_token_current_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX email_change_token_current_idx ON auth.users USING btree (email_change_token_current) WHERE ((email_change_token_current)::text !~ '^[0-9 ]*$'::text);


--
-- Name: email_change_token_new_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX email_change_token_new_idx ON auth.users USING btree (email_change_token_new) WHERE ((email_change_token_new)::text !~ '^[0-9 ]*$'::text);


--
-- Name: factor_id_created_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX factor_id_created_at_idx ON auth.mfa_factors USING btree (user_id, created_at);


--
-- Name: flow_state_created_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX flow_state_created_at_idx ON auth.flow_state USING btree (created_at DESC);


--
-- Name: identities_email_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX identities_email_idx ON auth.identities USING btree (email text_pattern_ops);


--
-- Name: INDEX identities_email_idx; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON INDEX auth.identities_email_idx IS 'Auth: Ensures indexed queries on the email column';


--
-- Name: identities_user_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX identities_user_id_idx ON auth.identities USING btree (user_id);


--
-- Name: idx_auth_code; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX idx_auth_code ON auth.flow_state USING btree (auth_code);


--
-- Name: idx_oauth_client_states_created_at; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX idx_oauth_client_states_created_at ON auth.oauth_client_states USING btree (created_at);


--
-- Name: idx_user_id_auth_method; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX idx_user_id_auth_method ON auth.flow_state USING btree (user_id, authentication_method);


--
-- Name: idx_users_created_at_desc; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX idx_users_created_at_desc ON auth.users USING btree (created_at DESC);


--
-- Name: idx_users_email; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX idx_users_email ON auth.users USING btree (email);


--
-- Name: idx_users_last_sign_in_at_desc; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX idx_users_last_sign_in_at_desc ON auth.users USING btree (last_sign_in_at DESC);


--
-- Name: idx_users_name; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX idx_users_name ON auth.users USING btree (((raw_user_meta_data ->> 'name'::text))) WHERE ((raw_user_meta_data ->> 'name'::text) IS NOT NULL);


--
-- Name: mfa_challenge_created_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX mfa_challenge_created_at_idx ON auth.mfa_challenges USING btree (created_at DESC);


--
-- Name: mfa_factors_user_friendly_name_unique; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX mfa_factors_user_friendly_name_unique ON auth.mfa_factors USING btree (friendly_name, user_id) WHERE (TRIM(BOTH FROM friendly_name) <> ''::text);


--
-- Name: mfa_factors_user_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX mfa_factors_user_id_idx ON auth.mfa_factors USING btree (user_id);


--
-- Name: mfa_recovery_codes_set_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX mfa_recovery_codes_set_id_idx ON auth.mfa_recovery_codes USING btree (mfa_recovery_code_set_id);


--
-- Name: oauth_auth_pending_exp_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX oauth_auth_pending_exp_idx ON auth.oauth_authorizations USING btree (expires_at) WHERE (status = 'pending'::auth.oauth_authorization_status);


--
-- Name: oauth_clients_deleted_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX oauth_clients_deleted_at_idx ON auth.oauth_clients USING btree (deleted_at);


--
-- Name: oauth_consents_active_client_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX oauth_consents_active_client_idx ON auth.oauth_consents USING btree (client_id) WHERE (revoked_at IS NULL);


--
-- Name: oauth_consents_active_user_client_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX oauth_consents_active_user_client_idx ON auth.oauth_consents USING btree (user_id, client_id) WHERE (revoked_at IS NULL);


--
-- Name: oauth_consents_user_order_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX oauth_consents_user_order_idx ON auth.oauth_consents USING btree (user_id, granted_at DESC);


--
-- Name: one_time_tokens_link_token_hash_hash_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX one_time_tokens_link_token_hash_hash_idx ON auth.one_time_tokens USING hash (link_token_hash);


--
-- Name: one_time_tokens_relates_to_hash_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX one_time_tokens_relates_to_hash_idx ON auth.one_time_tokens USING hash (relates_to);


--
-- Name: one_time_tokens_token_hash_hash_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX one_time_tokens_token_hash_hash_idx ON auth.one_time_tokens USING hash (token_hash);


--
-- Name: one_time_tokens_user_id_token_type_key; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX one_time_tokens_user_id_token_type_key ON auth.one_time_tokens USING btree (user_id, token_type);


--
-- Name: reauthentication_token_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX reauthentication_token_idx ON auth.users USING btree (reauthentication_token) WHERE ((reauthentication_token)::text !~ '^[0-9 ]*$'::text);


--
-- Name: recovery_token_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX recovery_token_idx ON auth.users USING btree (recovery_token) WHERE ((recovery_token)::text !~ '^[0-9 ]*$'::text);


--
-- Name: refresh_tokens_instance_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX refresh_tokens_instance_id_idx ON auth.refresh_tokens USING btree (instance_id);


--
-- Name: refresh_tokens_instance_id_user_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX refresh_tokens_instance_id_user_id_idx ON auth.refresh_tokens USING btree (instance_id, user_id);


--
-- Name: refresh_tokens_parent_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX refresh_tokens_parent_idx ON auth.refresh_tokens USING btree (parent);


--
-- Name: refresh_tokens_session_id_revoked_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX refresh_tokens_session_id_revoked_idx ON auth.refresh_tokens USING btree (session_id, revoked);


--
-- Name: refresh_tokens_updated_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX refresh_tokens_updated_at_idx ON auth.refresh_tokens USING btree (updated_at DESC);


--
-- Name: saml_providers_sso_provider_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX saml_providers_sso_provider_id_idx ON auth.saml_providers USING btree (sso_provider_id);


--
-- Name: saml_relay_states_created_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX saml_relay_states_created_at_idx ON auth.saml_relay_states USING btree (created_at DESC);


--
-- Name: saml_relay_states_for_email_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX saml_relay_states_for_email_idx ON auth.saml_relay_states USING btree (for_email);


--
-- Name: saml_relay_states_sso_provider_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX saml_relay_states_sso_provider_id_idx ON auth.saml_relay_states USING btree (sso_provider_id);


--
-- Name: scim_tokens_expires_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_tokens_expires_at_idx ON auth.scim_tokens USING btree (expires_at);


--
-- Name: scim_tokens_revoked_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_tokens_revoked_at_idx ON auth.scim_tokens USING btree (revoked_at);


--
-- Name: scim_tokens_sso_provider_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_tokens_sso_provider_id_idx ON auth.scim_tokens USING btree (sso_provider_id);


--
-- Name: scim_tokens_token_hash_key; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX scim_tokens_token_hash_key ON auth.scim_tokens USING btree (token_hash);


--
-- Name: scim_users_created_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_users_created_at_idx ON auth.scim_users USING btree (sso_provider_id, created_at, id) WHERE (deleted_at IS NULL);


--
-- Name: scim_users_deleted_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_users_deleted_at_idx ON auth.scim_users USING btree (deleted_at);


--
-- Name: scim_users_external_id_key; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX scim_users_external_id_key ON auth.scim_users USING btree (sso_provider_id, external_id) WHERE ((external_id IS NOT NULL) AND (deleted_at IS NULL));


--
-- Name: scim_users_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_users_id_idx ON auth.scim_users USING btree (sso_provider_id, id) WHERE (deleted_at IS NULL);


--
-- Name: scim_users_sso_provider_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_users_sso_provider_id_idx ON auth.scim_users USING btree (sso_provider_id);


--
-- Name: scim_users_updated_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_users_updated_at_idx ON auth.scim_users USING btree (sso_provider_id, updated_at, id) WHERE (deleted_at IS NULL);


--
-- Name: scim_users_user_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_users_user_id_idx ON auth.scim_users USING btree (user_id);


--
-- Name: scim_users_user_name_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX scim_users_user_name_idx ON auth.scim_users USING btree (sso_provider_id, user_name COLLATE "C", id) WHERE (deleted_at IS NULL);


--
-- Name: scim_users_user_name_key; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX scim_users_user_name_key ON auth.scim_users USING btree (sso_provider_id, user_name) WHERE (deleted_at IS NULL);


--
-- Name: sessions_not_after_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX sessions_not_after_idx ON auth.sessions USING btree (not_after DESC);


--
-- Name: sessions_oauth_client_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX sessions_oauth_client_id_idx ON auth.sessions USING btree (oauth_client_id);


--
-- Name: sessions_user_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX sessions_user_id_idx ON auth.sessions USING btree (user_id);


--
-- Name: sso_domains_domain_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX sso_domains_domain_idx ON auth.sso_domains USING btree (lower(domain));


--
-- Name: sso_domains_sso_provider_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX sso_domains_sso_provider_id_idx ON auth.sso_domains USING btree (sso_provider_id);


--
-- Name: sso_providers_resource_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX sso_providers_resource_id_idx ON auth.sso_providers USING btree (lower(resource_id));


--
-- Name: sso_providers_resource_id_pattern_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX sso_providers_resource_id_pattern_idx ON auth.sso_providers USING btree (resource_id text_pattern_ops);


--
-- Name: unique_phone_factor_per_user; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX unique_phone_factor_per_user ON auth.mfa_factors USING btree (user_id, phone);


--
-- Name: user_id_created_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX user_id_created_at_idx ON auth.sessions USING btree (user_id, created_at);


--
-- Name: users_email_partial_key; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX users_email_partial_key ON auth.users USING btree (email) WHERE (is_sso_user = false);


--
-- Name: INDEX users_email_partial_key; Type: COMMENT; Schema: auth; Owner: -
--

COMMENT ON INDEX auth.users_email_partial_key IS 'Auth: A partial unique index that applies only when is_sso_user is false';


--
-- Name: users_instance_id_email_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX users_instance_id_email_idx ON auth.users USING btree (instance_id, lower((email)::text));


--
-- Name: users_instance_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX users_instance_id_idx ON auth.users USING btree (instance_id);


--
-- Name: users_is_anonymous_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX users_is_anonymous_idx ON auth.users USING btree (is_anonymous);


--
-- Name: webauthn_challenges_expires_at_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX webauthn_challenges_expires_at_idx ON auth.webauthn_challenges USING btree (expires_at);


--
-- Name: webauthn_challenges_user_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX webauthn_challenges_user_id_idx ON auth.webauthn_challenges USING btree (user_id);


--
-- Name: webauthn_credentials_credential_id_key; Type: INDEX; Schema: auth; Owner: -
--

CREATE UNIQUE INDEX webauthn_credentials_credential_id_key ON auth.webauthn_credentials USING btree (credential_id);


--
-- Name: webauthn_credentials_user_id_idx; Type: INDEX; Schema: auth; Owner: -
--

CREATE INDEX webauthn_credentials_user_id_idx ON auth.webauthn_credentials USING btree (user_id);


--
-- Name: claims_preauth_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_preauth_id_idx ON public.claims USING btree (preauth_id);


--
-- Name: claims_settlement_period_facility_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_settlement_period_facility_idx ON public.claims_settlement_periods USING btree (facility_id, period_start DESC);


--
-- Name: claims_settlement_period_identity_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX claims_settlement_period_identity_idx ON public.claims_settlement_periods USING btree (facility_id, insurance_company_id, period_start, period_end);


--
-- Name: claims_settlement_period_insurer_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_settlement_period_insurer_idx ON public.claims_settlement_periods USING btree (facility_id, insurance_company_id, period_start DESC);


--
-- Name: claims_settlement_periods_confirmed_by_fk_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_settlement_periods_confirmed_by_fk_idx ON public.claims_settlement_periods USING btree (confirmed_by);


--
-- Name: claims_settlement_periods_created_by_fk_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_settlement_periods_created_by_fk_idx ON public.claims_settlement_periods USING btree (created_by);


--
-- Name: claims_settlement_periods_facility_fk_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_settlement_periods_facility_fk_idx ON public.claims_settlement_periods USING btree (facility_id);


--
-- Name: claims_settlement_periods_insurance_company_fk_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_settlement_periods_insurance_company_fk_idx ON public.claims_settlement_periods USING btree (insurance_company_id);


--
-- Name: claims_settlement_status_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_settlement_status_idx ON public.claims_settlement_periods USING btree (facility_id, settlement_status, period_start DESC);


--
-- Name: client_companies_insurance_company_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX client_companies_insurance_company_id_idx ON public.client_companies USING btree (insurance_company_id);


--
-- Name: facility_memberships_facility_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX facility_memberships_facility_idx ON public.facility_memberships USING btree (facility_id, status);


--
-- Name: facility_memberships_user_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX facility_memberships_user_idx ON public.facility_memberships USING btree (user_id, status);


--
-- Name: idx_audit_logs_changed_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_audit_logs_changed_at ON public.audit_logs USING btree (changed_at DESC);


--
-- Name: idx_audit_logs_record_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_audit_logs_record_id ON public.audit_logs USING btree (record_id);


--
-- Name: idx_audit_logs_table; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_audit_logs_table ON public.audit_logs USING btree (table_name);


--
-- Name: idx_catalog_fts; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_catalog_fts ON public.preauth_catalog_items USING gin (to_tsvector('simple'::regconfig, ((COALESCE(item_name, ''::text) || ' '::text) || COALESCE(category, ''::text))));


--
-- Name: idx_chat_broadcast; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_broadcast ON public.chat_messages USING btree (is_broadcast, created_at DESC);


--
-- Name: idx_chat_recipient; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_recipient ON public.chat_messages USING btree (recipient_id);


--
-- Name: idx_chat_sender; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_sender ON public.chat_messages USING btree (sender_id);


--
-- Name: idx_chat_thread; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_thread ON public.chat_messages USING btree (thread_key);


--
-- Name: idx_claims_insurance_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claims_insurance_status ON public.claims USING btree (insurance_company_id, status);


--
-- Name: idx_claims_submitted_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claims_submitted_at ON public.claims USING btree (submitted_at);


--
-- Name: idx_diagnosis_fts; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_diagnosis_fts ON public.diagnosis_codes USING gin (to_tsvector('simple'::regconfig, ((((COALESCE(code, ''::text) || ' '::text) || COALESCE(description, ''::text)) || ' '::text) || COALESCE(category, ''::text))));


--
-- Name: idx_doctors_fts; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_doctors_fts ON public.doctors USING gin (to_tsvector('simple'::regconfig, ((((((COALESCE(doctor_name, ''::text) || ' '::text) || COALESCE(specialty, ''::text)) || ' '::text) || COALESCE(hospital, ''::text)) || ' '::text) || COALESCE(contact, ''::text))));


--
-- Name: idx_insurers_fts; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_insurers_fts ON public.insurance_companies USING gin (to_tsvector('simple'::regconfig, ((((COALESCE(company_name, ''::text) || ' '::text) || COALESCE(contact_person, ''::text)) || ' '::text) || COALESCE(email, ''::text))));


--
-- Name: idx_patients_fts; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_patients_fts ON public.patients USING gin (to_tsvector('simple'::regconfig, ((((COALESCE(patient_name, ''::text) || ' '::text) || COALESCE(phone, ''::text)) || ' '::text) || COALESCE(membership_number, ''::text))));


--
-- Name: idx_pre_authorizations_duplicate_signature; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_pre_authorizations_duplicate_signature ON public.pre_authorizations USING btree (duplicate_signature) WHERE (duplicate_signature IS NOT NULL);


--
-- Name: idx_pre_authorizations_request_number; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_pre_authorizations_request_number ON public.pre_authorizations USING btree (request_number);


--
-- Name: idx_preauth_catalog_items_archived; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_catalog_items_archived ON public.preauth_catalog_items USING btree (archived);


--
-- Name: idx_preauth_document_registry_created_by; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_document_registry_created_by ON public.preauth_document_registry USING btree (created_by);


--
-- Name: idx_preauth_document_registry_facility_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_document_registry_facility_created ON public.preauth_document_registry USING btree (facility_id, created_at DESC);


--
-- Name: idx_preauth_document_registry_preauth; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_document_registry_preauth ON public.preauth_document_registry USING btree (preauth_id, version_number DESC);


--
-- Name: idx_preauth_email_log_preauth; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_email_log_preauth ON public.preauth_email_log USING btree (preauth_id, created_at DESC);


--
-- Name: idx_preauth_handoff_log_facility_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_handoff_log_facility_created ON public.preauth_handoff_log USING btree (facility_id, created_at DESC);


--
-- Name: idx_preauth_handoff_log_preauth_version; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_handoff_log_preauth_version ON public.preauth_handoff_log USING btree (preauth_id, version_number DESC);


--
-- Name: idx_preauth_handoff_log_prepared_by; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_handoff_log_prepared_by ON public.preauth_handoff_log USING btree (prepared_by);


--
-- Name: idx_preauth_insurer; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_insurer ON public.pre_authorizations USING btree (insurance_company_id);


--
-- Name: idx_preauth_insurer_tariffs_lookup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_insurer_tariffs_lookup ON public.preauth_insurer_tariffs USING btree (insurance_company_id, is_active, effective_from, effective_to);


--
-- Name: idx_preauth_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_status ON public.pre_authorizations USING btree (status);


--
-- Name: idx_preauth_versions_preauth; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_preauth_versions_preauth ON public.preauth_versions USING btree (preauth_id, version_number DESC);


--
-- Name: idx_procedures_fts; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_procedures_fts ON public.procedures USING gin (to_tsvector('simple'::regconfig, ((((COALESCE(procedure_name, ''::text) || ' '::text) || COALESCE(procedure_code, ''::text)) || ' '::text) || COALESCE(category, ''::text))));


--
-- Name: idx_templates_fts; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_templates_fts ON public.procedure_templates USING gin (to_tsvector('simple'::regconfig, ((COALESCE(template_name, ''::text) || ' '::text) || COALESCE(notes, ''::text))));


--
-- Name: ledger_entries_insurance_company_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ledger_entries_insurance_company_id_idx ON public.ledger_entries USING btree (insurance_company_id);


--
-- Name: notifications_user_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX notifications_user_id_idx ON public.notifications USING btree (user_id);


--
-- Name: patients_client_company_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX patients_client_company_id_idx ON public.patients USING btree (client_company_id);


--
-- Name: patients_insurance_company_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX patients_insurance_company_id_idx ON public.patients USING btree (insurance_company_id);


--
-- Name: payments_claim_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX payments_claim_id_idx ON public.payments USING btree (claim_id);


--
-- Name: payments_insurance_company_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX payments_insurance_company_id_idx ON public.payments USING btree (insurance_company_id);


--
-- Name: pre_authorizations_created_by_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX pre_authorizations_created_by_idx ON public.pre_authorizations USING btree (created_by);


--
-- Name: pre_authorizations_dedup_fingerprint_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX pre_authorizations_dedup_fingerprint_idx ON public.pre_authorizations USING btree (dedup_fingerprint);


--
-- Name: pre_authorizations_doctor_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX pre_authorizations_doctor_id_idx ON public.pre_authorizations USING btree (doctor_id);


--
-- Name: pre_authorizations_facility_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX pre_authorizations_facility_id_idx ON public.pre_authorizations USING btree (facility_id);


--
-- Name: pre_authorizations_patient_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX pre_authorizations_patient_id_idx ON public.pre_authorizations USING btree (patient_id);


--
-- Name: pre_authorizations_procedure_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX pre_authorizations_procedure_id_idx ON public.pre_authorizations USING btree (procedure_id);


--
-- Name: preauth_client_suggestions_created_by_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_client_suggestions_created_by_idx ON public.preauth_client_suggestions USING btree (created_by);


--
-- Name: preauth_client_suggestions_facility_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_client_suggestions_facility_id_idx ON public.preauth_client_suggestions USING btree (facility_id);


--
-- Name: preauth_client_suggestions_facility_identity_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX preauth_client_suggestions_facility_identity_idx ON public.preauth_client_suggestions USING btree (facility_id, normalized_name, COALESCE(membership_number, ''::text), COALESCE(phone, ''::text));


--
-- Name: preauth_client_suggestions_identity_uidx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX preauth_client_suggestions_identity_uidx ON public.preauth_client_suggestions USING btree (normalized_name, membership_number, phone);


--
-- Name: preauth_client_suggestions_last_used_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_client_suggestions_last_used_idx ON public.preauth_client_suggestions USING btree (last_used_at DESC);


--
-- Name: preauth_client_suggestions_name_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_client_suggestions_name_idx ON public.preauth_client_suggestions USING btree (normalized_name);


--
-- Name: preauth_client_suggestions_source_patient_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_client_suggestions_source_patient_id_idx ON public.preauth_client_suggestions USING btree (source_patient_id);


--
-- Name: preauth_email_log_attempted_by_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_email_log_attempted_by_idx ON public.preauth_email_log USING btree (attempted_by);


--
-- Name: preauth_insurer_tariffs_catalog_item_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_insurer_tariffs_catalog_item_id_idx ON public.preauth_insurer_tariffs USING btree (catalog_item_id);


--
-- Name: preauth_insurer_tariffs_created_by_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_insurer_tariffs_created_by_idx ON public.preauth_insurer_tariffs USING btree (created_by);


--
-- Name: preauth_insurer_tariffs_procedure_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_insurer_tariffs_procedure_id_idx ON public.preauth_insurer_tariffs USING btree (procedure_id);


--
-- Name: preauth_items_preauth_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_items_preauth_id_idx ON public.preauth_items USING btree (preauth_id);


--
-- Name: preauth_submissions_facility_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_submissions_facility_id_idx ON public.preauth_submissions USING btree (facility_id);


--
-- Name: preauth_submissions_lookup_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_submissions_lookup_idx ON public.preauth_submissions USING btree (preauth_id, submitted_at DESC);


--
-- Name: preauth_submissions_submitted_by_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_submissions_submitted_by_idx ON public.preauth_submissions USING btree (submitted_by);


--
-- Name: preauth_versions_edited_by_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_versions_edited_by_idx ON public.preauth_versions USING btree (edited_by);


--
-- Name: preauth_versions_lookup_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauth_versions_lookup_idx ON public.preauthorization_versions USING btree (preauth_id, version_number DESC);


--
-- Name: preauth_versions_preauth_version_uidx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX preauth_versions_preauth_version_uidx ON public.preauth_versions USING btree (preauth_id, version_number);


--
-- Name: preauthorization_versions_created_by_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauthorization_versions_created_by_idx ON public.preauthorization_versions USING btree (created_by);


--
-- Name: preauthorization_versions_facility_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX preauthorization_versions_facility_id_idx ON public.preauthorization_versions USING btree (facility_id);


--
-- Name: procedure_templates_diagnosis_code_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX procedure_templates_diagnosis_code_id_idx ON public.procedure_templates USING btree (diagnosis_code_id);


--
-- Name: procedure_templates_procedure_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX procedure_templates_procedure_id_idx ON public.procedure_templates USING btree (procedure_id);


--
-- Name: role_permissions_permission_key_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX role_permissions_permission_key_idx ON public.role_permissions USING btree (permission_key);


--
-- Name: security_audit_log_actor_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX security_audit_log_actor_idx ON public.security_audit_log USING btree (actor_user_id, created_at DESC);


--
-- Name: security_audit_log_created_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX security_audit_log_created_at_idx ON public.security_audit_log USING btree (created_at DESC);


--
-- Name: security_audit_log_target_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX security_audit_log_target_idx ON public.security_audit_log USING btree (target_user_id, created_at DESC);


--
-- Name: uq_pre_authorizations_request_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_pre_authorizations_request_number ON public.pre_authorizations USING btree (request_number) WHERE (request_number IS NOT NULL);


--
-- Name: uq_preauth_insurer_tariffs_catalog; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_preauth_insurer_tariffs_catalog ON public.preauth_insurer_tariffs USING btree (insurance_company_id, catalog_item_id, COALESCE(effective_from, '1900-01-01'::date)) WHERE (catalog_item_id IS NOT NULL);


--
-- Name: uq_preauth_insurer_tariffs_procedure; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_preauth_insurer_tariffs_procedure ON public.preauth_insurer_tariffs USING btree (insurance_company_id, procedure_id, COALESCE(effective_from, '1900-01-01'::date)) WHERE (procedure_id IS NOT NULL);


--
-- Name: user_permission_overrides_permission_key_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX user_permission_overrides_permission_key_idx ON public.user_permission_overrides USING btree (permission_key);


--
-- Name: withholding_tax_insurance_company_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX withholding_tax_insurance_company_id_idx ON public.withholding_tax USING btree (insurance_company_id);


--
-- Name: ix_realtime_subscription_entity; Type: INDEX; Schema: realtime; Owner: -
--

CREATE INDEX ix_realtime_subscription_entity ON realtime.subscription USING btree (entity);


--
-- Name: messages_replay_index; Type: INDEX; Schema: realtime; Owner: -
--

CREATE INDEX messages_replay_index ON ONLY realtime.messages USING btree (topic, inserted_at DESC, COALESCE(expires_at, 'infinity'::timestamp without time zone)) WHERE ((extension = 'broadcast'::text) AND (private = true));


--
-- Name: messages_2026_12_15_topic_inserted_at_coalesce_idx; Type: INDEX; Schema: realtime; Owner: -
--

CREATE INDEX messages_2026_12_15_topic_inserted_at_coalesce_idx ON realtime.messages_2026_12_15 USING btree (topic, inserted_at DESC, COALESCE(expires_at, 'infinity'::timestamp without time zone)) WHERE ((extension = 'broadcast'::text) AND (private = true));


--
-- Name: messages_2026_12_17_topic_inserted_at_coalesce_idx; Type: INDEX; Schema: realtime; Owner: -
--

CREATE INDEX messages_2026_12_17_topic_inserted_at_coalesce_idx ON realtime.messages_2026_12_17 USING btree (topic, inserted_at DESC, COALESCE(expires_at, 'infinity'::timestamp without time zone)) WHERE ((extension = 'broadcast'::text) AND (private = true));


--
-- Name: messages_2026_12_18_topic_inserted_at_coalesce_idx; Type: INDEX; Schema: realtime; Owner: -
--

CREATE INDEX messages_2026_12_18_topic_inserted_at_coalesce_idx ON realtime.messages_2026_12_18 USING btree (topic, inserted_at DESC, COALESCE(expires_at, 'infinity'::timestamp without time zone)) WHERE ((extension = 'broadcast'::text) AND (private = true));


--
-- Name: messages_2026_12_19_topic_inserted_at_coalesce_idx; Type: INDEX; Schema: realtime; Owner: -
--

CREATE INDEX messages_2026_12_19_topic_inserted_at_coalesce_idx ON realtime.messages_2026_12_19 USING btree (topic, inserted_at DESC, COALESCE(expires_at, 'infinity'::timestamp without time zone)) WHERE ((extension = 'broadcast'::text) AND (private = true));


--
-- Name: messages_2026_12_20_topic_inserted_at_coalesce_idx; Type: INDEX; Schema: realtime; Owner: -
--

CREATE INDEX messages_2026_12_20_topic_inserted_at_coalesce_idx ON realtime.messages_2026_12_20 USING btree (topic, inserted_at DESC, COALESCE(expires_at, 'infinity'::timestamp without time zone)) WHERE ((extension = 'broadcast'::text) AND (private = true));


--
-- Name: messages_2026_12_21_topic_inserted_at_coalesce_idx; Type: INDEX; Schema: realtime; Owner: -
--

CREATE INDEX messages_2026_12_21_topic_inserted_at_coalesce_idx ON realtime.messages_2026_12_21 USING btree (topic, inserted_at DESC, COALESCE(expires_at, 'infinity'::timestamp without time zone)) WHERE ((extension = 'broadcast'::text) AND (private = true));


--
-- Name: subscription_subscription_id_entity_filters_hash_key; Type: INDEX; Schema: realtime; Owner: -
--

CREATE UNIQUE INDEX subscription_subscription_id_entity_filters_hash_key ON realtime.subscription USING btree (subscription_id, entity, realtime.filters_hash(filters), action_filter, COALESCE(selected_columns, '{}'::text[]));


--
-- Name: bname; Type: INDEX; Schema: storage; Owner: -
--

CREATE UNIQUE INDEX bname ON storage.buckets USING btree (name);


--
-- Name: bucket_lifecycle_states_due_idx; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX bucket_lifecycle_states_due_idx ON storage.bucket_lifecycle_states USING btree (next_run_at, bucket_id) WHERE (next_run_at IS NOT NULL);


--
-- Name: buckets_analytics_unique_name_idx; Type: INDEX; Schema: storage; Owner: -
--

CREATE UNIQUE INDEX buckets_analytics_unique_name_idx ON storage.buckets_analytics USING btree (name) WHERE (deleted_at IS NULL);


--
-- Name: idx_multipart_uploads_list; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX idx_multipart_uploads_list ON storage.s3_multipart_uploads USING btree (bucket_id, key, created_at);


--
-- Name: idx_multipart_uploads_parts_upload_part; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX idx_multipart_uploads_parts_upload_part ON storage.s3_multipart_uploads_parts USING btree (upload_id, part_number);


--
-- Name: idx_objects_bucket_id_name; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX idx_objects_bucket_id_name ON storage.objects USING btree (bucket_id, name COLLATE "C");


--
-- Name: idx_objects_bucket_id_name_lower; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX idx_objects_bucket_id_name_lower ON storage.objects USING btree (bucket_id, lower(name) COLLATE "C");


--
-- Name: idx_objects_current_version; Type: INDEX; Schema: storage; Owner: -
--

CREATE UNIQUE INDEX idx_objects_current_version ON storage.objects USING btree (bucket_id, name COLLATE "C") WHERE (archived_at IS NULL);


--
-- Name: idx_objects_delete_markers; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX idx_objects_delete_markers ON storage.objects USING btree (bucket_id, name COLLATE "C") WHERE is_delete_marker;


--
-- Name: idx_objects_null_version; Type: INDEX; Schema: storage; Owner: -
--

CREATE UNIQUE INDEX idx_objects_null_version ON storage.objects USING btree (bucket_id, name COLLATE "C") WHERE (NOT is_versioned);


--
-- Name: lifecycle_abandoned_artifacts_attempted_at_idx; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX lifecycle_abandoned_artifacts_attempted_at_idx ON storage.lifecycle_abandoned_artifacts USING btree (attempted_at);


--
-- Name: name_prefix_search; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX name_prefix_search ON storage.objects USING btree (name text_pattern_ops);


--
-- Name: objects_archived_due_idx; Type: INDEX; Schema: storage; Owner: -
--

CREATE INDEX objects_archived_due_idx ON storage.objects USING btree (bucket_id, archived_at, name COLLATE "C") INCLUDE (id, version, is_delete_marker) WHERE (archived_at IS NOT NULL);


--
-- Name: objects_archived_order_uq; Type: INDEX; Schema: storage; Owner: -
--

CREATE UNIQUE INDEX objects_archived_order_uq ON storage.objects USING btree (bucket_id, name COLLATE "C", archived_at) WHERE (archived_at IS NOT NULL);


--
-- Name: objects_bucket_id_name_version_key; Type: INDEX; Schema: storage; Owner: -
--

CREATE UNIQUE INDEX objects_bucket_id_name_version_key ON storage.objects USING btree (bucket_id, name COLLATE "C", version) NULLS NOT DISTINCT;


--
-- Name: vector_indexes_name_bucket_id_idx; Type: INDEX; Schema: storage; Owner: -
--

CREATE UNIQUE INDEX vector_indexes_name_bucket_id_idx ON storage.vector_indexes USING btree (name, bucket_id);


--
-- Name: messages_2026_12_15_pkey; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_pkey ATTACH PARTITION realtime.messages_2026_12_15_pkey;


--
-- Name: messages_2026_12_15_topic_inserted_at_coalesce_idx; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_replay_index ATTACH PARTITION realtime.messages_2026_12_15_topic_inserted_at_coalesce_idx;


--
-- Name: messages_2026_12_17_pkey; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_pkey ATTACH PARTITION realtime.messages_2026_12_17_pkey;


--
-- Name: messages_2026_12_17_topic_inserted_at_coalesce_idx; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_replay_index ATTACH PARTITION realtime.messages_2026_12_17_topic_inserted_at_coalesce_idx;


--
-- Name: messages_2026_12_18_pkey; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_pkey ATTACH PARTITION realtime.messages_2026_12_18_pkey;


--
-- Name: messages_2026_12_18_topic_inserted_at_coalesce_idx; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_replay_index ATTACH PARTITION realtime.messages_2026_12_18_topic_inserted_at_coalesce_idx;


--
-- Name: messages_2026_12_19_pkey; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_pkey ATTACH PARTITION realtime.messages_2026_12_19_pkey;


--
-- Name: messages_2026_12_19_topic_inserted_at_coalesce_idx; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_replay_index ATTACH PARTITION realtime.messages_2026_12_19_topic_inserted_at_coalesce_idx;


--
-- Name: messages_2026_12_20_pkey; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_pkey ATTACH PARTITION realtime.messages_2026_12_20_pkey;


--
-- Name: messages_2026_12_20_topic_inserted_at_coalesce_idx; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_replay_index ATTACH PARTITION realtime.messages_2026_12_20_topic_inserted_at_coalesce_idx;


--
-- Name: messages_2026_12_21_pkey; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_pkey ATTACH PARTITION realtime.messages_2026_12_21_pkey;


--
-- Name: messages_2026_12_21_topic_inserted_at_coalesce_idx; Type: INDEX ATTACH; Schema: realtime; Owner: -
--

ALTER INDEX realtime.messages_replay_index ATTACH PARTITION realtime.messages_2026_12_21_topic_inserted_at_coalesce_idx;


--
-- Name: users on_auth_user_created; Type: TRIGGER; Schema: auth; Owner: -
--

CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();


--
-- Name: claims audit_claims; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER audit_claims AFTER INSERT OR DELETE OR UPDATE ON public.claims FOR EACH ROW EXECUTE FUNCTION public.audit_trigger_fn();


--
-- Name: insurance_companies audit_insurance_companies; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER audit_insurance_companies AFTER INSERT OR DELETE OR UPDATE ON public.insurance_companies FOR EACH ROW EXECUTE FUNCTION public.audit_trigger_fn();


--
-- Name: ledger_entries audit_ledger_entries; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER audit_ledger_entries AFTER INSERT OR DELETE OR UPDATE ON public.ledger_entries FOR EACH ROW EXECUTE FUNCTION public.audit_trigger_fn();


--
-- Name: payments audit_payments; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER audit_payments AFTER INSERT OR DELETE OR UPDATE ON public.payments FOR EACH ROW EXECUTE FUNCTION public.audit_trigger_fn();


--
-- Name: pre_authorizations audit_pre_authorizations; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER audit_pre_authorizations AFTER INSERT OR DELETE OR UPDATE ON public.pre_authorizations FOR EACH ROW EXECUTE FUNCTION public.audit_trigger_fn();


--
-- Name: withholding_tax audit_withholding_tax; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER audit_withholding_tax AFTER INSERT OR DELETE OR UPDATE ON public.withholding_tax FOR EACH ROW EXECUTE FUNCTION public.audit_trigger_fn();


--
-- Name: pre_authorizations trg_guard_preauth_lifecycle_mutation; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_guard_preauth_lifecycle_mutation BEFORE UPDATE ON public.pre_authorizations FOR EACH ROW EXECUTE FUNCTION security_internal.guard_preauth_lifecycle_mutation();


--
-- Name: pre_authorizations trg_set_preauth_request_number; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_set_preauth_request_number BEFORE INSERT ON public.pre_authorizations FOR EACH ROW EXECUTE FUNCTION security_internal.set_preauth_request_number();


--
-- Name: subscription tr_check_filters; Type: TRIGGER; Schema: realtime; Owner: -
--

CREATE TRIGGER tr_check_filters BEFORE INSERT OR UPDATE ON realtime.subscription FOR EACH ROW EXECUTE FUNCTION realtime.subscription_check_filters();


--
-- Name: buckets enforce_bucket_name_length_trigger; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER enforce_bucket_name_length_trigger BEFORE INSERT OR UPDATE OF name ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.enforce_bucket_name_length();


--
-- Name: buckets enforce_versioning_status_transition; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER enforce_versioning_status_transition BEFORE UPDATE OF versioning_status ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.enforce_versioning_status_transition();


--
-- Name: buckets protect_active_lifecycle_states; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER protect_active_lifecycle_states BEFORE DELETE ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.protect_active_lifecycle_states();


--
-- Name: buckets protect_bucket_control_insert; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER protect_bucket_control_insert BEFORE INSERT ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.protect_bucket_control_columns('service_role');


--
-- Name: buckets protect_bucket_control_update; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER protect_bucket_control_update BEFORE UPDATE OF lifecycle_configuration, lifecycle_configuration_generation ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.protect_bucket_control_columns();


--
-- Name: buckets protect_bucket_control_update_role; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER protect_bucket_control_update_role AFTER UPDATE OF lifecycle_configuration, lifecycle_configuration_generation ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.enforce_bucket_lifecycle_service_role('service_role');


--
-- Name: buckets protect_buckets_delete; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER protect_buckets_delete BEFORE DELETE ON storage.buckets FOR EACH STATEMENT EXECUTE FUNCTION storage.protect_delete();


--
-- Name: objects protect_objects_delete; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER protect_objects_delete BEFORE DELETE ON storage.objects FOR EACH STATEMENT EXECUTE FUNCTION storage.protect_delete();


--
-- Name: objects update_objects_updated_at; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER update_objects_updated_at BEFORE UPDATE ON storage.objects FOR EACH ROW EXECUTE FUNCTION storage.update_updated_at_column();


--
-- Name: buckets wake_lifecycle_on_policy_write; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER wake_lifecycle_on_policy_write AFTER INSERT OR UPDATE OF lifecycle_configuration_generation ON storage.buckets FOR EACH ROW EXECUTE FUNCTION storage.wake_lifecycle_state();


--
-- Name: buckets wake_lifecycle_on_versioning_enable; Type: TRIGGER; Schema: storage; Owner: -
--

CREATE TRIGGER wake_lifecycle_on_versioning_enable AFTER UPDATE OF versioning_status ON storage.buckets FOR EACH ROW WHEN ((new.lifecycle_configuration IS NOT NULL)) EXECUTE FUNCTION storage.wake_lifecycle_state();


--
-- Name: identities identities_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.identities
    ADD CONSTRAINT identities_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: mfa_amr_claims mfa_amr_claims_session_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_amr_claims
    ADD CONSTRAINT mfa_amr_claims_session_id_fkey FOREIGN KEY (session_id) REFERENCES auth.sessions(id) ON DELETE CASCADE;


--
-- Name: mfa_challenges mfa_challenges_auth_factor_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_challenges
    ADD CONSTRAINT mfa_challenges_auth_factor_id_fkey FOREIGN KEY (factor_id) REFERENCES auth.mfa_factors(id) ON DELETE CASCADE;


--
-- Name: mfa_factors mfa_factors_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_factors
    ADD CONSTRAINT mfa_factors_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: mfa_recovery_code_sets mfa_recovery_code_sets_mfa_factor_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_recovery_code_sets
    ADD CONSTRAINT mfa_recovery_code_sets_mfa_factor_id_fkey FOREIGN KEY (mfa_factor_id) REFERENCES auth.mfa_factors(id) ON DELETE CASCADE;


--
-- Name: mfa_recovery_code_sets mfa_recovery_code_sets_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_recovery_code_sets
    ADD CONSTRAINT mfa_recovery_code_sets_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: mfa_recovery_codes mfa_recovery_codes_mfa_recovery_code_set_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.mfa_recovery_codes
    ADD CONSTRAINT mfa_recovery_codes_mfa_recovery_code_set_id_fkey FOREIGN KEY (mfa_recovery_code_set_id) REFERENCES auth.mfa_recovery_code_sets(id) ON DELETE CASCADE;


--
-- Name: oauth_authorizations oauth_authorizations_client_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_authorizations
    ADD CONSTRAINT oauth_authorizations_client_id_fkey FOREIGN KEY (client_id) REFERENCES auth.oauth_clients(id) ON DELETE CASCADE;


--
-- Name: oauth_authorizations oauth_authorizations_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_authorizations
    ADD CONSTRAINT oauth_authorizations_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: oauth_consents oauth_consents_client_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_consents
    ADD CONSTRAINT oauth_consents_client_id_fkey FOREIGN KEY (client_id) REFERENCES auth.oauth_clients(id) ON DELETE CASCADE;


--
-- Name: oauth_consents oauth_consents_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.oauth_consents
    ADD CONSTRAINT oauth_consents_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: one_time_tokens one_time_tokens_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.one_time_tokens
    ADD CONSTRAINT one_time_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: refresh_tokens refresh_tokens_session_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.refresh_tokens
    ADD CONSTRAINT refresh_tokens_session_id_fkey FOREIGN KEY (session_id) REFERENCES auth.sessions(id) ON DELETE CASCADE;


--
-- Name: saml_providers saml_providers_sso_provider_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.saml_providers
    ADD CONSTRAINT saml_providers_sso_provider_id_fkey FOREIGN KEY (sso_provider_id) REFERENCES auth.sso_providers(id) ON DELETE CASCADE;


--
-- Name: saml_relay_states saml_relay_states_flow_state_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.saml_relay_states
    ADD CONSTRAINT saml_relay_states_flow_state_id_fkey FOREIGN KEY (flow_state_id) REFERENCES auth.flow_state(id) ON DELETE CASCADE;


--
-- Name: saml_relay_states saml_relay_states_sso_provider_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.saml_relay_states
    ADD CONSTRAINT saml_relay_states_sso_provider_id_fkey FOREIGN KEY (sso_provider_id) REFERENCES auth.sso_providers(id) ON DELETE CASCADE;


--
-- Name: scim_tokens scim_tokens_sso_provider_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.scim_tokens
    ADD CONSTRAINT scim_tokens_sso_provider_id_fkey FOREIGN KEY (sso_provider_id) REFERENCES auth.sso_providers(id) ON DELETE CASCADE;


--
-- Name: scim_users scim_users_sso_provider_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.scim_users
    ADD CONSTRAINT scim_users_sso_provider_id_fkey FOREIGN KEY (sso_provider_id) REFERENCES auth.sso_providers(id) ON DELETE CASCADE;


--
-- Name: scim_users scim_users_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.scim_users
    ADD CONSTRAINT scim_users_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: sessions sessions_oauth_client_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.sessions
    ADD CONSTRAINT sessions_oauth_client_id_fkey FOREIGN KEY (oauth_client_id) REFERENCES auth.oauth_clients(id) ON DELETE CASCADE;


--
-- Name: sessions sessions_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.sessions
    ADD CONSTRAINT sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: sso_domains sso_domains_sso_provider_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.sso_domains
    ADD CONSTRAINT sso_domains_sso_provider_id_fkey FOREIGN KEY (sso_provider_id) REFERENCES auth.sso_providers(id) ON DELETE CASCADE;


--
-- Name: webauthn_challenges webauthn_challenges_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.webauthn_challenges
    ADD CONSTRAINT webauthn_challenges_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: webauthn_credentials webauthn_credentials_user_id_fkey; Type: FK CONSTRAINT; Schema: auth; Owner: -
--

ALTER TABLE ONLY auth.webauthn_credentials
    ADD CONSTRAINT webauthn_credentials_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: chat_messages chat_messages_recipient_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages
    ADD CONSTRAINT chat_messages_recipient_id_fkey FOREIGN KEY (recipient_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: chat_messages chat_messages_sender_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages
    ADD CONSTRAINT chat_messages_sender_id_fkey FOREIGN KEY (sender_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: claims claims_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims
    ADD CONSTRAINT claims_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id);


--
-- Name: claims claims_preauth_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims
    ADD CONSTRAINT claims_preauth_id_fkey FOREIGN KEY (preauth_id) REFERENCES public.pre_authorizations(id);


--
-- Name: claims_settlement_periods claims_settlement_periods_confirmed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims_settlement_periods
    ADD CONSTRAINT claims_settlement_periods_confirmed_by_fkey FOREIGN KEY (confirmed_by) REFERENCES auth.users(id);


--
-- Name: claims_settlement_periods claims_settlement_periods_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims_settlement_periods
    ADD CONSTRAINT claims_settlement_periods_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);


--
-- Name: claims_settlement_periods claims_settlement_periods_facility_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims_settlement_periods
    ADD CONSTRAINT claims_settlement_periods_facility_id_fkey FOREIGN KEY (facility_id) REFERENCES public.facilities(id) ON DELETE RESTRICT;


--
-- Name: claims_settlement_periods claims_settlement_periods_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims_settlement_periods
    ADD CONSTRAINT claims_settlement_periods_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id) ON DELETE RESTRICT;


--
-- Name: client_companies client_companies_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.client_companies
    ADD CONSTRAINT client_companies_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id);


--
-- Name: facility_memberships facility_memberships_facility_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facility_memberships
    ADD CONSTRAINT facility_memberships_facility_id_fkey FOREIGN KEY (facility_id) REFERENCES public.facilities(id) ON DELETE CASCADE;


--
-- Name: facility_memberships facility_memberships_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.facility_memberships
    ADD CONSTRAINT facility_memberships_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: ledger_entries ledger_entries_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT ledger_entries_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id);


--
-- Name: notifications notifications_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: patients patients_client_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT patients_client_company_id_fkey FOREIGN KEY (client_company_id) REFERENCES public.client_companies(id);


--
-- Name: patients patients_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.patients
    ADD CONSTRAINT patients_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id);


--
-- Name: payments payments_claim_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_claim_id_fkey FOREIGN KEY (claim_id) REFERENCES public.claims(id);


--
-- Name: payments payments_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id);


--
-- Name: pre_authorizations pre_authorizations_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pre_authorizations
    ADD CONSTRAINT pre_authorizations_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);


--
-- Name: pre_authorizations pre_authorizations_doctor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pre_authorizations
    ADD CONSTRAINT pre_authorizations_doctor_id_fkey FOREIGN KEY (doctor_id) REFERENCES public.doctors(id);


--
-- Name: pre_authorizations pre_authorizations_facility_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pre_authorizations
    ADD CONSTRAINT pre_authorizations_facility_id_fkey FOREIGN KEY (facility_id) REFERENCES public.facilities(id) ON DELETE RESTRICT;


--
-- Name: pre_authorizations pre_authorizations_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pre_authorizations
    ADD CONSTRAINT pre_authorizations_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id);


--
-- Name: pre_authorizations pre_authorizations_patient_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pre_authorizations
    ADD CONSTRAINT pre_authorizations_patient_id_fkey FOREIGN KEY (patient_id) REFERENCES public.patients(id);


--
-- Name: pre_authorizations pre_authorizations_procedure_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pre_authorizations
    ADD CONSTRAINT pre_authorizations_procedure_id_fkey FOREIGN KEY (procedure_id) REFERENCES public.procedures(id);


--
-- Name: preauth_client_suggestions preauth_client_suggestions_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_client_suggestions
    ADD CONSTRAINT preauth_client_suggestions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: preauth_client_suggestions preauth_client_suggestions_facility_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_client_suggestions
    ADD CONSTRAINT preauth_client_suggestions_facility_id_fkey FOREIGN KEY (facility_id) REFERENCES public.facilities(id) ON DELETE CASCADE;


--
-- Name: preauth_client_suggestions preauth_client_suggestions_source_patient_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_client_suggestions
    ADD CONSTRAINT preauth_client_suggestions_source_patient_id_fkey FOREIGN KEY (source_patient_id) REFERENCES public.patients(id) ON DELETE SET NULL;


--
-- Name: preauth_document_registry preauth_document_registry_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_document_registry
    ADD CONSTRAINT preauth_document_registry_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: preauth_document_registry preauth_document_registry_facility_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_document_registry
    ADD CONSTRAINT preauth_document_registry_facility_id_fkey FOREIGN KEY (facility_id) REFERENCES public.facilities(id) ON DELETE RESTRICT;


--
-- Name: preauth_document_registry preauth_document_registry_version_fk; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_document_registry
    ADD CONSTRAINT preauth_document_registry_version_fk FOREIGN KEY (preauth_id, version_number) REFERENCES public.preauthorization_versions(preauth_id, version_number) ON DELETE CASCADE;


--
-- Name: preauth_email_log preauth_email_log_attempted_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_email_log
    ADD CONSTRAINT preauth_email_log_attempted_by_fkey FOREIGN KEY (attempted_by) REFERENCES auth.users(id);


--
-- Name: preauth_email_log preauth_email_log_preauth_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_email_log
    ADD CONSTRAINT preauth_email_log_preauth_id_fkey FOREIGN KEY (preauth_id) REFERENCES public.pre_authorizations(id) ON DELETE CASCADE;


--
-- Name: preauth_handoff_log preauth_handoff_document_version_fk; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_handoff_log
    ADD CONSTRAINT preauth_handoff_document_version_fk FOREIGN KEY (preauth_id, version_number) REFERENCES public.preauthorization_versions(preauth_id, version_number) ON DELETE RESTRICT;


--
-- Name: preauth_handoff_log preauth_handoff_log_document_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_handoff_log
    ADD CONSTRAINT preauth_handoff_log_document_id_fkey FOREIGN KEY (document_id) REFERENCES public.preauth_document_registry(id) ON DELETE RESTRICT;


--
-- Name: preauth_handoff_log preauth_handoff_log_facility_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_handoff_log
    ADD CONSTRAINT preauth_handoff_log_facility_id_fkey FOREIGN KEY (facility_id) REFERENCES public.facilities(id) ON DELETE RESTRICT;


--
-- Name: preauth_handoff_log preauth_handoff_log_prepared_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_handoff_log
    ADD CONSTRAINT preauth_handoff_log_prepared_by_fkey FOREIGN KEY (prepared_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: preauth_insurer_tariffs preauth_insurer_tariffs_catalog_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_insurer_tariffs
    ADD CONSTRAINT preauth_insurer_tariffs_catalog_item_id_fkey FOREIGN KEY (catalog_item_id) REFERENCES public.preauth_catalog_items(id) ON DELETE CASCADE;


--
-- Name: preauth_insurer_tariffs preauth_insurer_tariffs_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_insurer_tariffs
    ADD CONSTRAINT preauth_insurer_tariffs_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: preauth_insurer_tariffs preauth_insurer_tariffs_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_insurer_tariffs
    ADD CONSTRAINT preauth_insurer_tariffs_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id) ON DELETE CASCADE;


--
-- Name: preauth_insurer_tariffs preauth_insurer_tariffs_procedure_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_insurer_tariffs
    ADD CONSTRAINT preauth_insurer_tariffs_procedure_id_fkey FOREIGN KEY (procedure_id) REFERENCES public.procedures(id) ON DELETE CASCADE;


--
-- Name: preauth_items preauth_items_preauth_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_items
    ADD CONSTRAINT preauth_items_preauth_id_fkey FOREIGN KEY (preauth_id) REFERENCES public.pre_authorizations(id) ON DELETE CASCADE;


--
-- Name: preauth_submissions preauth_submissions_facility_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_submissions
    ADD CONSTRAINT preauth_submissions_facility_id_fkey FOREIGN KEY (facility_id) REFERENCES public.facilities(id) ON DELETE RESTRICT;


--
-- Name: preauth_submissions preauth_submissions_preauth_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_submissions
    ADD CONSTRAINT preauth_submissions_preauth_id_fkey FOREIGN KEY (preauth_id) REFERENCES public.pre_authorizations(id) ON DELETE CASCADE;


--
-- Name: preauth_submissions preauth_submissions_submitted_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_submissions
    ADD CONSTRAINT preauth_submissions_submitted_by_fkey FOREIGN KEY (submitted_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: preauth_versions preauth_versions_edited_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_versions
    ADD CONSTRAINT preauth_versions_edited_by_fkey FOREIGN KEY (edited_by) REFERENCES auth.users(id);


--
-- Name: preauth_versions preauth_versions_preauth_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauth_versions
    ADD CONSTRAINT preauth_versions_preauth_id_fkey FOREIGN KEY (preauth_id) REFERENCES public.pre_authorizations(id) ON DELETE CASCADE;


--
-- Name: preauthorization_versions preauthorization_versions_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauthorization_versions
    ADD CONSTRAINT preauthorization_versions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: preauthorization_versions preauthorization_versions_facility_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauthorization_versions
    ADD CONSTRAINT preauthorization_versions_facility_id_fkey FOREIGN KEY (facility_id) REFERENCES public.facilities(id) ON DELETE RESTRICT;


--
-- Name: preauthorization_versions preauthorization_versions_preauth_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.preauthorization_versions
    ADD CONSTRAINT preauthorization_versions_preauth_id_fkey FOREIGN KEY (preauth_id) REFERENCES public.pre_authorizations(id) ON DELETE CASCADE;


--
-- Name: procedure_templates procedure_templates_diagnosis_code_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.procedure_templates
    ADD CONSTRAINT procedure_templates_diagnosis_code_id_fkey FOREIGN KEY (diagnosis_code_id) REFERENCES public.diagnosis_codes(id);


--
-- Name: procedure_templates procedure_templates_procedure_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.procedure_templates
    ADD CONSTRAINT procedure_templates_procedure_id_fkey FOREIGN KEY (procedure_id) REFERENCES public.procedures(id);


--
-- Name: profiles profiles_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: role_permissions role_permissions_permission_key_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.role_permissions
    ADD CONSTRAINT role_permissions_permission_key_fkey FOREIGN KEY (permission_key) REFERENCES public.app_permissions(permission_key) ON DELETE CASCADE;


--
-- Name: user_permission_overrides user_permission_overrides_permission_key_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_permission_overrides
    ADD CONSTRAINT user_permission_overrides_permission_key_fkey FOREIGN KEY (permission_key) REFERENCES public.app_permissions(permission_key) ON DELETE CASCADE;


--
-- Name: user_permission_overrides user_permission_overrides_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_permission_overrides
    ADD CONSTRAINT user_permission_overrides_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: user_roles user_roles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_roles
    ADD CONSTRAINT user_roles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: withholding_tax withholding_tax_insurance_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.withholding_tax
    ADD CONSTRAINT withholding_tax_insurance_company_id_fkey FOREIGN KEY (insurance_company_id) REFERENCES public.insurance_companies(id);


--
-- Name: bucket_lifecycle_states bucket_lifecycle_states_bucket_id_fkey; Type: FK CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.bucket_lifecycle_states
    ADD CONSTRAINT bucket_lifecycle_states_bucket_id_fkey FOREIGN KEY (bucket_id) REFERENCES storage.buckets(id) ON DELETE CASCADE;


--
-- Name: objects objects_bucketId_fkey; Type: FK CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.objects
    ADD CONSTRAINT "objects_bucketId_fkey" FOREIGN KEY (bucket_id) REFERENCES storage.buckets(id);


--
-- Name: s3_multipart_uploads s3_multipart_uploads_bucket_id_fkey; Type: FK CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.s3_multipart_uploads
    ADD CONSTRAINT s3_multipart_uploads_bucket_id_fkey FOREIGN KEY (bucket_id) REFERENCES storage.buckets(id);


--
-- Name: s3_multipart_uploads_parts s3_multipart_uploads_parts_bucket_id_fkey; Type: FK CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.s3_multipart_uploads_parts
    ADD CONSTRAINT s3_multipart_uploads_parts_bucket_id_fkey FOREIGN KEY (bucket_id) REFERENCES storage.buckets(id);


--
-- Name: s3_multipart_uploads_parts s3_multipart_uploads_parts_upload_id_fkey; Type: FK CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.s3_multipart_uploads_parts
    ADD CONSTRAINT s3_multipart_uploads_parts_upload_id_fkey FOREIGN KEY (upload_id) REFERENCES storage.s3_multipart_uploads(id) ON DELETE CASCADE;


--
-- Name: vector_indexes vector_indexes_bucket_id_fkey; Type: FK CONSTRAINT; Schema: storage; Owner: -
--

ALTER TABLE ONLY storage.vector_indexes
    ADD CONSTRAINT vector_indexes_bucket_id_fkey FOREIGN KEY (bucket_id) REFERENCES storage.buckets_vectors(id);


--
-- Name: audit_log_entries; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.audit_log_entries ENABLE ROW LEVEL SECURITY;

--
-- Name: flow_state; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.flow_state ENABLE ROW LEVEL SECURITY;

--
-- Name: identities; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.identities ENABLE ROW LEVEL SECURITY;

--
-- Name: instances; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.instances ENABLE ROW LEVEL SECURITY;

--
-- Name: mfa_amr_claims; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.mfa_amr_claims ENABLE ROW LEVEL SECURITY;

--
-- Name: mfa_challenges; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.mfa_challenges ENABLE ROW LEVEL SECURITY;

--
-- Name: mfa_factors; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.mfa_factors ENABLE ROW LEVEL SECURITY;

--
-- Name: one_time_tokens; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.one_time_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: refresh_tokens; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.refresh_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: saml_providers; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.saml_providers ENABLE ROW LEVEL SECURITY;

--
-- Name: saml_relay_states; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.saml_relay_states ENABLE ROW LEVEL SECURITY;

--
-- Name: schema_migrations; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.schema_migrations ENABLE ROW LEVEL SECURITY;

--
-- Name: sessions; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: sso_domains; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.sso_domains ENABLE ROW LEVEL SECURITY;

--
-- Name: sso_providers; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.sso_providers ENABLE ROW LEVEL SECURITY;

--
-- Name: users; Type: ROW SECURITY; Schema: auth; Owner: -
--

ALTER TABLE auth.users ENABLE ROW LEVEL SECURITY;

--
-- Name: chat_messages Recipient can mark read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Recipient can mark read" ON public.chat_messages FOR UPDATE TO authenticated USING (((recipient_id = ( SELECT auth.uid() AS uid)) OR is_broadcast)) WITH CHECK (((recipient_id = ( SELECT auth.uid() AS uid)) OR is_broadcast));


--
-- Name: profiles Users can update own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE TO authenticated USING ((( SELECT auth.uid() AS uid) = id)) WITH CHECK ((( SELECT auth.uid() AS uid) = id));


--
-- Name: notifications Users read own notifications; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users read own notifications" ON public.notifications FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: chat_messages Users read own or broadcast messages; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users read own or broadcast messages" ON public.chat_messages FOR SELECT TO authenticated USING ((is_broadcast OR (sender_id = ( SELECT auth.uid() AS uid)) OR (recipient_id = ( SELECT auth.uid() AS uid))));


--
-- Name: chat_messages Users send messages as self; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users send messages as self" ON public.chat_messages FOR INSERT TO authenticated WITH CHECK ((sender_id = ( SELECT auth.uid() AS uid)));


--
-- Name: notifications Users update own notifications; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users update own notifications" ON public.notifications FOR UPDATE TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id)) WITH CHECK ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: app_permissions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.app_permissions ENABLE ROW LEVEL SECURITY;

--
-- Name: app_permissions app_permissions_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY app_permissions_select ON public.app_permissions FOR SELECT TO authenticated USING (true);


--
-- Name: audit_logs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: audit_logs audit_logs_read_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY audit_logs_read_permission ON public.audit_logs FOR SELECT TO authenticated USING (security_internal.current_user_has_permission('audit.read'::text));


--
-- Name: chat_messages; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;

--
-- Name: claims; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claims ENABLE ROW LEVEL SECURITY;

--
-- Name: claims claims_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY claims_delete_admin ON public.claims FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: claims claims_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY claims_insert_permission ON public.claims FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('claims.write'::text));


--
-- Name: claims claims_select_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY claims_select_permission ON public.claims FOR SELECT TO authenticated USING (security_internal.current_user_has_permission('claims.read'::text));


--
-- Name: claims_settlement_periods claims_settlement_period_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY claims_settlement_period_delete ON public.claims_settlement_periods FOR DELETE TO authenticated USING ((public.user_has_facility_access(facility_id) AND public.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role])));


--
-- Name: claims_settlement_periods claims_settlement_period_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY claims_settlement_period_insert ON public.claims_settlement_periods FOR INSERT TO authenticated WITH CHECK ((public.user_has_facility_access(facility_id) AND (created_by = ( SELECT auth.uid() AS uid)) AND public.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role, 'claims_officer'::public.app_role, 'accounts_officer'::public.app_role]) AND (public.current_user_has_permission('payments.write'::text) OR public.current_user_has_permission('claims.settlement.write'::text))));


--
-- Name: claims_settlement_periods claims_settlement_period_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY claims_settlement_period_select ON public.claims_settlement_periods FOR SELECT TO authenticated USING ((public.user_has_facility_access(facility_id) AND (public.current_user_has_permission('payments.read'::text) OR public.current_user_has_permission('claims.settlement.read'::text))));


--
-- Name: claims_settlement_periods claims_settlement_period_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY claims_settlement_period_update ON public.claims_settlement_periods FOR UPDATE TO authenticated USING ((public.user_has_facility_access(facility_id) AND public.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role, 'claims_officer'::public.app_role, 'accounts_officer'::public.app_role]) AND (public.current_user_has_permission('payments.write'::text) OR public.current_user_has_permission('claims.settlement.write'::text)))) WITH CHECK ((public.user_has_facility_access(facility_id) AND public.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role, 'claims_officer'::public.app_role, 'accounts_officer'::public.app_role]) AND (public.current_user_has_permission('payments.write'::text) OR public.current_user_has_permission('claims.settlement.write'::text))));


--
-- Name: claims_settlement_periods; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claims_settlement_periods ENABLE ROW LEVEL SECURITY;

--
-- Name: claims claims_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY claims_update_permission ON public.claims FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('claims.write'::text)) WITH CHECK (security_internal.current_user_has_permission('claims.write'::text));


--
-- Name: client_companies; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.client_companies ENABLE ROW LEVEL SECURITY;

--
-- Name: client_companies client_companies_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY client_companies_delete_admin ON public.client_companies FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: client_companies client_companies_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY client_companies_insert_permission ON public.client_companies FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: client_companies client_companies_select_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY client_companies_select_permission ON public.client_companies FOR SELECT TO authenticated USING ((security_internal.current_user_has_permission('masterdata.write'::text) OR security_internal.current_user_has_permission('claims.read'::text)));


--
-- Name: client_companies client_companies_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY client_companies_update_permission ON public.client_companies FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('masterdata.write'::text)) WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: diagnosis_codes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.diagnosis_codes ENABLE ROW LEVEL SECURITY;

--
-- Name: diagnosis_codes diagnosis_codes_admin_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY diagnosis_codes_admin_delete ON public.diagnosis_codes FOR DELETE TO authenticated USING (public.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: diagnosis_codes diagnosis_codes_permission_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY diagnosis_codes_permission_insert ON public.diagnosis_codes FOR INSERT TO authenticated WITH CHECK (public.current_user_has_permission('masterdata.write'::text));


--
-- Name: diagnosis_codes diagnosis_codes_permission_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY diagnosis_codes_permission_select ON public.diagnosis_codes FOR SELECT TO authenticated USING ((public.current_user_has_permission('masterdata.write'::text) OR public.current_user_has_permission('preauth.read'::text) OR public.current_user_has_permission('claims.read'::text)));


--
-- Name: diagnosis_codes diagnosis_codes_permission_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY diagnosis_codes_permission_update ON public.diagnosis_codes FOR UPDATE TO authenticated USING (public.current_user_has_permission('masterdata.write'::text)) WITH CHECK (public.current_user_has_permission('masterdata.write'::text));


--
-- Name: doctors; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.doctors ENABLE ROW LEVEL SECURITY;

--
-- Name: doctors doctors_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY doctors_delete_admin ON public.doctors FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: doctors doctors_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY doctors_insert_permission ON public.doctors FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: doctors doctors_select_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY doctors_select_permission ON public.doctors FOR SELECT TO authenticated USING ((security_internal.current_user_has_permission('masterdata.write'::text) OR security_internal.current_user_has_permission('preauth.read'::text) OR security_internal.current_user_has_permission('claims.read'::text)));


--
-- Name: doctors doctors_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY doctors_update_permission ON public.doctors FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('masterdata.write'::text)) WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: facilities; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.facilities ENABLE ROW LEVEL SECURITY;

--
-- Name: facilities facilities_select_member; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY facilities_select_member ON public.facilities FOR SELECT TO authenticated USING ((public.user_has_facility_access(id) OR (EXISTS ( SELECT 1
   FROM public.user_roles ur
  WHERE ((ur.user_id = ( SELECT auth.uid() AS uid)) AND (ur.role = ANY (ARRAY['superuser'::public.app_role, 'admin'::public.app_role])))))));


--
-- Name: facility_memberships; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.facility_memberships ENABLE ROW LEVEL SECURITY;

--
-- Name: facility_memberships facility_memberships_select_member; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY facility_memberships_select_member ON public.facility_memberships FOR SELECT TO authenticated USING (((user_id = ( SELECT auth.uid() AS uid)) OR public.user_has_facility_access(facility_id) OR (EXISTS ( SELECT 1
   FROM public.user_roles ur
  WHERE ((ur.user_id = ( SELECT auth.uid() AS uid)) AND (ur.role = ANY (ARRAY['superuser'::public.app_role, 'admin'::public.app_role])))))));


--
-- Name: insurance_companies; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.insurance_companies ENABLE ROW LEVEL SECURITY;

--
-- Name: insurance_companies insurance_companies_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY insurance_companies_delete_admin ON public.insurance_companies FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: insurance_companies insurance_companies_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY insurance_companies_insert_permission ON public.insurance_companies FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: insurance_companies insurance_companies_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY insurance_companies_select ON public.insurance_companies FOR SELECT TO authenticated USING ((public.current_user_has_permission('masterdata.write'::text) OR public.current_user_has_permission('claims.read'::text) OR public.current_user_has_permission('payments.read'::text) OR public.current_user_has_permission('preauth.read'::text) OR public.current_user_has_permission('reports.read'::text) OR public.current_user_has_permission('analytics.read'::text)));


--
-- Name: insurance_companies insurance_companies_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY insurance_companies_update_permission ON public.insurance_companies FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('masterdata.write'::text)) WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: ledger_entries ledger_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY ledger_delete_admin ON public.ledger_entries FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: ledger_entries; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ledger_entries ENABLE ROW LEVEL SECURITY;

--
-- Name: ledger_entries ledger_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY ledger_insert_permission ON public.ledger_entries FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('ledger.write'::text));


--
-- Name: ledger_entries ledger_read_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY ledger_read_permission ON public.ledger_entries FOR SELECT TO authenticated USING ((security_internal.current_user_has_permission('ledger.read'::text) OR security_internal.current_user_has_permission('reports.read'::text)));


--
-- Name: ledger_entries ledger_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY ledger_update_permission ON public.ledger_entries FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('ledger.write'::text)) WITH CHECK (security_internal.current_user_has_permission('ledger.write'::text));


--
-- Name: notifications; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

--
-- Name: notifications notifications_insert_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY notifications_insert_scoped ON public.notifications FOR INSERT TO authenticated WITH CHECK (((user_id = ( SELECT auth.uid() AS uid)) OR security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role])));


--
-- Name: patients; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.patients ENABLE ROW LEVEL SECURITY;

--
-- Name: patients patients_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY patients_delete_admin ON public.patients FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: patients patients_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY patients_insert_permission ON public.patients FOR INSERT TO authenticated WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) OR security_internal.current_user_has_permission('claims.write'::text)));


--
-- Name: patients patients_select_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY patients_select_permission ON public.patients FOR SELECT TO authenticated USING ((security_internal.current_user_has_permission('preauth.read'::text) OR security_internal.current_user_has_permission('claims.read'::text)));


--
-- Name: patients patients_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY patients_update_permission ON public.patients FOR UPDATE TO authenticated USING ((security_internal.current_user_has_permission('preauth.write'::text) OR security_internal.current_user_has_permission('claims.write'::text))) WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) OR security_internal.current_user_has_permission('claims.write'::text)));


--
-- Name: payments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

--
-- Name: payments payments_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY payments_delete_admin ON public.payments FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: payments payments_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY payments_insert_permission ON public.payments FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('payments.write'::text));


--
-- Name: payments payments_select_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY payments_select_permission ON public.payments FOR SELECT TO authenticated USING (security_internal.current_user_has_permission('payments.read'::text));


--
-- Name: payments payments_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY payments_update_permission ON public.payments FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('payments.write'::text)) WITH CHECK (security_internal.current_user_has_permission('payments.write'::text));


--
-- Name: withholding_tax permission read withholding tax; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "permission read withholding tax" ON public.withholding_tax FOR SELECT TO authenticated USING ((public.current_user_has_permission('payments.read'::text) OR public.current_user_has_permission('ledger.read'::text) OR public.current_user_has_permission('reports.read'::text)));


--
-- Name: pre_authorizations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.pre_authorizations ENABLE ROW LEVEL SECURITY;

--
-- Name: pre_authorizations pre_authorizations_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY pre_authorizations_delete_admin ON public.pre_authorizations FOR DELETE TO authenticated USING (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role])));


--
-- Name: pre_authorizations pre_authorizations_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY pre_authorizations_insert_permission ON public.pre_authorizations FOR INSERT TO authenticated WITH CHECK (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND (created_by = ( SELECT auth.uid() AS uid)) AND security_internal.current_user_has_permission('preauth.write'::text)));


--
-- Name: pre_authorizations pre_authorizations_select_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY pre_authorizations_select_permission ON public.pre_authorizations FOR SELECT TO authenticated USING (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_permission('preauth.read'::text)));


--
-- Name: pre_authorizations pre_authorizations_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY pre_authorizations_update_permission ON public.pre_authorizations FOR UPDATE TO authenticated USING (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_permission('preauth.write'::text))) WITH CHECK (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id)));


--
-- Name: preauth_catalog_items; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_catalog_items ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_catalog_items preauth_catalog_items_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_catalog_items_delete ON public.preauth_catalog_items FOR DELETE TO authenticated USING ((security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]) AND security_internal.current_user_has_permission('masterdata.write'::text)));


--
-- Name: preauth_catalog_items preauth_catalog_items_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_catalog_items_insert ON public.preauth_catalog_items FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: preauth_catalog_items preauth_catalog_items_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_catalog_items_select ON public.preauth_catalog_items FOR SELECT TO authenticated USING ((security_internal.current_user_has_permission('preauth.read'::text) OR security_internal.current_user_has_permission('masterdata.write'::text)));


--
-- Name: preauth_catalog_items preauth_catalog_items_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_catalog_items_update ON public.preauth_catalog_items FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('masterdata.write'::text)) WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: preauth_client_suggestions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_client_suggestions ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_client_suggestions preauth_client_suggestions_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_client_suggestions_delete_admin ON public.preauth_client_suggestions FOR DELETE TO authenticated USING (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role])));


--
-- Name: preauth_client_suggestions preauth_client_suggestions_insert_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_client_suggestions_insert_scoped ON public.preauth_client_suggestions FOR INSERT TO authenticated WITH CHECK (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND (created_by = ( SELECT auth.uid() AS uid)) AND security_internal.current_user_has_permission('preauth.write'::text)));


--
-- Name: preauth_client_suggestions preauth_client_suggestions_select_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_client_suggestions_select_scoped ON public.preauth_client_suggestions FOR SELECT TO authenticated USING (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_permission('preauth.read'::text)));


--
-- Name: preauth_client_suggestions preauth_client_suggestions_update_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_client_suggestions_update_scoped ON public.preauth_client_suggestions FOR UPDATE TO authenticated USING (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_permission('preauth.write'::text))) WITH CHECK (((facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_permission('preauth.write'::text)));


--
-- Name: preauth_document_registry; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_document_registry ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_document_registry preauth_document_registry_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_document_registry_delete ON public.preauth_document_registry FOR DELETE TO authenticated USING ((security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]) AND security_internal.current_user_has_permission('preauth.write'::text) AND security_internal.user_has_facility_access(facility_id)));


--
-- Name: preauth_document_registry preauth_document_registry_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_document_registry_insert ON public.preauth_document_registry FOR INSERT TO authenticated WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) AND (created_by = ( SELECT auth.uid() AS uid)) AND (facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_document_registry.preauth_id) AND (p.facility_id = preauth_document_registry.facility_id) AND security_internal.user_has_facility_access(p.facility_id))))));


--
-- Name: preauth_document_registry preauth_document_registry_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_document_registry_select ON public.preauth_document_registry FOR SELECT TO authenticated USING ((security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_permission('preauth.read'::text)));


--
-- Name: preauth_document_registry preauth_document_registry_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_document_registry_update ON public.preauth_document_registry FOR UPDATE TO authenticated USING ((security_internal.current_user_has_permission('preauth.write'::text) AND security_internal.user_has_facility_access(facility_id))) WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) AND security_internal.user_has_facility_access(facility_id) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_document_registry.preauth_id) AND (p.facility_id = preauth_document_registry.facility_id))))));


--
-- Name: preauth_email_log; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_email_log ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_email_log preauth_email_log_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_email_log_delete ON public.preauth_email_log FOR DELETE TO authenticated USING (false);


--
-- Name: preauth_email_log preauth_email_log_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_email_log_insert_permission ON public.preauth_email_log FOR INSERT TO authenticated WITH CHECK ((security_internal.current_user_has_permission('preauth.read'::text) AND (attempted_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_email_log.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id))))));


--
-- Name: preauth_email_log preauth_email_log_select_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_email_log_select_scoped ON public.preauth_email_log FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_email_log.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id) AND security_internal.current_user_has_permission('preauth.read'::text)))));


--
-- Name: preauth_email_log preauth_email_log_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_email_log_update ON public.preauth_email_log FOR UPDATE TO authenticated USING (false) WITH CHECK (false);


--
-- Name: preauth_handoff_log; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_handoff_log ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_handoff_log preauth_handoff_log_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_handoff_log_delete ON public.preauth_handoff_log FOR DELETE TO authenticated USING (false);


--
-- Name: preauth_handoff_log preauth_handoff_log_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_handoff_log_insert_permission ON public.preauth_handoff_log FOR INSERT TO authenticated WITH CHECK ((security_internal.current_user_has_permission('preauth.read'::text) AND (prepared_by = ( SELECT auth.uid() AS uid)) AND security_internal.user_has_facility_access(facility_id)));


--
-- Name: preauth_handoff_log preauth_handoff_log_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_handoff_log_select ON public.preauth_handoff_log FOR SELECT TO authenticated USING ((security_internal.user_has_facility_access(facility_id) AND security_internal.current_user_has_permission('preauth.read'::text)));


--
-- Name: preauth_handoff_log preauth_handoff_log_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_handoff_log_update ON public.preauth_handoff_log FOR UPDATE TO authenticated USING (false) WITH CHECK (false);


--
-- Name: preauth_insurer_tariffs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_insurer_tariffs ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_insurer_tariffs preauth_insurer_tariffs_access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_insurer_tariffs_access ON public.preauth_insurer_tariffs TO authenticated USING ((security_internal.current_user_has_permission('preauth.read'::text) OR security_internal.current_user_has_permission('masterdata.write'::text))) WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: preauth_items; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_items ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_items preauth_items_delete_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_items_delete_permission ON public.preauth_items FOR DELETE TO authenticated USING ((security_internal.current_user_has_permission('preauth.write'::text) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_items.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id))))));


--
-- Name: preauth_items preauth_items_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_items_insert_permission ON public.preauth_items FOR INSERT TO authenticated WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_items.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id))))));


--
-- Name: preauth_items preauth_items_select_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_items_select_permission ON public.preauth_items FOR SELECT TO authenticated USING ((security_internal.current_user_has_permission('preauth.read'::text) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_items.preauth_id) AND (((p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id)) OR ((p.facility_id IS NULL) AND (p.created_by = ( SELECT auth.uid() AS uid)))))))));


--
-- Name: preauth_items preauth_items_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_items_update_permission ON public.preauth_items FOR UPDATE TO authenticated USING ((security_internal.current_user_has_permission('preauth.write'::text) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_items.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id)))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_items.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id)))));


--
-- Name: preauth_submissions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_submissions ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_submissions preauth_submissions_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_submissions_delete_admin ON public.preauth_submissions FOR DELETE TO authenticated USING ((security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]) AND security_internal.current_user_has_permission('preauth.write'::text) AND (facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id)));


--
-- Name: preauth_submissions preauth_submissions_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_submissions_insert_permission ON public.preauth_submissions FOR INSERT TO authenticated WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_submissions.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id))))));


--
-- Name: preauth_submissions preauth_submissions_select_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_submissions_select_scoped ON public.preauth_submissions FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_submissions.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id) AND security_internal.current_user_has_permission('preauth.read'::text)))));


--
-- Name: preauth_submissions preauth_submissions_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_submissions_update_permission ON public.preauth_submissions FOR UPDATE TO authenticated USING ((security_internal.current_user_has_permission('preauth.write'::text) AND (facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id))) WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) AND (facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id)));


--
-- Name: preauth_versions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauth_versions ENABLE ROW LEVEL SECURITY;

--
-- Name: preauth_versions preauth_versions_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_versions_delete_admin ON public.preauth_versions FOR DELETE TO authenticated USING (false);


--
-- Name: preauth_versions preauth_versions_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_versions_insert_permission ON public.preauth_versions FOR INSERT TO authenticated WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) AND (edited_by = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_versions.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id))))));


--
-- Name: preauth_versions preauth_versions_select_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_versions_select_scoped ON public.preauth_versions FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauth_versions.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id) AND security_internal.current_user_has_permission('preauth.read'::text)))));


--
-- Name: preauth_versions preauth_versions_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauth_versions_update_permission ON public.preauth_versions FOR UPDATE TO authenticated USING (false) WITH CHECK (false);


--
-- Name: preauthorization_versions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.preauthorization_versions ENABLE ROW LEVEL SECURITY;

--
-- Name: preauthorization_versions preauthorization_versions_delete_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauthorization_versions_delete_permission ON public.preauthorization_versions FOR DELETE TO authenticated USING (false);


--
-- Name: preauthorization_versions preauthorization_versions_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauthorization_versions_insert_permission ON public.preauthorization_versions FOR INSERT TO authenticated WITH CHECK ((security_internal.current_user_has_permission('preauth.write'::text) AND (created_by = ( SELECT auth.uid() AS uid)) AND (facility_id IS NOT NULL) AND security_internal.user_has_facility_access(facility_id) AND (EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauthorization_versions.preauth_id) AND (p.facility_id = preauthorization_versions.facility_id))))));


--
-- Name: preauthorization_versions preauthorization_versions_select_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauthorization_versions_select_scoped ON public.preauthorization_versions FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM public.pre_authorizations p
  WHERE ((p.id = preauthorization_versions.preauth_id) AND (p.facility_id IS NOT NULL) AND security_internal.user_has_facility_access(p.facility_id) AND security_internal.current_user_has_permission('preauth.read'::text)))));


--
-- Name: preauthorization_versions preauthorization_versions_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY preauthorization_versions_update_permission ON public.preauthorization_versions FOR UPDATE TO authenticated USING (false) WITH CHECK (false);


--
-- Name: procedure_templates; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.procedure_templates ENABLE ROW LEVEL SECURITY;

--
-- Name: procedure_templates procedure_templates_admin_delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY procedure_templates_admin_delete ON public.procedure_templates FOR DELETE TO authenticated USING (public.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: procedure_templates procedure_templates_permission_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY procedure_templates_permission_insert ON public.procedure_templates FOR INSERT TO authenticated WITH CHECK (public.current_user_has_permission('masterdata.write'::text));


--
-- Name: procedure_templates procedure_templates_permission_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY procedure_templates_permission_select ON public.procedure_templates FOR SELECT TO authenticated USING ((public.current_user_has_permission('masterdata.write'::text) OR public.current_user_has_permission('preauth.read'::text) OR public.current_user_has_permission('claims.read'::text)));


--
-- Name: procedure_templates procedure_templates_permission_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY procedure_templates_permission_update ON public.procedure_templates FOR UPDATE TO authenticated USING (public.current_user_has_permission('masterdata.write'::text)) WITH CHECK (public.current_user_has_permission('masterdata.write'::text));


--
-- Name: procedures; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.procedures ENABLE ROW LEVEL SECURITY;

--
-- Name: procedures procedures_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY procedures_delete_admin ON public.procedures FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: procedures procedures_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY procedures_insert_permission ON public.procedures FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: procedures procedures_select_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY procedures_select_permission ON public.procedures FOR SELECT TO authenticated USING ((security_internal.current_user_has_permission('masterdata.write'::text) OR security_internal.current_user_has_permission('preauth.read'::text) OR security_internal.current_user_has_permission('claims.read'::text)));


--
-- Name: procedures procedures_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY procedures_update_permission ON public.procedures FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('masterdata.write'::text)) WITH CHECK (security_internal.current_user_has_permission('masterdata.write'::text));


--
-- Name: profiles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

--
-- Name: profiles profiles_select_scoped; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY profiles_select_scoped ON public.profiles FOR SELECT TO authenticated USING (((id = ( SELECT auth.uid() AS uid)) OR security_internal.current_user_has_permission('users.manage'::text)));


--
-- Name: role_permissions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.role_permissions ENABLE ROW LEVEL SECURITY;

--
-- Name: security_audit_log; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.security_audit_log ENABLE ROW LEVEL SECURITY;

--
-- Name: security_audit_log security_audit_log_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY security_audit_log_select ON public.security_audit_log FOR SELECT TO authenticated USING ((security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role, 'auditor'::public.app_role]) AND (EXISTS ( SELECT 1
   FROM public.get_my_permissions() p(permission_key)
  WHERE (p.permission_key = 'audit.read'::text)))));


--
-- Name: system_settings; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;

--
-- Name: system_settings system_settings_manage_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY system_settings_manage_permission ON public.system_settings TO authenticated USING (security_internal.current_user_has_permission('settings.manage'::text)) WITH CHECK (security_internal.current_user_has_permission('settings.manage'::text));


--
-- Name: user_permission_overrides; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_permission_overrides ENABLE ROW LEVEL SECURITY;

--
-- Name: user_permission_overrides user_permission_overrides_self_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY user_permission_overrides_self_select ON public.user_permission_overrides FOR SELECT TO authenticated USING ((user_id = ( SELECT auth.uid() AS uid)));


--
-- Name: user_roles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;

--
-- Name: user_roles user_roles_select_self; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY user_roles_select_self ON public.user_roles FOR SELECT TO authenticated USING ((user_id = ( SELECT auth.uid() AS uid)));


--
-- Name: withholding_tax; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.withholding_tax ENABLE ROW LEVEL SECURITY;

--
-- Name: withholding_tax withholding_tax_delete_admin; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY withholding_tax_delete_admin ON public.withholding_tax FOR DELETE TO authenticated USING (security_internal.current_user_has_any_role(ARRAY['superuser'::public.app_role, 'admin'::public.app_role]));


--
-- Name: withholding_tax withholding_tax_insert_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY withholding_tax_insert_permission ON public.withholding_tax FOR INSERT TO authenticated WITH CHECK (security_internal.current_user_has_permission('payments.write'::text));


--
-- Name: withholding_tax withholding_tax_update_permission; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY withholding_tax_update_permission ON public.withholding_tax FOR UPDATE TO authenticated USING (security_internal.current_user_has_permission('payments.write'::text)) WITH CHECK (security_internal.current_user_has_permission('payments.write'::text));


--
-- Name: messages; Type: ROW SECURITY; Schema: realtime; Owner: -
--

ALTER TABLE realtime.messages ENABLE ROW LEVEL SECURITY;

--
-- Name: objects Anyone can view logos; Type: POLICY; Schema: storage; Owner: -
--

CREATE POLICY "Anyone can view logos" ON storage.objects FOR SELECT USING ((bucket_id = 'logos'::text));


--
-- Name: objects Authenticated users can delete logos; Type: POLICY; Schema: storage; Owner: -
--

CREATE POLICY "Authenticated users can delete logos" ON storage.objects FOR DELETE TO authenticated USING ((bucket_id = 'logos'::text));


--
-- Name: objects Authenticated users can update logos; Type: POLICY; Schema: storage; Owner: -
--

CREATE POLICY "Authenticated users can update logos" ON storage.objects FOR UPDATE TO authenticated USING ((bucket_id = 'logos'::text));


--
-- Name: objects Authenticated users can upload logos; Type: POLICY; Schema: storage; Owner: -
--

CREATE POLICY "Authenticated users can upload logos" ON storage.objects FOR INSERT TO authenticated WITH CHECK ((bucket_id = 'logos'::text));


--
-- Name: bucket_lifecycle_states; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.bucket_lifecycle_states ENABLE ROW LEVEL SECURITY;

--
-- Name: buckets; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.buckets ENABLE ROW LEVEL SECURITY;

--
-- Name: buckets_analytics; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.buckets_analytics ENABLE ROW LEVEL SECURITY;

--
-- Name: buckets_vectors; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.buckets_vectors ENABLE ROW LEVEL SECURITY;

--
-- Name: lifecycle_abandoned_artifacts; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.lifecycle_abandoned_artifacts ENABLE ROW LEVEL SECURITY;

--
-- Name: migrations; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.migrations ENABLE ROW LEVEL SECURITY;

--
-- Name: objects; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY;

--
-- Name: s3_multipart_uploads; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.s3_multipart_uploads ENABLE ROW LEVEL SECURITY;

--
-- Name: s3_multipart_uploads_parts; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.s3_multipart_uploads_parts ENABLE ROW LEVEL SECURITY;

--
-- Name: vector_indexes; Type: ROW SECURITY; Schema: storage; Owner: -
--

ALTER TABLE storage.vector_indexes ENABLE ROW LEVEL SECURITY;

--
-- Name: supabase_realtime; Type: PUBLICATION; Schema: -; Owner: -
--

CREATE PUBLICATION supabase_realtime WITH (publish = 'insert, update, delete, truncate');


--
-- Name: supabase_realtime_messages_publication; Type: PUBLICATION; Schema: -; Owner: -
--

CREATE PUBLICATION supabase_realtime_messages_publication WITH (publish = 'insert', publish_via_partition_root = true);


--
-- Name: supabase_realtime chat_messages; Type: PUBLICATION TABLE; Schema: public; Owner: -
--

ALTER PUBLICATION supabase_realtime ADD TABLE ONLY public.chat_messages;


--
-- Name: supabase_realtime claims; Type: PUBLICATION TABLE; Schema: public; Owner: -
--

ALTER PUBLICATION supabase_realtime ADD TABLE ONLY public.claims;


--
-- Name: supabase_realtime ledger_entries; Type: PUBLICATION TABLE; Schema: public; Owner: -
--

ALTER PUBLICATION supabase_realtime ADD TABLE ONLY public.ledger_entries;


--
-- Name: supabase_realtime payments; Type: PUBLICATION TABLE; Schema: public; Owner: -
--

ALTER PUBLICATION supabase_realtime ADD TABLE ONLY public.payments;


--
-- Name: supabase_realtime withholding_tax; Type: PUBLICATION TABLE; Schema: public; Owner: -
--

ALTER PUBLICATION supabase_realtime ADD TABLE ONLY public.withholding_tax;


--
-- Name: supabase_realtime_messages_publication messages; Type: PUBLICATION TABLE; Schema: realtime; Owner: -
--

ALTER PUBLICATION supabase_realtime_messages_publication ADD TABLE ONLY realtime.messages WHERE ((NOT skip_broadcast));


--
-- Name: ensure_rls; Type: EVENT TRIGGER; Schema: -; Owner: -
--

CREATE EVENT TRIGGER ensure_rls ON ddl_command_end
         WHEN TAG IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
   EXECUTE FUNCTION public.rls_auto_enable();


--
-- Name: issue_graphql_placeholder; Type: EVENT TRIGGER; Schema: -; Owner: -
--

CREATE EVENT TRIGGER issue_graphql_placeholder ON sql_drop
         WHEN TAG IN ('DROP EXTENSION')
   EXECUTE FUNCTION extensions.set_graphql_placeholder();


--
-- Name: issue_pg_cron_access; Type: EVENT TRIGGER; Schema: -; Owner: -
--

CREATE EVENT TRIGGER issue_pg_cron_access ON ddl_command_end
         WHEN TAG IN ('CREATE EXTENSION')
   EXECUTE FUNCTION extensions.grant_pg_cron_access();


--
-- Name: issue_pg_graphql_access; Type: EVENT TRIGGER; Schema: -; Owner: -
--

CREATE EVENT TRIGGER issue_pg_graphql_access ON ddl_command_end
         WHEN TAG IN ('CREATE EXTENSION')
   EXECUTE FUNCTION extensions.grant_pg_graphql_access();


--
-- Name: issue_pg_net_access; Type: EVENT TRIGGER; Schema: -; Owner: -
--

CREATE EVENT TRIGGER issue_pg_net_access ON ddl_command_end
         WHEN TAG IN ('CREATE EXTENSION')
   EXECUTE FUNCTION extensions.grant_pg_net_access();


--
-- Name: pgrst_ddl_watch; Type: EVENT TRIGGER; Schema: -; Owner: -
--

CREATE EVENT TRIGGER pgrst_ddl_watch ON ddl_command_end
   EXECUTE FUNCTION extensions.pgrst_ddl_watch();


--
-- Name: pgrst_drop_watch; Type: EVENT TRIGGER; Schema: -; Owner: -
--

CREATE EVENT TRIGGER pgrst_drop_watch ON sql_drop
   EXECUTE FUNCTION extensions.pgrst_drop_watch();


--
-- PostgreSQL database dump complete
--

\unrestrict gpvRaS4U6IYEXDNwdZbgUMz3yLZkeO6csMgPrST7EGRLJZ9lphhhxXRAvKMQ0ME

