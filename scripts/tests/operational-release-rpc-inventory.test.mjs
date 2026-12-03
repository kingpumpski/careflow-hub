import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const sql = await readFile(new URL("../../supabase/diagnostics/operational-release-rpc-inventory.sql", import.meta.url), "utf8");

test("operational release RPC inventory is read-only", () => {
  assert.match(sql, /^\s*-- READ ONLY/m);
  assert.doesNotMatch(sql, /\b(?:INSERT\s+INTO|UPDATE\s+\w+\s+SET|DELETE\s+FROM|ALTER\s+|CREATE\s+|DROP\s+|GRANT\s+|REVOKE\s+|TRUNCATE\s+)\b/i);
});

test("inventory reports all overload identity arguments and function security", () => {
  for (const token of [
    "pg_get_function_identity_arguments",
    "pg_get_function_result",
    "p.prosecdef",
    "p.proconfig",
    "aclexplode",
    "has_function_privilege('anon'",
    "has_function_privilege('authenticated'",
    "security_internal",
  ]) assert.ok(sql.includes(token), `missing function evidence field: ${token}`);
});

test("inventory covers operational tables, required columns, policies and Storage", () => {
  for (const token of [
    "withholding_tax_receipts",
    "claims_settlement_remittances",
    "settlement_exceptions",
    "claim_cases",
    "preauthorization_submissions",
    "preauth_document_registry",
    "approved_gross_amount",
    "actual_receipt_date",
    "certified_withholding_tax_amount",
    "pg_policies",
    "facility-logos",
    "storage.buckets",
  ]) assert.ok(sql.includes(token), `missing operational inventory target: ${token}`);
});
