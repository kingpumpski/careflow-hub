DO $test$
DECLARE v_select text; v_insert text; v_update_using text; v_update_check text; v_delete text;
BEGIN
 SELECT qual INTO v_select FROM pg_policies WHERE schemaname='public' AND tablename='claims_settlement_periods' AND policyname='claims_settlement_period_select';
 SELECT with_check INTO v_insert FROM pg_policies WHERE schemaname='public' AND tablename='claims_settlement_periods' AND policyname='claims_settlement_period_insert';
 SELECT qual,with_check INTO v_update_using,v_update_check FROM pg_policies WHERE schemaname='public' AND tablename='claims_settlement_periods' AND policyname='claims_settlement_period_update';
 SELECT qual INTO v_delete FROM pg_policies WHERE schemaname='public' AND tablename='claims_settlement_periods' AND policyname='claims_settlement_period_delete';
 IF v_select IS NULL OR position('claims.settlement.read' IN v_select)=0 OR position('payments.read' IN v_select)=0 THEN RAISE EXCEPTION 'Settlement reads must require facility access and a dedicated settlement or payment-read permission'; END IF;
 IF v_insert IS NULL OR position('claims.settlement.write' IN v_insert)=0 OR position('payments.write' IN v_insert)=0 THEN RAISE EXCEPTION 'Settlement inserts must require facility access and a dedicated settlement or payment-write permission'; END IF;
 IF v_update_using IS NULL OR position('claims.settlement.write' IN v_update_using)=0 OR position('payments.write' IN v_update_using)=0 OR v_update_check IS NULL OR position('claims.settlement.write' IN v_update_check)=0 OR position('payments.write' IN v_update_check)=0 THEN RAISE EXCEPTION 'Settlement updates must require facility access and a dedicated settlement or payment-write permission'; END IF;
 IF v_delete IS NULL OR position('superuser' IN v_delete)=0 OR position('admin' IN v_delete)=0 THEN RAISE EXCEPTION 'Settlement deletion must remain restricted to system administrators'; END IF;
END;
$test$;
