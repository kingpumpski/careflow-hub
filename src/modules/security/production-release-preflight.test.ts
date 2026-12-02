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

  it("checks receipt-month reporting and reversal exclusion before enabling remittance reporting", () => {
    expect(preflight).toContain("receipt_month_view_contract AS (");
    expect(preflight).toContain("security_invoker=true");
    expect(preflight).toContain("receipt-month view does not use actual receipt date");
    expect(preflight).toContain("receipt-month view does not exclude reversed remittances");
    expect(preflight).toContain("('claims_settlement_receipt_months', 'remittance_count')");
    expect(preflight).toContain("('reverse_claims_settlement_remittance')");
  });

  it("requires certificate-backed WHT in the outstanding view before that report is considered ready", () => {
    expect(preflight).toContain("outstanding_certificate_view_contract AS (");
    expect(preflight).toContain("withholding_tax_receipts");
    expect(preflight).toContain("certified_withholding_tax_amount");
    expect(preflight).toContain("outstanding view does not join certificate receipts");
    expect(preflight).toContain("('record_withholding_tax_receipt')");
    expect(preflight).toContain("('withholding_tax_receipts')");
    expect(preflight).toContain("('claims_outstanding_periods', 'certificate_entry_count')");
  });

  it("verifies exact WHT receipt and facility letterhead RPC signatures and grants", () => {
    expect(preflight).toContain("configured_wht_rate_rpc_contract AS (");
    expect(preflight).toContain("public.get_configured_withholding_tax_rate(uuid)");
    expect(preflight).toContain("wht_receipt_rpc_contract AS (");
    expect(preflight).toContain("public.record_withholding_tax_receipt(uuid,text,date,date,numeric,text)");
    expect(preflight).toContain("facility_letterhead_rpc_contract AS (");
    expect(preflight).toContain("public.get_facility_letterhead_settings(uuid)");
    expect(preflight).toContain("public.save_facility_letterhead_settings(uuid,jsonb)");
    expect(preflight).toContain("anon or PUBLIC can execute facility letterhead RPC");
    expect(preflight).toContain("facility_logo_bucket_contract AS (");
    expect(preflight).toContain("facility-logos");
    expect(preflight).toContain("wht_receipt_table_contract AS (");
    expect(preflight).toContain("withholding_tax_receipts_immutable");
    expect(preflight).toContain("withholding_tax_receipts_certificate_once");
    expect(preflight).toContain("facility_logo_policy_contract AS (");
    expect(preflight).toContain("facility_logos_member_upload");
    expect(preflight).toContain("facility_logos_member_update");
    expect(preflight).toContain("facility_logos_member_delete");
  });

  it("requires the private prepared-handoff helper to deny anon and PUBLIC execution", () => {
    expect(preflight).toContain("preauth_private_finalizer_security AS (");
    expect(preflight).toContain("private finalizer is not SECURITY DEFINER");
    expect(preflight).toContain("private finalizer search_path is not empty");
    expect(preflight).toContain("anon or PUBLIC can execute private finalizer");
    expect(preflight).toContain("authenticated execute is missing");
  });

  it("exposes table ACL, RLS state and exact policy predicates for manual review", () => {
    expect(preflight).toContain("table_access_inventory AS (");
    expect(preflight).toContain("'owner', pg_get_userbyid(c.relowner)");
    expect(preflight).toContain("'rls_enabled', c.relrowsecurity");
    expect(preflight).toContain("'rls_forced', c.relforcerowsecurity");
    expect(preflight).toContain("'acl', COALESCE(c.relacl::text, '<default ACL>')");
    expect(preflight).toContain("policy_definition_inventory AS (");
    expect(preflight).toContain("'permissive', p.permissive");
    expect(preflight).toContain("'command', p.cmd");
    expect(preflight).toContain("'roles', p.roles");
    expect(preflight).toContain("'using', p.qual");
    expect(preflight).toContain("'with_check', p.with_check");
    expect(preflight).toContain("WHEN check_name LIKE 'inventory:%' THEN 'REVIEW'");
  });

  it("handles an absent private schema and absent database roles without raising lookup errors", () => {
    expect(preflight).toContain("p.pronamespace = to_regnamespace('security_internal')");
    expect(preflight).toContain("FROM pg_roles r WHERE r.rolname = 'authenticated'");
    expect(preflight).toContain("FROM pg_roles r WHERE r.rolname = 'anon'");
    expect(preflight).not.toContain("p.pronamespace = 'security_internal'::regnamespace");
  });
});
