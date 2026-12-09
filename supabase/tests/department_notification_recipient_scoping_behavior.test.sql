-- Multi-facility behavioral regression for department notification routing.
-- Runs only in disposable PostgreSQL migration replay; all fixtures roll back.
BEGIN;

DO $fixtures$
DECLARE
  v_admin uuid := '9b7c2d3e-4f50-4162-9234-500000000001';
  v_subject uuid := '9b7c2d3e-4f50-4162-9234-500000000002';
  v_supervisor_a uuid := '9b7c2d3e-4f50-4162-9234-500000000003';
  v_member_a uuid := '9b7c2d3e-4f50-4162-9234-500000000004';
  v_supervisor_b uuid := '9b7c2d3e-4f50-4162-9234-500000000005';
  v_supervisor_c uuid := '9b7c2d3e-4f50-4162-9234-500000000006';
  v_facility_a uuid;
  v_facility_b uuid;
  v_department_a uuid;
  v_department_b uuid;
  v_department_c uuid;
  v_audit_id uuid;
BEGIN
  INSERT INTO auth.users(
    id,aud,role,email,encrypted_password,email_confirmed_at,
    raw_app_meta_data,raw_user_meta_data,created_at,updated_at
  ) VALUES
    (v_admin,'authenticated','authenticated','dept-notify-admin@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (v_subject,'authenticated','authenticated','dept-notify-subject@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (v_supervisor_a,'authenticated','authenticated','dept-notify-supervisor-a@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (v_member_a,'authenticated','authenticated','dept-notify-member-a@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (v_supervisor_b,'authenticated','authenticated','dept-notify-supervisor-b@example.invalid','test-hash',now(),'{}','{}',now(),now()),
    (v_supervisor_c,'authenticated','authenticated','dept-notify-supervisor-c@example.invalid','test-hash',now(),'{}','{}',now(),now())
  ON CONFLICT (id) DO NOTHING;

  UPDATE public.user_roles SET role='superuser'::public.app_role WHERE user_id=v_admin;
  UPDATE public.user_roles SET role='claims_officer'::public.app_role
   WHERE user_id IN (v_subject,v_supervisor_a,v_member_a,v_supervisor_b,v_supervisor_c);

  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id=v_admin AND role='superuser'::public.app_role) THEN
    RAISE EXCEPTION 'Department notification test requires a system superuser fixture';
  END IF;

  PERFORM set_config('request.jwt.claim.sub',v_admin::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_admin,'role','authenticated')::text,true);

  SELECT created.facility_id INTO v_facility_a
    FROM public.create_facility_with_owner('DNTFY-A','Department Notify A','GH','Africa/Accra','GHS','DD/MM/YYYY') created;
  SELECT created.facility_id INTO v_facility_b
    FROM public.create_facility_with_owner('DNTFY-B','Department Notify B','GH','Africa/Accra','GHS','DD/MM/YYYY') created;

  PERFORM * FROM public.add_facility_member_by_email(v_facility_a,'dept-notify-subject@example.invalid','viewer');
  PERFORM * FROM public.add_facility_member_by_email(v_facility_a,'dept-notify-supervisor-a@example.invalid','viewer');
  PERFORM * FROM public.add_facility_member_by_email(v_facility_a,'dept-notify-member-a@example.invalid','viewer');
  PERFORM * FROM public.add_facility_member_by_email(v_facility_a,'dept-notify-supervisor-b@example.invalid','viewer');
  PERFORM * FROM public.add_facility_member_by_email(v_facility_b,'dept-notify-supervisor-c@example.invalid','viewer');

  v_department_a := public.create_facility_department(v_facility_a,'claims-a','Claims A','Notification isolation fixture');
  v_department_b := public.create_facility_department(v_facility_a,'accounts-b','Accounts B','Notification isolation fixture');
  v_department_c := public.create_facility_department(v_facility_b,'claims-c','Claims C','Notification isolation fixture');

  PERFORM public.set_department_member(v_department_a,v_subject,true,false,'Notification subject fixture');
  PERFORM public.set_department_member(v_department_a,v_supervisor_a,true,true,'Active supervisor fixture');
  PERFORM public.set_department_member(v_department_a,v_member_a,true,false,'Unrelated department member fixture');
  PERFORM public.set_department_member(v_department_b,v_supervisor_b,true,true,'Other department supervisor fixture');
  PERFORM public.set_department_member(v_department_c,v_supervisor_c,true,true,'Other facility supervisor fixture');

  INSERT INTO public.audit_logs(table_name,record_id,action,new_data,changed_by)
  VALUES (
    'department_permission_grants',
    'synthetic-department-grant',
    'grant',
    jsonb_build_object('department_id',v_department_a,'user_id',v_subject),
    v_admin
  )
  RETURNING id INTO v_audit_id;

  IF v_facility_a IS NULL OR v_facility_b IS NULL OR v_department_a IS NULL
     OR v_department_b IS NULL OR v_department_c IS NULL OR v_audit_id IS NULL THEN
    RAISE EXCEPTION 'Department notification fixture creation was incomplete';
  END IF;

  PERFORM set_config('test.department_notification_audit_id',v_audit_id::text,true);
  PERFORM set_config('test.department_notification_subject',v_subject::text,true);
  PERFORM set_config('test.department_notification_supervisor_a',v_supervisor_a::text,true);
  PERFORM set_config('test.department_notification_member_a',v_member_a::text,true);
  PERFORM set_config('test.department_notification_supervisor_b',v_supervisor_b::text,true);
  PERFORM set_config('test.department_notification_supervisor_c',v_supervisor_c::text,true);
  PERFORM set_config('test.department_notification_admin',v_admin::text,true);
  PERFORM set_config('test.department_notification_facility_a',v_facility_a::text,true);
