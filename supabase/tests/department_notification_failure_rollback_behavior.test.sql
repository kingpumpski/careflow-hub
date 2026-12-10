-- Verify department mutations, audit writes and notification delivery are atomic.
-- If the notification insert fails, the original mutation and audit event must roll back.
-- Disposable PostgreSQL migration replay only; all fixtures and DDL roll back.
BEGIN;

DO $setup$
DECLARE
  v_admin uuid := '9b7c2d3e-4f50-4162-9234-500000000101';
  v_subject uuid := '9b7c2d3e-4f50-4162-9234-500000000102';
  v_facility uuid;
  v_department uuid;
  v_failed boolean := false;
  v_membership_count integer;
  v_audit_count integer;
  v_notification_count integer;
BEGIN
  INSERT INTO auth.users(
    id,aud,role,email,encrypted_password,email_confirmed_at,
    raw_app_meta_data,raw_user_meta_data,created_at,updated_at
  ) VALUES
    (v_admin,'authenticated','authenticated','dept-rollback-admin@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (v_subject,'authenticated','authenticated','dept-rollback-subject@example.invalid','test-hash',now(),'{}','{}',now(),now())
  ON CONFLICT (id) DO NOTHING;

  UPDATE public.user_roles SET role='superuser'::public.app_role WHERE user_id=v_admin;
  UPDATE public.user_roles SET role='claims_officer'::public.app_role WHERE user_id=v_subject;

  IF NOT EXISTS (
    SELECT 1 FROM public.user_roles
     WHERE user_id=v_admin AND role='superuser'::public.app_role
  ) THEN
    RAISE EXCEPTION 'Rollback test requires a system superuser fixture';
  END IF;

  PERFORM set_config('request.jwt.claim.sub',v_admin::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_admin,'role','authenticated')::text,true);

  SELECT created.facility_id INTO v_facility
    FROM public.create_facility_with_owner('DROLLBACK','Department Rollback','GH','Africa/Accra','GHS','DD/MM/YYYY') created;
  PERFORM * FROM public.add_facility_member_by_email(v_facility,'dept-rollback-subject@example.invalid','viewer');
  v_department := public.create_facility_department(v_facility,'rollback-test','Rollback Test','Notification atomicity fixture');

  -- Inject a deterministic notification failure only for department access events.
  CREATE FUNCTION pg_temp.reject_department_notification()
  RETURNS trigger
  LANGUAGE plpgsql
  AS $trigger$
  BEGIN
    IF NEW.title = 'Department access activity' THEN
      RAISE EXCEPTION 'Injected department notification delivery failure';
    END IF;
    RETURN NEW;
  END;
  $trigger$;

  CREATE TRIGGER test_reject_department_notification
    BEFORE INSERT ON public.notifications
    FOR EACH ROW
    EXECUTE FUNCTION pg_temp.reject_department_notification();

  BEGIN
    PERFORM public.set_department_member(
      v_department,v_subject,true,false,'Rollback when notification delivery fails'
    );
  EXCEPTION WHEN OTHERS THEN
    v_failed := true;
  END;

  IF NOT v_failed THEN
    RAISE EXCEPTION 'Department membership mutation unexpectedly succeeded despite notification failure';
  END IF;

  SELECT count(*) INTO v_membership_count
    FROM public.department_memberships
   WHERE department_id=v_department AND user_id=v_subject;

  SELECT count(*) INTO v_audit_count
    FROM public.audit_logs
   WHERE table_name='department_memberships'
     AND new_data->>'department_id'=v_department::text
     AND new_data->>'user_id'=v_subject::text;

  SELECT count(*) INTO v_notification_count
    FROM public.notifications
   WHERE title='Department access activity'
     AND entity_type='department_memberships'
     AND facility_id=v_facility
     AND user_id IN (v_admin,v_subject);

  IF v_membership_count <> 0 OR v_audit_count <> 0 OR v_notification_count <> 0 THEN
    RAISE EXCEPTION
      'Notification failure did not roll back the full transaction (membership %, audit %, notification %)',
      v_membership_count,v_audit_count,v_notification_count;
  END IF;

  DROP TRIGGER test_reject_department_notification ON public.notifications;
  DROP FUNCTION pg_temp.reject_department_notification();
END;
$setup$;

ROLLBACK;
