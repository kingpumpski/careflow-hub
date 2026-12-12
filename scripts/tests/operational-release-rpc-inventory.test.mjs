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
    "correct_withholding_tax_receipt",
    "set_facility_provisional_wht_rate",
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


test("prepared handoff diagnostics resolve the exact finalizer overload by typed signature", async () => {
  const { readFile } = await import("node:fs/promises");
  const handoff = await readFile(new URL("../../supabase/diagnostics/preauthorization-handoff-release-check.sql", import.meta.url), "utf8");
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  const exactTypes = "uuid,jsonb,numeric,jsonb,jsonb,text,text,text";
  assert.ok(handoff.includes("to_regprocedure(format('%I.%I(" + exactTypes + ")'"), "handoff diagnostic must resolve each schema overload by exact type signature");
  assert.ok(handoff.includes("security_internal") && handoff.includes("public"), "handoff diagnostic must cover both helper and wrapper schemas");
  assert.ok(preflight.includes("to_regprocedure('security_internal.finalize_preauthorization_handoff(" + exactTypes + ")')"), "production preflight must resolve the private finalizer by exact type signature");
  assert.ok(preflight.includes("to_regprocedure('public.finalize_preauthorization_handoff(" + exactTypes + ")')"), "production preflight must resolve the public wrapper by exact type signature");
  assert.doesNotMatch(handoff + preflight, /pg_get_function_identity_arguments/);
});


test("production release preflight includes the full outstanding relation and RPC inventory", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  for (const relation of [
    "withholding_tax_receipt_corrections",
    "claim_diagnosis_drafts",
    "facilities",
    "preauth_documents",
    "facilities",
  ]) assert.ok(preflight.includes("('" + relation + "')"), "preflight must include relation " + relation);
  assert.ok(preflight.includes("('facilities', 'settings')"), "letterhead document profiles must be checked in facilities.settings JSONB");
  for (const rpc of [
    "get_configured_withholding_tax_rate",
    "set_facility_provisional_wht_rate",
    "correct_withholding_tax_receipt",
    "get_report_letterhead_settings",
    "create_facility_with_owner",
    "add_facility_member_by_email",
    "deactivate_facility_member",
  ]) assert.ok(preflight.includes("('" + rpc + "')"), "preflight must include RPC " + rpc);
});


test("production preflight verifies exact WHT correction and facility rate setter security contracts", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  assert.ok(preflight.includes("to_regprocedure('public.set_facility_provisional_wht_rate(uuid,numeric)')"));
  assert.ok(preflight.includes("to_regprocedure('public.correct_withholding_tax_receipt(uuid,text)')"));
  assert.ok(preflight.includes("facility_provisional_wht_rate_rpc_contract"));
  assert.ok(preflight.includes("wht_receipt_correction_rpc_contract"));
  assert.equal((preflight.match(/\('get_report_letterhead_settings'\)/g) || []).length, 1,
    "report letterhead RPC should appear once in the required function inventory");
});


test("production preflight verifies exact security boundaries for settlement, claim-case and facility-admin RPCs", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  const signatures = [
    ["record_settlement_exception", "uuid,text,text,text,text"],
    ["transition_settlement_exception_atomic", "uuid,text,text"],
    ["record_claims_settlement_remittance", "uuid,text,date,date,numeric,numeric,numeric,numeric"],
    ["reverse_claims_settlement_remittance", "uuid,text"],
    ["record_withholding_tax_receipt", "uuid,text,date,date,numeric,text"],
    ["create_individual_claim_case", "uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text"],
    ["transition_individual_claim_case", "uuid,text,text,numeric,numeric,text"],
    ["create_facility_with_owner", "text,text,text,text,text,text"],
    ["add_facility_member_by_email", "uuid,text,text"],
    ["deactivate_facility_member", "uuid,text"],
  ];
  for (const [name, args] of signatures) {
    assert.ok(preflight.includes("'" + name + "', '" + args + "'"), "preflight must verify exact signature " + name + "(" + args + ")");
  }
  assert.ok(preflight.includes("sensitive_rpc_security_targets"));
  assert.ok(preflight.includes("'SECURITY INVOKER'") || preflight.includes("SECURITY INVOKER"));
  assert.ok(preflight.includes("SECURITY DEFINER"));
  assert.ok(preflight.includes("sensitive_rpc_security_contract"));
  assert.ok(preflight.includes("('public', 'get_report_letterhead_settings', '', 'invoker')"),
    "report letterhead public wrapper must be checked by its exact no-argument signature");
  assert.ok(preflight.includes("('security_internal', 'get_report_letterhead_settings', '', 'definer')"),
    "report letterhead private helper must be checked by its exact no-argument signature");
});


