-- Restore a single, role-authoritative administrator model across the
-- private permission helper, facility-access helper and browser permission RPC.
-- Forward-only repair; supports both observed deployed RBAC schema variants.
-- No role assignments, user overrides, facility memberships or business rows change.

DO $administrator_permission_consistency$
DECLARE
  v_role_grant_predicate text;
  v_override_column text;
  v_catalog_column text;
  v_override_grant_predicate text;
BEGIN
  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'role_permissions'
        AND column_name = 'granted'
    ) THEN 'rp.granted = true'
    ELSE 'true'
  END
  INTO v_role_grant_predicate;

  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'user_permission_overrides'
        AND column_name = 'allowed'
    ) THEN 'allowed'
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'user_permission_overrides'
        AND column_name = 'granted'
    ) THEN 'granted'
    ELSE NULL
  END
  INTO v_override_column;

  SELECT CASE
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'app_permissions'
        AND column_name = 'permission_key'
    ) THEN 'permission_key'
    WHEN EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'app_permissions'
        AND column_name = 'key'
    ) THEN 'key'
    ELSE NULL
  END
  INTO v_catalog_column;

  IF v_override_column IS NULL THEN
    RAISE EXCEPTION 'Unsupported user_permission_overrides schema: expected allowed or granted';
  END IF;
  IF v_catalog_column IS NULL THEN
    RAISE EXCEPTION 'Unsupported app_permissions schema: expected permission_key or key';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'role_permissions'
      AND column_name = 'permission_key'
  ) THEN
    RAISE EXCEPTION 'Unsupported role_permissions schema: expected permission_key';
  END IF;

  v_override_grant_predicate := format('uo.%I = true', v_override_column);

  EXECUTE format($ddl$
    CREATE OR REPLACE FUNCTION security_internal.current_user_has_permission(
      p_permission_key text
    )
    RETURNS boolean
    LANGUAGE sql
    STABLE
    SECURITY DEFINER
    SET search_path = ''
    AS $function$
      SELECT
        security_internal.current_user_has_any_role(
          ARRAY['superuser','admin']::public.app_role[]
        )
        OR EXISTS (
          SELECT 1
          FROM public.user_permission_overrides uo
          WHERE uo.user_id = (SELECT auth.uid())
            AND uo.permission_key = p_permission_key
            AND uo.%I = true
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
              AND %s
          )
        );
    $function$;
  $ddl$, v_override_column, v_role_grant_predicate);

  CREATE OR REPLACE FUNCTION security_internal.user_has_facility_access(
    p_facility_id uuid
  )
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path = ''
  AS $function$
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
  $function$;

  EXECUTE format($ddl$
    CREATE OR REPLACE FUNCTION public.get_my_permissions()
    RETURNS TABLE(permission_key text)
    LANGUAGE sql
    STABLE
    SECURITY DEFINER
    SET search_path = ''
    AS $function$
      SELECT ap.%I::text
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
        AND %s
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
        AND %s
        AND NOT EXISTS (
          SELECT 1 FROM public.user_roles ar
          WHERE ar.user_id = (SELECT auth.uid())
            AND ar.role::text IN ('superuser', 'admin')
        );
    $function$;
  $ddl$, v_catalog_column, v_role_grant_predicate, v_override_grant_predicate);
END;
$administrator_permission_consistency$;

