# CareFlow Production Release Evidence Manifest

Manifest created: 2026-12-19 (UTC)  
Production project reference: `jajfdgknctzqypdtvmxo` (`claims tracker`)  
PostgreSQL version: `17.11` as returned by the audit query; Supabase project metadata reports `17.11.0.003`.

## Evidence file inventory

| Exact filename | Size (bytes) | SHA-256 | Generation date/time (UTC) | Method and source | Completeness and warnings |
|---|---:|---|---|---|---|
| `careflow-production-ledger-export-20261218.json` | 252454 | `3b8b1761bfec5ff91ad9e20cffa3e39d346ebba8662515f42e9f580fbb9643ed` | Export time not recorded. Local file last-write time: `2026-12-18T16:12:44.7618648Z` (not independently established as its generation time). | Supplied production migration-ledger export for project `jajfdgknctzqypdtvmxo`; original export command is not recorded. | Present; parsed as 76 rows and its hash matches the supplied expected fingerprint. The file timestamp is not proof of export time or deployment provenance. |
| `careflow-historical-migration-provenance-20261218.json` | Not available | Not available | Not generated | The scanner was not run; there is no report-generation command or source commit to record. Current repository `main` was `b6c33702f3c4fc76ce310ae67d36b182e0e9b1ae` when inventoried. | **Not generated.** No scanner summary, matches, unresolved rows, or classifications are available. |
| `careflow-operational-release-audit-20261219.json` | 25669 | `94198fa239bf38f9fb121463754c6e13ca492ad0692bb04640b0048c283363e8` | Result captured: `2026-12-19T09:21:43.4451111Z`; the connector did not expose the exact SQL execution timestamp. | Read-only `execute_sql` of `supabase/diagnostics/operational-release-audit.sql`, from repository commit `b6c33702f3c4fc76ce310ae67d36b182e0e9b1ae`, against project `jajfdgknctzqypdtvmxo`. | Complete for the exact query output, with no execution error. It does not collect triggers, ACL/grants, storage policies, full policy definitions, or function security properties; see limitations below. |
| `careflow-production-schema-only-20261219.sql` | Not available | Not available | Not generated | Intended source: project `jajfdgknctzqypdtvmxo`. `pg_dump --schema-only --no-owner --no-privileges` was not run; no repository commit was used to generate a dump. | **Not generated.** No compatible `pg_dump` client was found on PATH or in standard install locations. No database dump was attempted. |

## Observed database facts

The operational audit reported:

- Live migration ledger: **76 rows**; latest version `20261211150831`, named `restore_system_administrator_and_claims_settlement_permissions`.
- Expected relations: 30; reported missing: 17; wrong-kind relations: 0. Public table/view count: 36.
- Expected columns: 11; reported missing: 11.
- Required public functions: 33; all 33 returned empty signature lists.
- `facility-logos` storage bucket: not found.
- Permission catalogue: 17 `app_permissions` rows and 65 `role_permissions` rows. Settlement read/write entries were returned for `admin`, `claims_officer`, and `superuser`.
- For the five tables included in the policy query: `claims_settlement_periods` had 4 policies, `facilities` 1, `facility_memberships` 1, `notifications` 3, and `role_permissions` 0. The relation audit reported RLS enabled for `role_permissions`.
- Safe operational counts returned: facilities 0; facility memberships 0; claims settlement periods 0; claims 1; payments 1; withholding tax 1; notifications 0.

### Relations reported missing

`claim_case_events`, `claim_cases`, `claim_diagnosis_drafts`, `claims_settlement_receipt_months`, `claims_settlement_remittances`, `department_delegable_permissions`, `department_memberships`, `department_permission_delegation_authorities`, `department_permission_grants`, `facility_departments`, `preauth_documents`, `preauthorization_audit_events`, `preauthorization_submissions`, `settlement_exception_audit_events`, `settlement_exceptions`, `withholding_tax_receipt_corrections`, `withholding_tax_receipts`.

### Columns reported missing

`claims_settlement_periods.actual_receipt_date`, `claims_settlement_periods.approved_gross_amount`, `notifications.action_url`, `notifications.actor_id`, `notifications.category`, `notifications.entity_id`, `notifications.entity_type`, `notifications.facility_id`, `notifications.metadata`, `notifications.read_at`, `notifications.source_audit_log_id`.

### Required functions with no signatures returned

`add_facility_member_by_email`, `correct_withholding_tax_receipt`, `create_facility_department`, `create_facility_with_owner`, `create_individual_claim_case`, `deactivate_facility_member`, `get_configured_withholding_tax_rate`, `get_department_delegable_permissions`, `get_department_member_directory`, `get_department_members`, `get_department_permission_delegation_authorities`, `get_department_permission_grants`, `get_facility_departments`, `get_facility_letterhead_settings`, `get_facility_member_directory`, `get_my_department_memberships`, `get_my_department_permissions`, `get_report_letterhead_settings`, `grant_department_permission`, `record_claims_settlement_remittance`, `record_settlement_exception`, `record_withholding_tax_receipt`, `reverse_claims_settlement_remittance`, `revoke_department_permission_delegation_authority`, `revoke_department_permission_grant`, `save_facility_letterhead_settings`, `set_department_delegable_permission`, `set_department_member`, `set_department_permission_delegation_authority`, `set_facility_department_active`, `set_facility_provisional_wht_rate`, `transition_individual_claim_case`, `transition_settlement_exception_atomic`.

## Engineering interpretation and blockers

These are review items inferred from the audit's observed results, not proof of production data corruption or a complete security assessment:

- **Operational/release contract differences:** The audit reports missing expected relations, columns, and public function signatures listed above. Settlement remittance/receipt/exception objects and settlement-period columns are among the missing items; engineers should reconcile these against the intended release contract before relying on those workflows.
- **Security review remains incomplete:** `role_permissions` was reported with RLS enabled and no policies in the queried policy inventory. The diagnostic only returns policy names/counts; it does not inspect ACLs/grants, trigger definitions, full policy expressions, function security properties, or storage policies. The missing `facility-logos` bucket is an observed absence, not by itself a security finding.
- **Financial integrity:** The audit reports zero settlement-period rows and missing settlement-related schema/functions, while also returning nonzero counts for claims, payments, and withholding-tax rows. These counts do not establish whether records are inconsistent; a human review of schema and financial workflows is required. No full schema snapshot was generated; the operational audit returned aggregate counts and permission-catalogue results, not a row-level application-data export.
- The audit output did not report wrong-kind relations. Missing catalog results are recorded as returned by the query and are not represented here as evidence of inaccessible objects.

## Historical provenance and schema comparison

- The ledger export is available and its expected fingerprint matches, but the historical provenance scanner report was not generated. Therefore, no historical exact matches, ambiguous matches, unresolved versions, or scanner limitations can be reported from this evidence set. A historical source match, if later found, would not prove production deployment.
- The schema-only production snapshot was not generated. A complete production-schema-to-repository-source diff is therefore unavailable. The operational audit provides only the expected-object checks described above, not a full schema comparison.

## Evidence not generated

1. `careflow-historical-migration-provenance-20261218.json` — scanner not run.
2. `careflow-production-schema-only-20261219.sql` — `pg_dump` client unavailable; no dump or database connection attempt was made.
