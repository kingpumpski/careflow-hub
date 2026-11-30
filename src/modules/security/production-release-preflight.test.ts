import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

const preflight = readFileSync(
  resolve(process.cwd(), "supabase/diagnostics/production-release-preflight.sql"),
  "utf8",
);

describe("production release preflight safety", () => {
  it("checks RBAC object and column presence without statically querying optional tables", () => {
    expect(preflight).toContain("to_regclass('public.app_permissions')");
    expect(preflight).toContain("to_regclass('public.role_permissions')");
    expect(preflight).toContain("to_regclass('public.user_permission_overrides')");
    expect(preflight).toContain("to_regclass('public.user_roles')");
    expect(preflight).toContain("information_schema.columns");
    expect(preflight).not.toMatch(/FROM public\\.(?:role_permissions|app_permissions|user_permission_overrides|user_roles)\\b/i);
  });

  it("marks live role-grant rows for review rather than crashing on a missing RBAC relation", () => {
    expect(preflight).toContain("REVIEW: RBAC table structure is checked above");
    expect(preflight).toContain("WHEN observed LIKE 'REVIEW:%' THEN 'REVIEW'");
  });

  it("handles an absent private schema and absent database roles without raising lookup errors", () => {
    expect(preflight).toContain("p.pronamespace = to_regnamespace('security_internal')");
    expect(preflight).toContain("FROM pg_roles r WHERE r.rolname = 'authenticated'");
    expect(preflight).toContain("FROM pg_roles r WHERE r.rolname = 'anon'");
    expect(preflight).not.toContain("p.pronamespace = 'security_internal'::regnamespace");
  });
});
