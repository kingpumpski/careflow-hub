import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

const preflight = readFileSync(
  resolve(process.cwd(), "supabase/diagnostics/production-release-preflight.sql"),
  "utf8",
);

describe("production release preflight safety", () => {
  it("checks RBAC object and column presence before dynamically querying optional tables", () => {
    expect(preflight).toContain("to_regclass('public.app_permissions')");
    expect(preflight).toContain("to_regclass('public.role_permissions')");
    expect(preflight).toContain("to_regclass('public.user_permission_overrides')");
    expect(preflight).toContain("to_regclass('public.user_roles')");
    expect(preflight).toContain("information_schema.columns");
    expect(preflight).toContain("query_to_xml(");
    expect(preflight).toContain("FROM public.role_permissions rp");
    expect(preflight).toContain("FROM public.app_permissions ap");
  });

  it("guards dynamic role-grant verification on the complete RBAC schema contract", () => {
    expect(preflight).toContain("schema_check.observed <> 'supported RBAC relation and column contract'");
    expect(preflight).toContain("REVIEW: RBAC schema is incomplete");
    expect(preflight).toContain("coalesce(to_jsonb(rp)->>'granted', 'true') = 'true'");
    expect(preflight).toContain("WHEN observed LIKE 'REVIEW:%' THEN 'REVIEW'");
  });

  it("handles an absent private schema and absent database roles without raising lookup errors", () => {
    expect(preflight).toContain("p.pronamespace = to_regnamespace('security_internal')");
    expect(preflight).toContain("FROM pg_roles r WHERE r.rolname = 'authenticated'");
    expect(preflight).toContain("FROM pg_roles r WHERE r.rolname = 'anon'");
    expect(preflight).not.toContain("p.pronamespace = 'security_internal'::regnamespace");
  });
});
