import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const sql = await readFile(new URL("../../supabase/diagnostics/operational-release-audit.sql", import.meta.url), "utf8");

test("operational schema audit remains read-only", () => {
  assert.match(sql, /production operational schema audit \(read-only\)/i);
  const executableSql = sql.replace(/^\s*--.*$/gm, "");
  assert.doesNotMatch(executableSql, /\b(?:INSERT\s+INTO|UPDATE\s+\w+\s+SET|DELETE\s+FROM|ALTER\s+|CREATE\s+|DROP\s+|GRANT\s+|REVOKE\s+|TRUNCATE\s+)\b/i);
});

test("operational schema audit distinguishes missing relations from wrong relation kinds", () => {
  assert.match(sql, /WHEN r\.relkind IN \('r', 'p'\) THEN 'table'/);
  assert.match(sql, /WHEN r\.relkind = 'v' THEN 'view'/);
  assert.match(sql, /WHEN r\.relkind = 'm' THEN 'materialized_view'/);
  assert.match(sql, /AS observed_kind/);
  assert.match(sql, /AS kind_matches/);
  assert.match(sql, /'missing_relations'/);
  assert.match(sql, /'wrong_kind_relations'/);
  assert.match(sql, /WHERE is_present AND NOT kind_matches/);
});

test("relation-kind diagnostics preserve the expected relation inventory", () => {
  for (const relation of [
    "facilities",
    "facility_memberships",
    "claims_settlement_periods",
    "claims_outstanding_periods",
    "notifications",
    "system_settings",
    "audit_logs",
    "ledger_entries",
    "app_permissions",
    "role_permissions",
    "preauth_submissions",
    "preauth_document_registry",
    "preauth_handoff_log",
    "claims_settlement_remittances",
    "claims_settlement_receipt_months",
    "settlement_exceptions",
    "withholding_tax_receipts",
    "claim_cases",
    "preauthorization_submissions",
    "preauth_documents",
    "facility_departments",
    "department_permission_grants",
  ]) assert.ok(sql.includes("'" + relation + "'"), "missing relation contract: " + relation);
});


test("core foundation relation contracts include exact table and view kinds", () => {
  for (const [name, kind] of [
    ["facilities", "table"],
    ["facility_memberships", "table"],
    ["claims_settlement_periods", "table"],
    ["claims_outstanding_periods", "view"],
    ["notifications", "table"],
    ["system_settings", "table"],
    ["audit_logs", "table"],
    ["ledger_entries", "table"],
    ["app_permissions", "table"],
    ["role_permissions", "table"],
    ["preauth_submissions", "table"],
    ["preauth_document_registry", "table"],
    ["preauth_handoff_log", "table"],
  ]) assert.match(sql, new RegExp("\\('" + name + "', '" + kind + "'\\)"));
});


test("wrong-kind detection includes foreign tables, sequences and indexes", () => {
  assert.match(sql, /WHEN r\.relkind = 'f' THEN 'foreign_table'/);
  assert.match(sql, /WHEN r\.relkind = 'S' THEN 'sequence'/);
  assert.match(sql, /WHEN r\.relkind IN \('i', 'I'\) THEN 'index'/);
  assert.doesNotMatch(sql, /AND c\.relkind IN \('r', 'p', 'v', 'm'\)/);
  assert.match(sql, /public_table_and_view_count'[\s\S]*?WHERE relkind IN \('r', 'p', 'v', 'm'\)/);
});


test("WHT release diagnostics require certificate-backed outstanding calculations", () => {
  assert.match(sql, /outstanding_view_definition AS/);
  assert.match(sql, /wht_integrity AS/);
  assert.match(sql, /certificate_receipt_table_exists/);
  assert.match(sql, /view_references_certificate_receipts/);
  assert.match(sql, /outstanding_subtracts_certified_wht/);
  assert.match(sql, /outstanding_subtracts_advice_actual_wht/);
  assert.match(sql, /outstanding_subtracts_provisional_wht/);
  assert.match(sql, /certificate_backed_outstanding_safe/);
  assert.match(sql, /'withholding_tax_integrity'/);
  assert.match(sql, /to_regclass\('public\.withholding_tax_receipts'\)/);
});
