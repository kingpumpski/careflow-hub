-- Pin SECURITY DEFINER trigger/helper functions to an empty search_path.
-- All relation references in these bodies are schema-qualified. Built-in
-- PostgreSQL functions remain available through the implicit pg_catalog path.
-- No EXECUTE grants, trigger bindings, or function bodies are changed.

ALTER FUNCTION public.audit_trigger_fn()
  SET search_path TO '';

ALTER FUNCTION public.handle_new_user()
  SET search_path TO '';

ALTER FUNCTION public.has_role(uuid, public.app_role)
  SET search_path TO '';

ALTER FUNCTION security_internal.set_preauth_request_number()
  SET search_path TO '';
