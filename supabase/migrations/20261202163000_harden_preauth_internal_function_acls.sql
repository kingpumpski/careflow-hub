-- Make client-facing internal execution grants explicit for the
-- pre-authorization transition helper, and remove unnecessary client EXECUTE
-- privileges from the trigger-only lifecycle guard.
--
-- The public transition wrapper is SECURITY INVOKER, so authenticated callers
-- must retain EXECUTE on the internal transition function. The trigger guard
-- runs as a trigger and does not require client EXECUTE privileges.

REVOKE ALL ON FUNCTION security_internal.transition_preauthorization_atomic(uuid,text,text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION security_internal.transition_preauthorization_atomic(uuid,text,text)
  TO authenticated;

REVOKE ALL ON FUNCTION security_internal.guard_preauth_lifecycle_mutation()
  FROM PUBLIC, anon, authenticated;

COMMENT ON FUNCTION security_internal.transition_preauthorization_atomic(uuid,text,text)
IS 'Internal SECURITY DEFINER implementation invoked by the SECURITY INVOKER public transition RPC; execution is limited to authenticated callers and the function enforces permission and facility checks.';

COMMENT ON FUNCTION security_internal.guard_preauth_lifecycle_mutation()
IS 'Trigger-only lifecycle guard. Client roles must not invoke it directly; PostgreSQL executes it through the installed trigger.';
