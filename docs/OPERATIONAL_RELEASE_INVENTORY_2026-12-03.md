# CareFlow Hub operational release inventory — 2026-12-03

**Repository baseline:** `main` at `1c3ea3b02ab754e8bd57b0a6958402e1ad460948` (PR #248 merged)  
**Supabase project inspected:** `jajfdgknctzqypdtvmxo`  
**Inspection time:** 2026-12-03 15:01 UTC  
**Evidence:** current read-only catalog inventory and migration-list query  
**Release decision:** production release remains BLOCKED

This is a read-only evidence refresh and implementation sequence. It does not authorize production DDL/DML, migration-ledger repair, grants, RLS changes, Auth/Storage/Edge Function changes, deployments, facility creation, backfills, or feature-flag changes.

## 1. Repository state

- PR #248 merged as `1c3ea3b02ab754e8bd57b0a6958402e1ad460948`.
- Its forward-only migration `20261203100000_revoke_public_preauth_document_acl.sql` closes inherited PUBLIC/anon table privileges on `public.preauth_documents`, preserving authenticated SELECT and denying direct writes.
- Its disposable SQL contract now verifies the final lifecycle identity, metadata, RLS and ACL contract.
- PR #247 closed without merge because PR #248 superseded it.
- PR #128 remains open and untouched; backup development is paused.

## 2. Fresh production baseline

Read-only project query returned:

| Measure | Result |
|---|---:|
| PostgreSQL | 17.11 |
| Migration ledger rows | 74 |
| Public base tables | 35 |
| Public routines (aggregate count) | 21 |
| Storage buckets | 1 |
| Facilities | 0 |
| Facility memberships | 0 |
| Claims | 1 |
| Payments | 1 |
| Withholding-tax rows | 1 |

The Supabase migration listing returned 74 rows, ending at production version `20260921160938`. The newly merged source migration `20261203100000_revoke_public_preauth_document_acl.sql` is not in production. A source merge or successful disposable replay does not release it to production.

## 3. Prepared pre-authorization security — current production finding

The read-only overload inventory found the exact eight-argument finalizer pair:

- `public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)`
- `security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)`

Current production catalog state:

| Check | Public wrapper | Private helper |
|---|---|---|
| Present | Yes | Yes |
| SECURITY DEFINER | **Yes** | Yes |
| Empty search path | Yes | Yes |
| Authenticated effective EXECUTE | Yes | Yes |
| Anonymous effective EXECUTE | No | **Yes (PUBLIC inherited ACL)** |

A separate schema-privilege check confirms:
- `anon` has no USAGE on `security_internal`;
- `authenticated` has USAGE on `security_internal`;
- `anon` nevertheless inherits EXECUTE on the private helper at the function ACL level.

The schema USAGE boundary is a current additional barrier, so this finding should not be described as proof of anonymous network reachability. The helper's PUBLIC EXECUTE grant is still a least-privilege defect and must be removed by the reviewed forward migration. The public wrapper must become SECURITY INVOKER.

The repository already contains the intended source correction in `20261126160000_harden_prepared_preauth_wrapper_security.sql`: it makes the public wrapper SECURITY INVOKER, revokes PUBLIC/anon from both exact function signatures, and grants authenticated EXECUTE. The existing `supabase/tests/preauth_prepared_submission_write_boundary.test.sql` checks wrapper/helper security modes, empty search paths, and effective execution boundaries. Keep this release unit in the reviewed migration bundle; do not create a duplicate migration or mutate production to make the catalog match.

The prepared-only relation `public.preauthorization_submissions` and canonical `public.preauth_documents` remain absent. `preauth_document_registry` and legacy `preauth_submissions` are present but are distinct contracts. Prepared handoff remains disabled and must not be routed through the legacy insurer-submission queue.

## 4. Current missing production contracts

### Relations

The latest inventory reports these required relations absent:

- WHT: `withholding_tax_receipts`, `withholding_tax_receipt_corrections`.
- Claims settlement: `claims_settlement_remittances`, `claims_settlement_receipt_months`.
- Exceptions: `settlement_exceptions`, `settlement_exception_audit_events`.
- Individual claims: `claim_cases`, `claim_case_events`.
- Prepared pre-authorization: `preauthorization_submissions`, `preauth_documents`.
- Facility letterhead: `facility_letterhead_settings`.
- Claim diagnosis: `claim_diagnosis_drafts`.

Present related objects include `facilities`, `facility_memberships`, `claims_settlement_periods`, `claims_outstanding_periods`, `preauth_submissions`, and `preauth_document_registry`.

### Columns and outstanding view

The settlement period table lacks:
- `approved_gross_amount`
- `actual_receipt_date`

The receipt-month view/relation is absent, so its facility, insurer, month/year, net cash and actual WHT fields are absent.

The existing `claims_outstanding_periods` view is SECURITY INVOKER, but it lacks all five required certificate-backed fields checked:
- `provisional_withholding_tax_amount`
- `actual_withholding_tax_amount`
- `approved_gross_amount`
- `certified_withholding_tax_amount`
- `approved_unpaid_balance`

Do not use the existing view to report certificate-backed WHT receivables.

### Named operational RPC inventory

The named RPC inventory found the two finalizer functions above. It did not find the following required public RPC names:
- `record_settlement_exception`
- `transition_settlement_exception_atomic`
- `record_claims_settlement_remittance`
- `reverse_claims_settlement_remittance`
- `record_withholding_tax_receipt`
- `get_configured_withholding_tax_rate`
- `get_facility_letterhead_settings`
- `save_facility_letterhead_settings`
- `get_report_letterhead_settings`
- `create_individual_claim_case`
- `transition_individual_claim_case`
- `create_facility_with_owner`
- `add_facility_member_by_email`
- `deactivate_facility_member`

This is a named release inventory, not a claim that no other overloads or alternative RPCs exist. Any later compatibility assessment must inspect exact argument identities, return types, security mode, search path and effective ACLs.

### Storage and tenancy

- The only matching logo bucket is the shared public `logos` bucket.
- The `facility-logos` bucket is absent.
- Facilities and memberships have RLS enabled, but both tables currently contain zero rows.
- No production facility ownership or legacy-row mapping is approved.

Do not treat the shared public logo bucket as a substitute for facility-scoped storage.

## 5. Release sequence

1. **Preserve provenance:** continue the 74-row production-ledger crosswalk. Keep ambiguous and candidate-only mappings separate from confirmed provenance. Do not rewrite historical migration files or ledger rows.
2. **Build a release manifest:** inventory source migrations, duplicate timestamp groups, dependencies, object replacements and destructive statements. Use the actual production catalog as the starting point, not a blind full-history push.
3. **Rehearse on a restored production copy:** apply only a reviewed forward-only bundle to a verified restore. Compare schema, data invariants, routines, security modes, search paths, ACLs, RLS, Storage and indexes.
4. **Resolve facility ownership:** obtain a signed data-owner mapping for legacy records. Do not infer ownership from insurer, name, email domain, creator or timestamp. Test two-facility isolation before onboarding.
5. **Release facility tenancy and role grants:** verify owner/member onboarding, scoped RLS and role permission boundaries before migrating legacy operational data.
6. **Release settlement dependencies:** period extensions, remittance/reversal history, receipt-month aggregation, exception lifecycle and individual claim cases. Test same-company/month/year matching, idempotency, reversals and audit history.
7. **Release WHT certificate accounting:** receipt/correction ledger, approved rate RPC, immutable posting and certificate-backed outstanding view. Keep provisional WHT, insurer-advice actual WHT and received certificate WHT distinct. Only received certificates reduce AR; they are not cash.
8. **Release prepared handoff and documents:** deploy the invoker wrapper/private helper ACL contract, prepared-only target, canonical document relation and audit integration as one rehearsed unit. This feature prepares an officer-reviewed package only; it does not submit to insurers.
9. **Release letterhead and notifications:** facility settings, scoped logo bucket/policies, report reader, audit fan-out, idempotency and recipient isolation as separate capabilities.
10. **Enable independently:** activate each exact build-time feature flag only after its own production catalog, behavior and cross-facility tests pass.
11. **Production authorization:** require explicit approval, confirmed project identity, verified backup/restore, reviewed SQL bundle, change window, smoke tests and rollback/forward-recovery plan.

## 6. Safety and evidence limits

- This inspection ran read-only catalog and aggregate queries only.
- No production DDL/DML, grants, RLS, Auth, Storage, Edge Function, deployment, migration-ledger or feature-flag changes were made.
- No facilities or memberships were created and no legacy records were backfilled.
- No paid Supabase branch was created.
- Backup development remains paused; PR #128 was not modified.
- The source migrations passing disposable PostgreSQL replay do not prove production compatibility or release readiness.
- Production release remains **BLOCKED**.
