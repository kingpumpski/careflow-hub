# Operational RPC and Storage release inventory — 2026-12-02

**Production project:** `jajfdgknctzqypdtvmxo`  
**Inspection:** 2026-12-02 16:26 UTC  
**Evidence:** new read-only catalog inventory executed successfully against the connected production project  
**Disposition:** production release remains BLOCKED

This inventory adds an exhaustive overload-level view for named operational RPCs. It is catalog evidence only; it does not authorize schema, permission, data, Auth, Storage, deployment, or feature-flag changes.

## What changed in the repository

Added `supabase/diagnostics/operational-release-rpc-inventory.sql`. The diagnostic is SELECT-only and returns a single JSON document containing:

- exact relation presence, kind, RLS and FORCE RLS state;
- required operational columns;
- **every overload** of each named RPC, with identity arguments, return type, routine kind, SECURITY DEFINER flag, function configuration, owner, effective execute privileges and expanded ACL entries (including PUBLIC);
- policies for core facility, claims, settlement, pre-authorization and relevant Storage objects;
- the `facility-logos` and legacy `logos` bucket metadata.

A Node contract test guards the read-only boundary and required evidence fields. The test is wired into both CI validation and the CareFlow quality gate. It does not connect to production.

## Fresh production findings

### Relations and columns

The diagnostic confirms the following relations are missing:

- `withholding_tax_receipts`, `withholding_tax_receipt_corrections`;
- `claims_settlement_remittances`, `claims_settlement_receipt_months`;
- `settlement_exceptions`, `settlement_exception_audit_events`;
- `claim_cases`, `claim_case_events`;
- `preauthorization_submissions`, `preauth_documents`;
- `facility_letterhead_settings`, `claim_diagnosis_drafts`.

Present relations include `facilities`, `facility_memberships`, `claims_settlement_periods`, `claims_outstanding_periods`, `preauth_submissions`, and `preauth_document_registry`. The latter two pre-authorization objects are distinct contracts: the legacy `preauth_submissions` queue is not the prepared-only `preauthorization_submissions` target, and `preauth_document_registry` is not `preauth_documents`.

Required settlement columns remain absent:

- `claims_settlement_periods.approved_gross_amount`;
- `claims_settlement_periods.actual_receipt_date);
- certificate-backed/provisional/actual WHT and approved-balance fields on `claims_outstanding_periods`.

The current `claims_outstanding_periods` is a SECURITY INVOKER view, but its exposed columns do not include the certificate-backed accounting contract. It must not be used to represent WHT certificate credits.

### RPC overload inventory and pre-authorization ACL

Among the named operational RPCs, only the existing public and private `finalize_preauthorization_handoff` functions were found. The named settlement exception, remittance, WHT certificate, configured WHT rate, claim-case, facility administration and letterhead RPCs were absent.

The exact eight-argument pre-authorization finalizer pair was inspected:

| Check | Public wrapper | Private helper |
|---|---|---|
| Routine | `public.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)` | `security_internal.finalize_preauthorization_handoff(uuid,jsonb,numeric,jsonb,jsonb,text,text,text)` |
| SECURITY DEFINER | Yes | Yes |
| Empty search path | Yes | Yes |
| Authenticated EXECUTE | Yes | Yes |
| Anonymous effective EXECUTE | No | **Yes, through PUBLIC ACL** |

The private helper's effective ACL includes `PUBLIC EXECUTE`. A separate read-only privilege check confirms `anon` and `PUBLIC` do **not** have USAGE on `security_internal`, while `authenticated` does. Therefore, the helper's PUBLIC function ACL is a real least-privilege defect to correct in the forward-only release bundle, but the current schema-usage boundary prevents anonymous callers from reaching it through the schema. Do not overstate this as an anonymously reachable RPC today.

The public wrapper remains SECURITY DEFINER (not the intended SECURITY INVOKER wrapper), although its ACL denies anon and allows authenticated. The intended prepared-handoff table is still missing and the live helper's relation contract remains incompatible. Keep the prepared handoff disabled. The source hardening work must be reconciled and rehearsed before any production permission change.

### Facility and Storage

- `facilities`: 0 rows.
- `facility_memberships`: 0 rows.
- Both facility relations have RLS enabled.
- The public `logos` bucket exists.
- The `facility-logos` bucket is absent.

The shared public `logos` bucket is not a substitute for facility-scoped logo storage. Keep facility-specific letterhead saving and logo upload disabled.

## Required forward-only dispositions

1. Include the private finalizer PUBLIC-ACL correction and public-wrapper SECURITY INVOKER contract in the reviewed prepared-handoff release bundle. Validate both wrapper and helper grants against the exact signature.
2. Release facility onboarding and membership functions only after ownership mapping is approved and two-facility isolation is tested.
3. Release settlement period extensions, remittance ledger/view, reversal behavior and exception lifecycle as a dependency-ordered unit.
4. Release WHT certificate receipt/correction tables and RPCs only with append-only corrections, certificate uniqueness, journal caps and the certificate-backed outstanding view.
5. Release claim-case lifecycle, diagnosis draft persistence, and facility-specific letterhead/Storage separately behind their existing flags.
6. Run the new overload inventory and the existing detailed release diagnostics on a restored production copy before proposing any production change.

Do not run `supabase db push --linked`, migration repair, production DDL/DML, grant or RLS changes, Auth changes, Storage changes, Edge Function deployments, or feature-flag changes under this report.

## Evidence limits

This query enumerates all overloads only for the explicitly named operational RPC set. It does not prove function-body semantics, behavioral correctness, multi-facility isolation, or migration provenance. It does not replace the 74-row migration crosswalk, restored-copy rehearsal, or explicit production release authorization.

No production object, record, migration-ledger row, grant, RLS policy, Auth setting, Storage object, Edge Function, deployment or feature flag was changed during this inspection. No paid Supabase branch was created. Backup development remains paused.