test("production preflight denies anonymous and PUBLIC table privileges across all sensitive operational relations", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  const start = preflight.indexOf("anonymous_operational_acl_contract AS (");
  const end = preflight.indexOf("inspected_tables(table_name) AS (", start);
  assert.ok(start >= 0 && end > start, "preflight must retain the anonymous operational ACL contract");
  const aclContract = preflight.slice(start, end);
  for (const relation of [
    "claims_settlement_remittances",
    "claims_settlement_receipt_months",
    "settlement_exceptions",
    "settlement_exception_audit_events",
    "withholding_tax_receipts",
    "withholding_tax_receipt_corrections",
    "claim_cases",
    "claim_case_events",
    "claim_diagnosis_drafts",
    "preauth_documents",
  ]) assert.ok(aclContract.includes("('" + relation + "')"), "anonymous/PUBLIC ACL check must include " + relation);
  assert.ok(aclContract.includes("has_table_privilege('anon'"), "ACL check must inspect effective anon privileges");
  assert.ok(aclContract.includes("a.grantee = 0"), "ACL check must inspect explicit PUBLIC grants");
});


test("production release preflight covers facility-scoped department delegation and notification read state", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  for (const relation of [
    "facility_departments",
    "department_memberships",
    "department_delegable_permissions",
    "department_permission_delegation_authorities",
    "department_permission_grants",
    "notifications",
  ]) assert.ok(preflight.includes("('" + relation + "')"), "preflight must include relation " + relation);
  for (const [table, column] of [
    ["facility_departments", "facility_id"],
    ["department_memberships", "department_id"],
    ["department_memberships", "facility_membership_id"],
    ["department_permission_delegation_authorities", "supervisor_membership_id"],
    ["department_permission_delegation_authorities", "revoked_at"],
    ["department_permission_delegation_authorities", "revoked_by"],
    ["department_permission_delegation_authorities", "revoke_reason"],
    ["department_permission_grants", "authority_id"],
    ["department_permission_grants", "revoked_at"],
    ["department_permission_grants", "revoked_by"],
    ["department_permission_grants", "revoke_reason"],
    ["notifications", "event_type"],
    ["notifications", "read_at"],
  ]) assert.ok(preflight.includes("('" + table + "', '" + column + "')"), "preflight must include column " + table + "." + column);
  for (const rpc of [
    "create_facility_department",
    "set_department_member",
    "set_facility_department_active",
    "get_facility_departments",
    "get_department_delegable_permissions",
    "set_department_delegable_permission",
    "set_department_permission_delegation_authority",
    "revoke_department_permission_delegation_authority",
    "get_department_members",
    "get_my_department_memberships",
    "get_my_department_permissions",
    "get_department_permission_grants",
    "grant_department_permission",
    "revoke_department_permission_grant",
    "get_department_permission_grant_history",
    "get_department_permission_delegation_authority_history",
  ]) assert.ok(preflight.includes("('" + rpc + "')"), "preflight must include public department RPC " + rpc);
  assert.match(preflight, /-- CareFlow Hub production-release preflight \(READ ONLY\)/);
});