END;
$fixtures$;

DO $assertions$
DECLARE
  v_audit_id uuid := current_setting('test.department_notification_audit_id')::uuid;
  v_subject uuid := current_setting('test.department_notification_subject')::uuid;
  v_supervisor_a uuid := current_setting('test.department_notification_supervisor_a')::uuid;
  v_member_a uuid := current_setting('test.department_notification_member_a')::uuid;
  v_supervisor_b uuid := current_setting('test.department_notification_supervisor_b')::uuid;
  v_supervisor_c uuid := current_setting('test.department_notification_supervisor_c')::uuid;
  v_admin uuid := current_setting('test.department_notification_admin')::uuid;
  v_facility_a uuid := current_setting('test.department_notification_facility_a')::uuid;
  v_count integer;
BEGIN
  -- Intended recipients: affected subject, actor, and active supervisor of
  -- the exact department. Each receives one notification for this audit row.
  FOREACH v_count IN ARRAY ARRAY[1,2,3] LOOP
    NULL;
  END LOOP;

  SELECT count(*) INTO v_count
    FROM public.notifications
   WHERE source_audit_log_id=v_audit_id
     AND user_id IN (v_subject,v_admin,v_supervisor_a);
  IF v_count <> 3 THEN
    RAISE EXCEPTION 'Expected exactly three intended recipients (subject, actor, exact-department supervisor); found %',v_count;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.notifications
     WHERE source_audit_log_id=v_audit_id
       AND user_id IN (v_member_a,v_supervisor_b,v_supervisor_c)
  ) THEN
    RAISE EXCEPTION 'An ordinary member, another department supervisor, or another facility supervisor received a department notification';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.notifications
     WHERE source_audit_log_id=v_audit_id
       AND (facility_id IS DISTINCT FROM v_facility_a
         OR title <> 'Department access activity'
         OR message NOT LIKE 'A department access change was recorded by %'
         OR metadata ? 'permission_key'
         OR metadata ? 'reason')
  ) THEN
    RAISE EXCEPTION 'Department notification facility scope or summary-only payload is invalid';
  END IF;
END;
$assertions$;

ROLLBACK;
