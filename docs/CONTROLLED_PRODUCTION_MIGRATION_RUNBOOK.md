# CareFlow Hub — controlled production migration runbook

**Target:** Supabase project `jajfdgknctzqypdtvmxo`  
**Status:** Authorized in principle by the project owner on 2026-12-02; execution remains gated by the checks below.  
**Scope:** Facility onboarding, facility membership and permissions, settlement reporting, provisional/actual WHT, certificate evidence and corrections, and facility/report letterhead settings.

## Non-negotiable safeguards

- Do not use `supabase db push --linked`, migration repair, or manual edits to `supabase_migrations.schema_migrations`.
- Do not mark a migration applied because an object already exists or because a token-equivalence candidate was found.
- Do not assign existing claims, payments, withholding-tax, insurer, doctor, procedure, patient, or client-company records to a facility without an approved record-level ownership map.
- Do not seed a facility, membership, or owner identity in production by assumption.
- Do not enable WHT certificate capture, facility letterhead saving, or facility onboarding until the corresponding database objects, grants, RLS policies, and RPC contracts have been verified.
- Keep the pre-authorization module as a document preparation and officer handoff tool. It is not an insurer submission channel.
- Keep backup feature development paused. No paid Supabase branch/project is to be created.

## Release gates

1. **Project identity:** verify the target ref is `jajfdgknctzqypdtvmxo` and project status is `ACTIVE_HEALTHY`.
2. **Migration provenance:** export the production migration ledger unchanged; record its SHA-256; run the exact-byte audit and candidate-only token crosswalk. Review candidate, ambiguous, skipped, and unresolved rows against Git history and deployment evidence. Token similarity is not proof of deployment.
3. **Schema and data inventory:** run `supabase/diagnostics/production-release-preflight.sql` (the same file exercised by the disposable PostgreSQL workflow); compare every required object, RPC, RLS policy, and facility scope result with the release manifest. Reconcile existing unscoped records with an owner-approved mapping or explicitly retain them in a safe legacy access model.
4. **Restore rehearsal:** obtain a verified backup through an already approved backup mechanism and rehearse restoration into an isolated, non-production environment. Verify database and Storage evidence and application-level integrity. Do not create a paid Supabase branch to satisfy this gate.
5. **Disposable validation:** run the repository's full migration and database contract suites against disposable PostgreSQL. Rehearse the proposed forward-only release sequence in dependency order; verify rerun/idempotency assumptions and rollback/compensation boundaries.
6. **Pre-deploy review:** review SQL diffs, grants, RLS policies, SECURITY DEFINER search paths, trigger behavior, data backfills, and the effect on existing production rows. Require a written facility ownership decision for every existing operational dataset that needs facility scoping.
7. **Production window:** re-check project identity, migration ledger fingerprint, schema preflight, backup evidence, and ownership map immediately before the window. Apply only the reviewed pending migrations in dependency order, one controlled unit at a time, using the Supabase migration mechanism. Stop on the first unexpected result.
8. **Post-deploy verification:** re-run the preflight; test onboarding, membership isolation, report reads, WHT advice capture, certificate posting/correction, letterhead isolation, and immutable journal controls with approved test identities. Verify no existing record was silently reassigned and no legacy figures were misrepresented as certificate-backed credits.

## Preflight source of truth

- `supabase/diagnostics/production-release-preflight.sql` is the canonical production preflight and is executed by the disposable PostgreSQL workflow.
- Its ACL and policy inventories are emitted as `REVIEW` rows for human least-privilege assessment; they do not automatically declare a policy safe.
- `scripts/production-release-preflight.sql` is a separate compact snapshot query. Do not use it as a replacement for the canonical diagnostic or claim it is the CI-validated source.

## Current verified baseline (2026-12-02)

- Production project is active and healthy.
- Migration ledger contains 74 rows; latest applied version is `20260921160938`.
- Facility and membership tables exist but were empty at the last read-only inspection.
- The production ledger stores one statement per row (74 statements; approximately 214 KB total SQL text).
- The following production objects were absent at the last inspection: WHT certificate receipt and correction tables, settlement exception/remittance/receipt-month tables, and the reviewed onboarding, membership, provisional-WHT, WHT certificate, and letterhead RPCs.
- Existing operational tables have no `facility_id` column: `insurance_companies`, `client_companies`, `doctors`, `procedures`, `patients`, `claims`, `payments`, and `withholding_tax`.
- There is one existing superuser identity, but no production facility or active facility membership. This does not establish ownership of existing records.

## WHT accounting acceptance criteria

- Provisional WHT is a submission-stage estimate using the facility-configured rate snapshot.
- Actual WHT is the exact amount stated in insurer payment advice; preserve variance against expected WHT.
- Expected WHT on approved gross is comparison-only.
- Only net certificate-backed WHT evidence reduces insurer accounts receivable.
- Certificate corrections retain original evidence and original journals; corrections are compensating, append-only entries.
- A certificate correction must not be confused with reversing insurer payment advice.

## Stop conditions

Stop without applying further migrations if any of the following occurs:

- The live migration ledger differs from the reviewed export.
- A migration's provenance is unresolved and the sequence depends on it.
- A required pre-existing object differs materially from the migration's expected shape.
- A backfill would need inferred facility ownership.
- Backup/restore rehearsal is unavailable or fails.
- A required RLS policy, permission, or function grant is broader than reviewed.
- A migration fails, partially applies, or returns an unexpected row/object count.

A stop is not permission to repair migration history, bypass RLS, or manually patch production. Record the exact failing step and prepare a forward-only corrective migration for review.