test("anonymous and PUBLIC ACL checks include department delegation and notification tables", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  const start = preflight.indexOf("anonymous_operational_acl_contract AS (");
  const end = preflight.indexOf("inspected_tables(table_name) AS (", start);
  assert.ok(start >= 0 && end > start, "preflight must retain the anonymous operational ACL contract");
  const aclContract = preflight.slice(start, end);
  for (const relation of [
    "facility_departments",
    "department_memberships",
    "department_delegable_permissions",
    "department_permission_delegation_authorities",
    "department_permission_grants",
    "notifications",
  ]) assert.ok(aclContract.includes("('" + relation + "')"), "anonymous/PUBLIC ACL check must include " + relation);
});


test("department RPC wrappers and internal lifecycle functions retain distinct security boundaries", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  for (const rpc of [
    "create_facility_department",
    "set_department_member",
    "set_facility_department_active",
    "set_department_delegable_permission",
    "set_department_permission_delegation_authority",
    "revoke_department_permission_delegation_authority",
    "grant_department_permission",
    "revoke_department_permission_grant",
  ]) assert.ok(preflight.includes("('public', '" + rpc + "'"), "public invoker contract must include " + rpc);
  for (const rpc of [
    "set_department_member",
    "set_department_delegable_permission",
    "set_department_permission_delegation_authority",
    "revoke_department_permission_delegation_authority",
    "grant_department_permission",
    "revoke_department_permission_grant",
    "set_facility_department_active",
  ]) assert.ok(preflight.includes("('security_internal', '" + rpc + "'"), "private definer contract must include " + rpc);
  assert.match(preflight, /department_rpc_security_contract AS/);
  assert.match(preflight, /department_lifecycle_mutex_contract AS/);
  assert.match(preflight, /pg_advisory_xact_lock\(1413696847, 1\)/);
  assert.match(preflight, /lock_department_lifecycle_before_facility_membership_status/);
  assert.match(preflight, /explicit PUBLIC execute remains/);
});


test("anonymous table grants are classified for RLS review rather than asserted as proven data exposure", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  const start = preflight.indexOf("anonymous_operational_acl_contract AS (");
  const end = preflight.indexOf("inspected_tables(table_name) AS (", start);
  const aclContract = preflight.slice(start, end);
  assert.match(aclContract, /REVIEW: anon\/PUBLIC table grants remain/);
  assert.match(aclContract, /verify RLS and remove unnecessary grants through a separately reviewed migration/);
  assert.match(preflight, /WHEN observed LIKE 'REVIEW:%' THEN 'REVIEW'/);
});


test("production preflight inventories anonymous and PUBLIC default privileges for future objects", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  assert.match(preflight, /default_privilege_acl_inventory AS/);
  assert.match(preflight, /pg_default_acl/);
  assert.ok(preflight.includes("d.defaclobjtype IN ('r', 'S', 'f')"));
  assert.ok(preflight.includes("r.rolname = 'anon'"));
  assert.ok(preflight.includes("a.grantee = 0"));
  assert.match(preflight, /default_privilege_acl_contract AS/);
  assert.match(preflight, /can grant privileges automatically to future objects/);
});

test("claim-case release preflight matches the canonical department-scoped migration signature", async () => {
  const preflight = await readFile(new URL("../../supabase/diagnostics/production-release-preflight.sql", import.meta.url), "utf8");
  const migration = await readFile(new URL("../../supabase/migrations/20261208121735_department_scoped_claim_case_authorization.sql", import.meta.url), "utf8");
  const signature = "uuid,uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text";
  assert.ok(preflight.includes("'public', 'create_individual_claim_case', '" + signature + "', 'invoker'"));
  assert.ok(preflight.includes("'security_internal', 'create_individual_claim_case', '" + signature + "', 'definer'"));
  assert.ok(migration.includes("p_insurance_company_id uuid"));
  assert.ok(migration.includes("p_department_id uuid"));
  const obsoleteSignature = "uuid,uuid,text,date,numeric,text,text,text,text,uuid,date,date,text";
  assert.ok(!preflight.includes("'public', 'create_individual_claim_case', '" + obsoleteSignature + "', 'invoker'"));
  assert.ok(!preflight.includes("'security_internal', 'create_individual_claim_case', '" + obsoleteSignature + "', 'definer'"),
    "the obsolete 13-argument signature must not be registered as an RPC contract");
});
