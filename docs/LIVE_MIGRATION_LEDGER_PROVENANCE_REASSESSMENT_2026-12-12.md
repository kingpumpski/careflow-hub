# Live migration-ledger provenance reassessment — 2026-12-12

## Purpose

This addendum records a direct, read-only inspection of the live production migration ledger. It supplements, but does not overwrite, the earlier audit based on the separately exported ledger file.

## New live-database evidence

The live project `jajfdgknctzqypdtvmxo` exposes `supabase_migrations.schema_migrations` with these columns:

- `version`
- `statements` (text array)
- `name`
- `created_by`
- `idempotency_key`
- `rollback` (text array)

A read-only aggregate query returned:

- **76** ledger rows.
- **76** rows with recorded SQL statements.
- **0** rows with a null or empty statement array.
- **1** statement per row.
- **229,966** total statement characters.

This is materially better evidence than a version/name-only ledger listing. The live ledger contains the SQL payloads required for an exact-content provenance audit. The SQL payloads are the database's recorded migration statements; they do not by themselves prove that the current repository has retained the original source file or that the resulting schema still matches the intended state.

## Direct source comparisons completed

Direct byte comparisons against the current repository's corresponding December 11 migration files confirmed exact UTF-8 content matches for:

- `20261211145241_harden_live_public_anonymous_access.sql`
- `20261211150831_restore_system_administrator_and_claims_settlement_permissions.sql`

Historical comparisons by current filename/suffix are incomplete: some ledger names map to current files, some have changed timestamps or names, and some do not have a direct filename match. A filename mismatch must not be interpreted as proof that the migration was not applied.

The earlier report's exact/token-equivalent/unresolved counts were produced from a separate export fingerprint. Those counts must not be treated as the final live-ledger crosswalk until the live SQL arrays are exported unchanged and the repository-wide audit is rerun against that export. Exploratory token comparisons are not accepted as proof of provenance.

## Reproducible live export

Run this read-only query in the production SQL editor:

```sql
select json_agg(
  json_build_object(
    'version', version,
    'name', name,
    'statements', to_json(statements),
    'created_by', created_by,
    'idempotency_key', idempotency_key,
    'rollback', to_json(rollback)
  )
  order by version
)::text as ledger_export
from supabase_migrations.schema_migrations;
```

Copy the returned `ledger_export` value unchanged into a UTF-8 file named `careflow-production-ledger-live.json`. Do not reformat, normalize, or edit the JSON after copying it. Preserve the original file and compute its SHA-256 before any further processing.

Then run the repository's existing read-only audit:

```powershell
npm run audit:migration-statements -- --ledger .\careflow-production-ledger-live.json --json
```

The audit uses exact SHA-256 matching over UTF-8 SQL bytes with no SQL normalization. It accepts an array of rows containing `version`, `name`, and `statements`.

## Next provenance actions

1. Re-run the exact-byte audit against the live export, not the earlier export.
2. Preserve the new raw export and its SHA-256 as the current baseline.
3. Investigate every non-match against all current source files and available historical Git commits/archives. Do not limit the search to filename matches.
4. Classify each ledger row as exact, ambiguous, or unresolved. Token-level similarity may guide investigation but is not proof that the source file was executed.
5. Reconcile duplicate source timestamps and historical rename/revision cases without changing deployed ledger history or rewriting old migration files.
6. Produce a dependency-ordered, forward-only pending migration manifest with checksums, prerequisites, expected effects and postflight assertions.

## Safety and release status

- This investigation made **no** production database changes.
- No migration was applied, repaired, marked as applied, or deleted.
- No production rows, permissions, Auth settings, Storage objects or feature flags were changed.
- Existing facility and business records remain protected.
- Backup development remains on hold; PR #128 remains untouched.
- The restored-database rehearsal remains a separate hard gate. A ledger export or disposable PostgreSQL replay is not a production backup restore.

**Conclusion:** the live ledger SQL payloads are now confirmed available, so a fresh provenance export can be generated without waiting for a version/name-only export from the project owner. The complete crosswalk and restored-database release gate are still open.
