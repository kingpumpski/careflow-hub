import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";

const diagnostic = readFileSync(
  resolve(process.cwd(), "supabase/diagnostics/wht-facility-letterhead-release-check.sql"),
  "utf8",
);

describe("WHT and letterhead release diagnostic", () => {
  it("keeps the diagnostic read-only and checks certificate-backed accounting prerequisites", () => {
    expect(diagnostic).toContain("-- READ ONLY.");
    expect(diagnostic).toContain("public.withholding_tax_receipts");
    expect(diagnostic).toContain("public.record_withholding_tax_receipt(uuid,text,date,date,numeric,text)");
    expect(diagnostic).toContain("public.get_configured_withholding_tax_rate(uuid)");
    expect(diagnostic).toContain("certified_withholding_tax_amount");
    expect(diagnostic).toContain("provisional_withholding_tax_amount");
    expect(diagnostic).toContain("actual_withholding_tax_amount");
    expect(diagnostic).toContain("certified_wht_ledger_immutable");
    expect(diagnostic).toContain("authenticated SELECT only; direct INSERT/UPDATE/DELETE denied");
    expect(diagnostic).toContain("CASE WHEN to_regclass('public.withholding_tax_receipts') IS NULL THEN 'relation missing'");
  });

  it("checks facility logo source and destination policy predicates independently", () => {
    expect(diagnostic).toContain("Facility logo upload destination boundary");
    expect(diagnostic).toContain("Facility logo UPDATE source and destination boundaries");
    expect(diagnostic).toContain("coalesce(p.qual, '')");
    expect(diagnostic).toContain("coalesce(p.with_check, '')");
    expect(diagnostic).toContain("Facility logo delete source boundary");
    expect(diagnostic).toContain("Facility logo public-read boundary");
  });

  it("checks report-letterhead wrapper/helper security separately from facility letterhead", () => {
    expect(diagnostic).toContain("public.get_report_letterhead_settings()");
    expect(diagnostic).toContain("security_internal.get_report_letterhead_settings()");
    expect(diagnostic).toContain("BLOCKED_WRAPPER_SECURITY_MODE");
    expect(diagnostic).toContain("BLOCKED_HELPER_SECURITY_MODE");
    expect(diagnostic).toContain("BLOCKED_WRAPPER_ANON_OR_PUBLIC_EXECUTE");
    expect(diagnostic).toContain("BLOCKED_HELPER_ANON_OR_PUBLIC_EXECUTE");
    expect(diagnostic).toContain("BLOCKED_ALLOWLIST_OR_PERMISSION_CONTRACT");
  });
});
