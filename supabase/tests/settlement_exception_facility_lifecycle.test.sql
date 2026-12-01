-- Disposable two-facility settlement exception lifecycle and isolation test.
BEGIN;
DO $setup$
DECLARE
 a uuid := '9a7b1c2d-3e4f-4051-8123-200000000001';
 b uuid := '9a7b1c2d-3e4f-4051-8123-200000000002';
 fa uuid; fb uuid; ia uuid; ib uuid; pa uuid; pb uuid;
BEGIN
 INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
 VALUES (a,'authenticated','authenticated','settle-a@example.invalid','test-hash',now(),'{}','{}',now(),now()),
        (b,'authenticated','authenticated','settle-b@example.invalid','test-hash',now(),'{}','{}',now(),now())
 ON CONFLICT(id) DO NOTHING;
 UPDATE public.user_roles SET role='superuser'::public.app_role WHERE user_id IN(a,b);
 PERFORM set_config('request.jwt.claim.sub',a::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 SELECT x.facility_id INTO fa FROM public.create_facility_with_owner('SETTLE-RLS-A','Settlement RLS A','GH','Africa/Accra','GHS','DD/MM/YYYY') x;
 PERFORM set_config('request.jwt.claim.sub',b::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated')::text,true);
 SELECT x.facility_id INTO fb FROM public.create_facility_with_owner('SETTLE-RLS-B','Settlement RLS B','GH','Africa/Accra','GHS','DD/MM/YYYY') x;
 IF fa IS NULL OR fb IS NULL OR fa=fb THEN RAISE EXCEPTION 'Distinct facility fixtures required'; END IF;
 -- Test-only bootstrap: production rate changes remain guarded by the admin RPC.
 UPDATE public.facilities
    SET settings = jsonb_set(COALESCE(settings,'{}'::jsonb),'{withholding_tax_rate}','7.5'::jsonb,true)
  WHERE id IN(fa,fb);
 DELETE FROM public.user_roles WHERE user_id IN(a,b);
 INSERT INTO public.user_roles(user_id,role) VALUES(a,'accounts_officer'),(b,'accounts_officer');
 PERFORM set_config('request.jwt.claim.sub',a::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 INSERT INTO public.insurance_companies(company_name,facility_id) VALUES('Settlement insurer A',fa) RETURNING id INTO ia;
 INSERT INTO public.claims_settlement_periods(facility_id,insurance_company_id,period_start,period_end,period_type,total_claims_submitted,withholding_tax_rate,settlement_status,created_by)
 VALUES(fa,ia,'2026-01-01','2026-01-31','month',1000,7.5,'awaiting_payment',a) RETURNING id INTO pa;
 PERFORM set_config('request.jwt.claim.sub',b::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated')::text,true);
 INSERT INTO public.insurance_companies(company_name,facility_id) VALUES('Settlement insurer B',fb) RETURNING id INTO ib;
 INSERT INTO public.claims_settlement_periods(facility_id,insurance_company_id,period_start,period_end,period_type,total_claims_submitted,withholding_tax_rate,settlement_status,created_by)
 VALUES(fb,ib,'2026-01-01','2026-01-31','month',2000,7.5,'awaiting_payment',b) RETURNING id INTO pb;
 PERFORM set_config('test.settle_user_a',a::text,true);
 PERFORM set_config('test.settle_user_b',b::text,true);
 PERFORM set_config('test.settle_facility_a',fa::text,true);
 PERFORM set_config('test.settle_period_a',pa::text,true);
 PERFORM set_config('test.settle_period_b',pb::text,true);
END $setup$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub',current_setting('test.settle_user_a'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('test.settle_user_a'),'role','authenticated')::text,true);
DO $facility_a$
DECLARE eid uuid; st text; n integer;
BEGIN
 SELECT (public.record_settlement_exception(current_setting('test.settle_period_a')::uuid,'payment_variance','warning','Payment variance','Advice differs from submitted amount.')).id INTO eid;
 IF eid IS NULL THEN RAISE EXCEPTION 'Exception creation returned no id'; END IF;
 SELECT (public.transition_settlement_exception_atomic(eid,'under_review','Assigned for review.')).status INTO st;
 IF st <> 'under_review' THEN RAISE EXCEPTION 'Expected under_review, got %',st; END IF;
 SELECT (public.transition_settlement_exception_atomic(eid,'resolved','Reconciled to insurer advice.')).status INTO st;
 IF st <> 'resolved' THEN RAISE EXCEPTION 'Expected resolved, got %',st; END IF;
 PERFORM public.transition_settlement_exception_atomic(eid,'resolved','Idempotent repeated state.');
 PERFORM set_config('test.settle_exception_a',eid::text,true);
 SELECT count(*) INTO n FROM public.settlement_exception_audit_events WHERE exception_id=eid;
 IF n <> 3 THEN RAISE EXCEPTION 'Expected three audit events, got %',n; END IF;
END $facility_a$;

SELECT set_config('request.jwt.claim.sub',current_setting('test.settle_user_b'),true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',current_setting('test.settle_user_b'),'role','authenticated')::text,true);
DO $facility_b$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM public.settlement_exceptions WHERE settlement_period_id=current_setting('test.settle_period_a')::uuid;
 IF n <> 0 THEN RAISE EXCEPTION 'Facility B read Facility A exception'; END IF;
 SELECT count(*) INTO n FROM public.settlement_exception_audit_events WHERE facility_id=current_setting('test.settle_facility_a')::uuid;
 IF n <> 0 THEN RAISE EXCEPTION 'Facility B read Facility A audit events'; END IF;
 BEGIN
  PERFORM public.record_settlement_exception(current_setting('test.settle_period_a')::uuid,'missing_payment_advice','critical','Unauthorized','Must be rejected.');
  RAISE EXCEPTION 'Facility B created exception against Facility A period';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 BEGIN
  PERFORM public.transition_settlement_exception_atomic(
   current_setting('test.settle_exception_a')::uuid,
   'waived','Must be rejected.');
  RAISE EXCEPTION 'Facility B transitioned Facility A exception';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 BEGIN
  INSERT INTO public.settlement_exceptions(facility_id,settlement_period_id,type,severity,title,description)
  VALUES(current_setting('test.settle_facility_a')::uuid,current_setting('test.settle_period_a')::uuid,'payment_variance','warning','Direct write','Must be denied.');
  RAISE EXCEPTION 'Direct authenticated insert was not denied';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $facility_b$;
ROLLBACK;
