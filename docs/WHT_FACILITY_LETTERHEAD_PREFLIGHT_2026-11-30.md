# WHT certificate and letterhead production preflight — 2026-11-30

**Scope:** read-only catalog inspection of the connected Supabase project `jajfdgknctzqypdtvmxo`. The project identity must still be explicitly confirmed before any production write, migration, deployment, grant, RLS or Storage change.

**Diagnostic:** `supabase/diagnostics/wht-facility-letterhead-release-check.sql`

## Results

The diagnostic executed successfully and returned no catalog errors. The checks returned the following release blockers:

| Capability / object | Observed result | Release implication |
|---|---|---|
| `public.withholding_tax_receipts` | Missing | WHT certificate capture cannot be enabled |
| Receipt columns and duplicate-protection indexes | Missing with the relation | Receipt evidence and idempotency contract are not deployed |
| `withholding_tax_receipts_read` policy | Missing | Facility-scoped read access is not deployed |
| `record_withholding_tax_receipt(uuid,text,date,date,numeric,text)` | Missing | Certificate posting RPC is not deployed |
| `get_configured_withholding_tax_rate(uuid)` | Missing | Facility/global configured-rate reader is not deployed |
| `withholding_tax_receipts_immutable` trigger | Missing | Append-only receipt protection is not deployed |
| `claims_outstanding_periods` | View exists and is SECURITY INVOKER, but does not join `withholding_tax_receipts` | It is not a certificate-backed WHT balance source; do not represent certificate credits in outstanding balances |
| `get_facility_letterhead_settings(uuid)` | Missing | Facility-specific letterhead read path is not deployed |
| `save_facility_letterhead_settings(uuid,jsonb)` | Missing | Facility-specific letterhead save path is not deployed |
| `storage.buckets.facility-logos` | Missing | Facility logo storage is not deployed |
| Facility logo Storage policies | All four expected policies missing | Scoped logo read/write access is not deployed |
| `get_report_letterhead_settings` | Missing | Report letterhead reader is independently blocked |

The view check confirms `security_invoker=true`, but the view definition does not reference the certificate receipt table. This is an important distinction: the view's execution mode is not the same as correct WHT accounting semantics.

## Required behavior before release

- Keep provisional WHT based on submitted claims, insurer-advice actual WHT based on approved gross, and certificate-backed WHT credits as three distinct values.
- Only a received certificate may post Dr Withholding Tax Receivable / Cr Accounts Receivable. It must not be treated as cash.
- A certificate amount must not exceed the unreceipted confirmed actual WHT for its settlement period.
- Receipt rows and their certified-WHT journal postings must be append-only, duplicate-protected and facility-scoped.
- Replace and verify `claims_outstanding_periods` so only received certificates reduce Accounts Receivable; keep SECURITY INVOKER behavior and verify approved gross, provisional WHT, actual WHT and certified WHT separately.
- Facility letterhead reads must require facility membership and an approved document/settings permission; saves must require `settings.manage`. Logo object paths and Storage policies must enforce facility boundaries.
- Report letterhead is a separate capability and requires its own exact signature, security, grants, allowlist and rendered-output checks.

## Source and safety status

- PR #164 (prepared pre-authorization release catalog preflight) merged after all four required checks passed.
- PR #165 adds the targeted WHT/facility-letterhead diagnostic; its CI checks must pass before merge.
- Source migrations for WHT certificate receipts, the configured WHT rate reader and facility letterhead remain in the repository. The read-only production evidence above shows they are not deployed in the connected project.
- No production DDL, DML, migration-ledger edit, permission/grant change, Storage change, deployment or feature-flag activation was performed.
- WHT certificate capture, facility-specific letterhead and report letterhead remain disabled.
- Backup development remains paused.