-- Keep the legacy public facility helper semantically identical to the private
-- helper used by RLS. CREATE OR REPLACE preserves its existing execution ACL.
CREATE OR REPLACE FUNCTION public.user_has_facility_access(p_facility_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT security_internal.user_has_facility_access(p_facility_id);
$function$;

-- Explicitly retain the intended authenticated RPC boundary. The private helper
-- is available to authenticated RLS evaluation but never to anon/PUBLIC.
REVOKE ALL ON FUNCTION security_internal.current_user_has_permission(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.current_user_has_permission(text)
  TO authenticated;

REVOKE ALL ON FUNCTION security_internal.user_has_facility_access(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.user_has_facility_access(uuid)
  TO authenticated;

REVOKE ALL ON FUNCTION public.get_my_permissions()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_permissions()
  TO authenticated;

COMMENT ON FUNCTION security_internal.current_user_has_permission(text) IS
  'Effective permission helper: superuser/admin roles bypass ordinary permission overrides; ordinary users retain explicit-denial precedence.';
COMMENT ON FUNCTION security_internal.user_has_facility_access(uuid) IS
  'Facility access helper: superuser/admin roles bypass facility membership; ordinary users require active membership.';
COMMENT ON FUNCTION public.user_has_facility_access(uuid) IS
  'Public legacy facility helper delegates to the same private, role-authoritative facility-access predicate.';
COMMENT ON FUNCTION public.get_my_permissions() IS
  'Returns the full permission catalogue to superuser/admin; ordinary users receive role permissions and allowed overrides minus explicit denials.';

-- Seed dedicated claims-settlement permissions without granting general payment/ledger write.
DO $claims_settlement_permission_seed$
DECLARE v_catalog_key text; v_has_category boolean; v_has_role_granted boolean;
BEGIN
 SELECT CASE WHEN EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='app_permissions' AND column_name='key') THEN 'key'
 WHEN EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='app_permissions' AND column_name='permission_key') THEN 'permission_key' ELSE NULL END INTO v_catalog_key;
 IF v_catalog_key IS NULL THEN RAISE EXCEPTION 'Unsupported app_permissions schema'; END IF;
 v_has_category:=EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='app_permissions' AND column_name='category');
 v_has_role_granted:=EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='role_permissions' AND column_name='granted');
 IF v_has_category THEN
  EXECUTE format('INSERT INTO public.app_permissions (%I,label,category,description) VALUES ($1,$2,$3,$4),($5,$6,$3,$7) ON CONFLICT (%I) DO UPDATE SET label=EXCLUDED.label,description=EXCLUDED.description',v_catalog_key,v_catalog_key)
  USING 'claims.settlement.read','View claim settlement advice','Claims','View insurer payment advice, approved claim amounts and confirmed WHT for claims reconciliation.','claims.settlement.write','Record claim settlement advice','Create and update claim settlement periods and record actual payment-advice figures without granting general payment or ledger write access.';
 ELSE
  EXECUTE format('INSERT INTO public.app_permissions (%I,label,description) VALUES ($1,$2,$3),($4,$5,$6) ON CONFLICT (%I) DO UPDATE SET label=EXCLUDED.label,description=EXCLUDED.description',v_catalog_key,v_catalog_key)
  USING 'claims.settlement.read','View claim settlement advice','View insurer payment advice, approved claim amounts and confirmed WHT for claims reconciliation.','claims.settlement.write','Record claim settlement advice','Create and update claim settlement periods and record actual payment-advice figures without granting general payment or ledger write access.';
 END IF;
 IF v_has_role_granted THEN
  INSERT INTO public.role_permissions(role,permission_key,granted) VALUES ('superuser','claims.settlement.read',true),('superuser','claims.settlement.write',true),('admin','claims.settlement.read',true),('admin','claims.settlement.write',true),('claims_officer','claims.settlement.read',true),('claims_officer','claims.settlement.write',true)
  ON CONFLICT(role,permission_key) DO UPDATE SET granted=EXCLUDED.granted;
 ELSE
  INSERT INTO public.role_permissions(role,permission_key) VALUES ('superuser','claims.settlement.read'),('superuser','claims.settlement.write'),('admin','claims.settlement.read'),('admin','claims.settlement.write'),('claims_officer','claims.settlement.read'),('claims_officer','claims.settlement.write')
  ON CONFLICT(role,permission_key) DO NOTHING;
 END IF;
END;
$claims_settlement_permission_seed$;

-- Enforce the dedicated claims-settlement permissions at the database boundary.
DROP POLICY IF EXISTS claims_settlement_period_select ON public.claims_settlement_periods;
CREATE POLICY claims_settlement_period_select ON public.claims_settlement_periods FOR SELECT TO authenticated
USING (public.user_has_facility_access(facility_id) AND (public.current_user_has_permission('payments.read') OR public.current_user_has_permission('claims.settlement.read')));

DROP POLICY IF EXISTS claims_settlement_period_insert ON public.claims_settlement_periods;
CREATE POLICY claims_settlement_period_insert ON public.claims_settlement_periods FOR INSERT TO authenticated
WITH CHECK (public.user_has_facility_access(facility_id) AND created_by=(SELECT auth.uid())
AND public.current_user_has_any_role(ARRAY['superuser','admin','claims_officer','accounts_officer']::public.app_role[])
AND (public.current_user_has_permission('payments.write') OR public.current_user_has_permission('claims.settlement.write')));

DROP POLICY IF EXISTS claims_settlement_period_update ON public.claims_settlement_periods;
CREATE POLICY claims_settlement_period_update ON public.claims_settlement_periods FOR UPDATE TO authenticated
USING (public.user_has_facility_access(facility_id)
AND public.current_user_has_any_role(ARRAY['superuser','admin','claims_officer','accounts_officer']::public.app_role[])
AND (public.current_user_has_permission('payments.write') OR public.current_user_has_permission('claims.settlement.write')))
WITH CHECK (public.user_has_facility_access(facility_id)
AND public.current_user_has_any_role(ARRAY['superuser','admin','claims_officer','accounts_officer']::public.app_role[])
AND (public.current_user_has_permission('payments.write') OR public.current_user_has_permission('claims.settlement.write')));
