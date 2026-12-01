import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

const diagnostic = readFileSync(
  resolve(process.cwd(), "supabase/diagnostics/core-operational-facility-rls-release-check.sql"),
  "utf8",
);

describe("core operational facility RLS release diagnostic", () => {
  it("is explicitly read-only and covers all eight facility-owned operational tables", () => {
    expect(diagnostic).toContain("-- READ ONLY");
    for (const table of [
      "insurance_companies", "client_companies", "doctors", "procedures",
      "patients", "claims", "payments", "withholding_tax",
    ]) expect(diagnostic).toContain(`('${table}')`);
    expect(diagnostic).toContain("information_schema.columns");
    expect(diagnostic).toContain("relrowsecurity");
  });

  it("checks the exact facility-scoped operation policies and both update boundaries", () => {
    for (const token of [
      "facility_id is not null", "user_has_facility_access",
      "BLOCKED_USING_FACILITY_SCOPE", "BLOCKED_CHECK_FACILITY_SCOPE",
      "BLOCKED_UPDATE_USING_PERMISSION", "authenticated_permissive_policy_count <> 4",
      "public_permissive_policy_count > 0", "BLOCKED_PUBLIC_POLICY",
      "anon_permissive_policy_count > 0", "anon_select_granted", "BLOCKED_ANON_ACCESS",
    ]) expect(diagnostic).toContain(token);
    expect(diagnostic).toContain("BLOCKED_DELETE_ADMIN_SCOPE");
    expect(diagnostic).toContain("BLOCKED_UNRESTRICTED_PREDICATE");
  });

  it("fails closed on PUBLIC and anon policies that can bypass authenticated facility scoping", () => {
    expect(diagnostic).toContain("\'public\' = ANY(p.roles)");
    expect(diagnostic).toContain("\'anon\' = ANY(p.roles)");
    expect(diagnostic).toContain("has_table_privilege(\'anon\'");
  });

  it("requires the table-specific workflow permissions", () => {
    for (const permission of [
      "masterdata.write", "claims.read", "claims.write", "preauth.read",
      "preauth.write", "payments.read", "payments.write", "ledger.read",
      "ledger.write", "reports.read",
    ]) expect(diagnostic).toContain(permission);
  });

  it("does not mutate production data, permissions, RLS, or migration history", () => {
    expect(diagnostic).not.toMatch(/\b(INSERT\s+INTO|UPDATE\s+public\.|DELETE\s+FROM|ALTER\s+TABLE|CREATE\s+POLICY|DROP\s+POLICY|GRANT\s+|REVOKE\s+)\b/i);
  });
});
