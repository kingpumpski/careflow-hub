# Historical migration provenance scan

## Purpose

The production migration ledger may contain SQL that no longer has an exact match in the current `supabase/migrations` directory. This read-only scanner extends the current-tree exact-byte audit to migration SQL blobs reachable from locally available Git refs.

It is intended to recover historical source candidates before a forward-only release manifest is prepared. It does not decide whether a migration was deployed or whether its effects remain present.

## Run

From a complete local clone:

```bash
git fetch --all --tags --prune
npm run audit:migration-history -- --ledger /path/to/unchanged-production-ledger.json --json
npm run test:migration-history
```

Keep the original production export outside the repository. The tool fingerprints the original export bytes before parsing it. It compares each single-statement ledger row against exact UTF-8 bytes using SHA-256; it does not normalize SQL, concatenate multiple statements, or infer matches from names or timestamps.

## Result classifications

- **Current exact match:** byte-identical SQL exists in the current migration tree.
- **Historical exact match:** byte-identical SQL exists in a migration blob reachable from a locally available Git ref, but not as a unique current-tree source.
- **Ambiguous:** more than one distinct migration source path contains identical SQL, or the ledger contains duplicate version identifiers.
- **Unresolved:** no byte-identical source was found in the scanned Git objects.

The report includes the ledger-export fingerprint, number of local refs and reachable commits scanned, migration paths/blob counts, source paths, statement hashes and Git blob IDs for historical exact matches.

## Important limitations and release safety

1. The scanner covers only Git refs and objects already present in the clone. Fetch remote branches and tags first. Deleted or unreachable Git objects and external deployment archives cannot be recovered by this scan.
2. A historical exact match proves only that byte-identical SQL exists in reachable Git history. It does **not** prove that the SQL was deployed, which ledger row applied it, or that its effects remain present.
3. A non-match does not prove that a migration was unapplied. SQL may have been transformed, split, renamed, generated elsewhere, or stored in an unavailable archive.
4. Ambiguous matches and duplicate ledger versions require a reviewed human crosswalk. Do not resolve them by renaming or rewriting migration files.
5. Do not run `supabase db push --linked`, replay historical migrations, mark migrations applied, or alter the production migration ledger on the strength of this report.
6. The production database remains unchanged. Production DDL, grants, RLS, Auth, Storage, data changes, and feature-flag enablement require a separate restored-database rehearsal and explicit release approval.

The scanner is evidence collection only; it never authorizes migration repair, replay, production DDL, or deployment.


## Historical token-equivalence crosswalk

The same `audit:migration-history` command also emits a separate `tokenCrosswalk` section. Unlike the current-tree-only `audit:migration-provenance` command, this section compares each still-unmatched single-statement ledger row against migration SQL blobs collected from every locally reachable Git ref.

The token crosswalk reports:
- **historical-token-candidate-only:** one historical blob has the same token sequence after the tokenizer's limited lexical normalization.
- **ambiguous:** multiple historical blobs have the same token sequence, or one source blob would be reused by multiple ledger rows.
- **unresolved:** no token-equivalent historical blob was found.
- **skipped:** the ledger row contains multiple exported statements, so statement boundaries are not inferred.

Each candidate includes its source path, content SHA-256, Git blob IDs, statement SHA-256, and token fingerprint. The token layer is a navigation aid only. It is not PostgreSQL parsing, semantic equivalence, or deployment evidence. Review candidates against the original SQL, Git history, deployment artifacts, and live catalog state before recording any provenance conclusion.

Before running either audit, fetch the refs you intend to inspect:

```bash
git fetch --all --tags --prune
npm run audit:migration-history -- --ledger /path/to/unchanged-production-ledger.json --json
npm run test:migration-history
```

The JSON report's `tokenCrosswalk` section must not be confused with the separate `audit:migration-provenance` report, which scans only the current `supabase/migrations` directory.
