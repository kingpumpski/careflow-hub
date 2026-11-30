# Facility bootstrap and legacy-data mapping runbook

**Status:** planning and release-control guidance only  
**Production project:** not approved for writes or deployment  
**Backup prerequisite:** separate-project restore rehearsal remains outstanding; backup feature development remains paused

## 1. Purpose and non-negotiable controls

CareFlow's facility model must be established before facility-scoped operational access can be considered production-ready. This runbook separates three activities that must not be conflated:

1. Creating a facility and its first owner.
2. Assigning existing legacy records to the correct facility.
3. Granting users application permissions within their facility memberships.

A facility membership role (`owner`, `member`, or `viewer`) is descriptive. It does not replace the application permission catalogue, role grants, or facility RLS checks.

Do not execute production DDL, backfills, grants, membership changes, Storage changes, or feature-flag activation from this document. Before any production write, obtain explicit confirmation of the target Supabase project and explicit approval for the exact release sequence. Do not use `supabase db push --linked`.

## 2. Current read-only evidence

The latest read-only inspection of the connected Supabase project returned:

| Item | Observed |
|---|---:|
| Facilities | 0 |
| Facility memberships | 0 |
| Active facility memberships | 0 |
| Enabled claims-officer settlement grants | 0 |

The observed live RBAC layout has `app_permissions.permission_key` and `role_permissions.permission_key`. Repository code and migrations support both `app_permissions.key` and `app_permissions.permission_key`; diagnostics must not assume only one layout.

A prior read-only catalog audit found that these eight operational tables lack live `facility_id` columns: `insurance_companies`, `client_companies`, `doctors`, `procedures`, `patients`, `claims`, `payments`, and `withholding_tax`. The observed legacy row counts in that audit were insurers 14, claims 1, payments 1, WHT 1, procedures 1, and zero for client companies, doctors and patients. Re-run the read-only readiness diagnostic before any future mapping; counts may change.

These facts do not establish which facility owns any legacy row. No facility or membership should be created and no legacy record should be assigned based only on these counts.

## 3. Release prerequisites

Complete these gates in order:

1. Confirm the exact Supabase project reference and that it is the intended production environment.
2. Complete the production migration-ledger provenance crosswalk. Name mismatches or byte-level SQL mismatches alone do not prove that a migration is absent.
3. Obtain an encrypted backup and a successful restore rehearsal in a separate project. Backup feature development can remain paused; the release prerequisite itself cannot be waived.
4. Rehearse the complete forward-only migration sequence on the restored copy, including the facility-column/RLS corrections and their regression tests.
5. Run `supabase/diagnostics/core-facility-backfill-readiness.sql` before and after the rehearsal migration. Review every candidate and conflict.
6. Confirm the data owner's facility ownership decision and approve a row-level mapping register.
7. Confirm the designated initial facility owner has an existing CareFlow account and the required global administrator role and permissions.

## 4. Creating the first facility

Use the guarded `public.create_facility_with_owner(...)` RPC only after the release prerequisites and project approval are satisfied. Do not insert directly into `facilities` or `facility_memberships`.

The final source contract requires the caller to be authenticated and hold the global `superuser` role. The public facility-administration wrappers enforce that superuser-only boundary. The private helpers retain their own role and permission checks, including `settings.manage` and, for membership management, `users.manage`. It validates:

- Facility code: 2–20 uppercase letters, digits, hyphens or underscores.
- Facility name: 2–160 characters.
- Optional country code: ISO 3166-1 alpha-2.
- Time zone: valid IANA time zone.
- Currency: three-letter ISO 4217 code.
- Date format: one of the explicitly supported formats.

The RPC creates the facility and the caller's active owner membership in one transaction and records an audit event. The final migration `20261125120000_superuser_only_facility_admin.sql` replaces the initial wrapper design: public wrappers are SECURITY DEFINER with an empty search_path and enforce the superuser-only boundary; private SECURITY DEFINER helpers also pin an empty search_path and are not directly executable by authenticated or anon roles. The helpers retain role/permission, validation, locking and audit checks. Keep this final security contract covered by `supabase/tests/facility_admin_onboarding.test.sql`.

Before calling it, record and obtain owner confirmation for:

| Field | Approved value |
|---|---|
| Facility code | Pending data-owner decision |
| Legal/operating facility name | Pending data-owner decision |
| Country | Pending data-owner decision |
| IANA time zone | Pending data-owner decision |
| Default currency | Pending data-owner decision |
| Date format | Pending data-owner decision |
| Initial owner account email | Pending authorized owner selection |

