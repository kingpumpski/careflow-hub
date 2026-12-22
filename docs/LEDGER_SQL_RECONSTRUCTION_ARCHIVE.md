# Reconstructing SQL recorded in the production migration ledger

The production ledger export contains one non-empty SQL string for each of its 76 migration rows. The 2026-12-22 crosswalk report's per-row `statementSha256` values were independently checked against the UTF-8 SQL strings in the export: all 76 matched.

The archive utility reconstructs those recorded SQL bodies into a separate evidence directory. It preserves each `statements[0]` string byte-for-byte, sorts files by migration version, and writes a manifest containing the source-ledger SHA-256 and each SQL file's SHA-256.

## Command

Place the ledger export and crosswalk JSON in the repository root (or adjust the paths), then run:

```powershell
npm run reconstruct:migration-ledger-archive -- --ledger ".\careflow-production-ledger-export-20261218.json" --crosswalk ".\careflow-migration-provenance-crosswalk-20261222.json" --out ".\careflow-ledger-reconstruction-20261222"
```

The command fails closed if:
- a migration version is missing, malformed, or duplicated;
- a row does not contain exactly one non-empty SQL string;
- the crosswalk's ledger export hash does not match the supplied ledger file;
- any row's statement hash does not match the crosswalk;
- the output directory already exists; or
- the requested output is inside `supabase/migrations/`.

## Expected output

The archive directory contains:
- one `<version>_<name>.sql` file per ledger row;
- `manifest.json` with source and per-file hashes; and
- this safety/readme notice.

The expected report for the supplied 76-row export is 76 SQL files, 76 verified statement hashes, and the source ledger SHA-256:

`3b8b1761bfec5ff91ad9e20cffa3e39d346ebba8662515f42e9f580fbb9643ed`

## Safety boundary

This utility only reads JSON and writes local files. It does not connect to PostgreSQL, execute SQL, update the migration ledger, change Git refs, or modify production.

The generated SQL bodies are reconstructed from ledger records, not byte-identical recoveries of the original migration files. Comments and original source formatting may be absent. The archive must remain outside `supabase/migrations/`; do not run it against production. Review the entire ordered sequence and rehearse it in an isolated PostgreSQL 17 Supabase-compatible environment before using it as a basis for any forward-only convergence plan. A successful replay would still not prove the live database's migration history or authorize production changes.
