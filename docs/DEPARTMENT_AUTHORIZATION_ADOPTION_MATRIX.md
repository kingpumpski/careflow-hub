# Department authorization adoption matrix

Status: **design and source-audit baseline; no production release authorization**

This matrix prevents the context-aware department resolver from being applied to records that have only facility ownership. A facility ID is not a department ID. The application must not infer a department from a user's role, insurer, claim submitter, creator, email, date, or current department membership.

## Current adoption decision

| Module / records | Current ownership evidence in source | Department authorization decision | Required next design step |
|---|---|---|---|
| Individual claim cases (`claim_cases`) | Facility ID plus nullable `department_id`; create and transition RPCs receive explicit department context; read policies and lifecycle RPCs use `current_user_has_permission_in_department`. | **Adopted in source** for assigned cases. Null department remains global-permission-only. | Keep unassigned legacy cases unassigned. Define an explicit assignment/reassignment workflow, audit trail and conflict rules before making department assignment mandatory. |
| Claim case events (`claim_case_events`) | Facility ID plus nullable `department_id`; event rows inherit the parent case's department; read policy uses the context-aware resolver. | **Adopted in source** through parent-case context. | Keep event ownership immutable and consistent with its parent case; test parent reassignment policy before allowing it. |
| Core claims, patients, payments and withholding-tax records | Facility ownership and facility-scoped RLS; no authoritative department owner is established by the core facility-tenancy model. | **Not eligible yet** for department grants. Facility-level permissions remain authoritative. | Product owner must decide whether these are shared facility records or department-owned work items. If ownership is needed, define a canonical department FK and controlled assignment path. |
| Settlement periods, remittances, receipt months and settlement exceptions | Settlement rows are facility/insurer/period scoped; no authoritative department owner is established. | **Not eligible yet**. Do not infer ownership from Claims or Accounts staff roles. | Decide whether the settlement period is a facility-wide financial record with department-specific actions, or whether individual work items require explicit department assignment. Model the distinction before changing RLS/RPCs. |
| WHT receipts and corrections | Certificate receipts are linked to facility, insurer, settlement period and ledger entry; no department owner is established. | **Not eligible yet**. Certificate custody and accounting controls must not be widened by department membership. | Define segregation-of-duties requirements for receipt capture, correction, approval and ledger posting. Keep facility-level authorization until the owner model is approved. |
| Claim diagnosis drafts | Facility and insurer references; no canonical department ownership. | **Not eligible yet**. | Decide whether drafts belong to the creator, a claim case, or a department queue. Prefer linking to an authoritative claim case where appropriate; never infer from creator role. |
| Pre-authorization document builder and handoff records | Facility-scoped document lifecycle; current product requirement is document preparation, while actual submission/tracking remains in the external approved system. | **Not eligible yet** for department grants. | If department work queues are required, introduce explicit department ownership on the preparation work item and preserve the external system as submission authority. Do not change the external submission boundary. |
| Insurance companies, client companies, doctors and procedures | Shared facility master data with facility-scoped access. | **Remain facility-scoped** unless product governance explicitly requires departmental partitions. | If a department needs a filtered view, implement a view/filter first; do not use a permission grant as a substitute for row ownership. |
| Facility letterhead, logo and document profiles | Facility-level branding/configuration, with document-specific profiles. | **Remain facility-scoped**. | Department-specific branding is a separate product requirement and should not be inferred from department membership. |
| Facility membership, department catalogue, delegation authority and grants | Facility/department identity and explicit authority relations. | **Department authorization foundation**. | Preserve current superuser-issued authority and department supervisor grant boundaries, audit, notification and revocation lifecycle. |

## Required invariants before adopting another module

1. Every department-scoped row has a non-null authoritative `department_id` or an explicitly documented null/global-only behavior.
2. The department belongs to the same facility as the row, enforced by database constraints (prefer composite foreign keys).
3. Assignment and reassignment are server-authoritative, permission-checked, audited and transactional.
4. Every read policy and every mutation RPC uses the same context-aware resolver with the row's actual facility and department.
5. Cross-facility and cross-department access is tested with at least two facilities and two departments per facility.
6. Global explicit denials retain their existing precedence. Null department context never searches all departments.
7. Revocation, membership suspension, supervisor-authority expiry/revocation and facility suspension invalidate effective access immediately.
8. Notifications use an explicit, scoped recipient set; department-only events must not fan out to every facility member.
9. Financial and clinical segregation-of-duties rules are reviewed before adopting Claims, Accounts, WHT or diagnosis workflows.
10. No legacy ownership backfill occurs without a signed data-owner mapping and a separately approved migration plan.

## Sequence

- **Completed:** context-aware resolver and claim-case consumers are merged in source.
- **Completed:** department notification routing has an exact-department recipient set and multi-facility behavior test in source.
- **Next:** run the read-only diagnostic `supabase/diagnostics/department-authorization-adoption-audit.sql` against the disposable replay and confirmed production project; compare results without changing production.
- **Next:** obtain a written ownership decision for settlement/remittance/WHT and diagnosis/pre-authorization work queues.
- **Only after design approval:** create separate forward-only migrations per module, with constraints, policies, RPC changes and behavioral tests.

## Release boundary

This document and its diagnostic are read-only planning artifacts. They do not authorize production DDL/DML, grants, RLS changes, Auth/Storage changes, migration-ledger edits, deployment or feature activation. The production department capability preflight remains a hard release gate. Backup work remains paused.