Do not infer these values from the current user profile or from the legacy insurer list.

## 5. Adding and managing members

Use the guarded member RPCs rather than direct table writes:

- `public.add_facility_member_by_email(uuid,text,text)`
- `public.deactivate_facility_member(uuid,text)`

The final public RPC boundary requires a global `superuser`; the private mutation helpers additionally check the system-administrator role and both `settings.manage` and `users.manage`. The target user must already have a CareFlow account. The add-member function serializes changes by locking the facility row and protects the last active owner. Deactivation requires a reason and also protects the last active owner.

After membership is established, grant only the application permissions required by the person's duties. Do not use facility membership role labels as a substitute for RBAC grants. Verify both effective permission results and facility-scoped row access.

## 6. Legacy record mapping rules

Do not backfill until the facility columns and final facility-scoped RLS policies have been released and tested on the restored copy. The following are review rules, not automatic assignment instructions.

| Legacy table | Potential evidence | Required human review |
|---|---|---|
| `insurance_companies` | No trusted parent relationship | Data owner must explicitly map each insurer to the facility that owns the operational relationship |
| `client_companies` | Linked insurer may be a candidate parent | Confirm the client-company relationship and facility ownership; do not assume insurer linkage alone proves ownership |
| `doctors` | No trusted parent relationship identified | Obtain explicit facility ownership decision |
| `procedures` | No trusted parent relationship identified | Obtain explicit facility ownership decision |
| `patients` | Linked insurer may be a candidate parent | Verify patient/contract ownership and applicable privacy boundaries; insurer linkage alone is insufficient |
| `claims` | Pre-authorization and insurer parent lineage | Assign only where available parent facility values agree; any mismatch or missing lineage requires manual review |
| `payments` | Parent claim facility | Assign only from a verified, already-assigned parent claim; orphan or conflicting payments require manual review |
| `withholding_tax` | Linked insurer and claim-period evidence | Verify insurer ownership, claim cycle and accounting period; do not infer solely from insurer ID |

Never infer ownership from a display name, email domain, row creation date, last editor, or an assumed single-facility default. Preserve original primary keys and business references. Do not rewrite historical WHT rates, payment values, or claim amounts as part of facility assignment.

## 7. Mapping register and reconciliation evidence

For every row approved for assignment, retain an auditable mapping record outside the production write transaction until the data owner signs it off. The register must include:

- Source table and immutable source primary key.
- Proposed facility code and final facility UUID after facility creation.
- Evidence source (parent row IDs and the relationship used).
- Whether the assignment is direct, lineage-derived, or manually adjudicated.
- Conflict status and disposition.
- Data-owner approver, approval date and evidence reference.
- Backfill batch identifier and execution/reconciliation evidence.

Before and after a backfill, reconcile per-table totals: total rows, assigned rows, unassigned rows, conflicting-parent rows and rows changed in the approved batch. The post-backfill check must show no unexplained count difference. Any failed or ambiguous row remains unassigned and must not be made visible through a permissive fallback policy.

## 8. Security and functional verification

On the restored copy, create at least two test facilities with separate memberships and users. Verify:

- A user can read and mutate only rows belonging to an authorized facility.
- Cross-facility SELECT, INSERT, UPDATE and DELETE attempts are denied.
- Facility-less legacy rows are not visible through broad permission-only policies.
- Direct client writes to facility and membership administration tables remain denied.
- The facility onboarding wrappers and helpers retain the final superuser-only SECURITY DEFINER control-plane contract, empty search_path, private-helper ACL revocation and role/permission checks.
- Owner demotion/suspension is serialized and cannot remove the last active owner.
- Claims, payments and WHT parent-child lineage is consistent.
- Reports, remittance receipts and certificate-backed WHT credits remain facility-scoped.
- Audit events are recorded without exposing secrets or unnecessary personal data.

Use the existing facility onboarding, core facility RLS, ledger RLS, settlement and WHT SQL contract tests. Add further tests if the restored schema reveals relationships not represented in those contracts.

## 9. Activation decision

Facility administration and dependent modules remain disabled until all relevant database objects, grants, RLS policies, audit behavior and application flows are verified against the approved production release.

A successful source merge or disposable database replay is not production deployment evidence. The final activation decision requires a separate explicit approval after the production release and post-release read-only checks are complete.
