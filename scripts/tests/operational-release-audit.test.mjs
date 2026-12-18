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
