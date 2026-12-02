# Migration provenance crosswalk — candidate layer

This report composes the exact UTF-8 statement audit with a second, strictly candidate-only token-equivalence pass.

## Classification order

1. **Exact byte match** — existing SHA-256 audit result; exact source bytes match one exported statement.
2. **Candidate only** — an unmatched single-statement ledger row has exactly one token-equivalent source file, and no other unmatched row claims that same file.
3. **Ambiguous** — multiple source files match, or multiple ledger rows claim the same candidate source.
4. **Unresolved** — no token-equivalent source is found or tokenization fails.
5. **Skipped** — the ledger row contains zero or multiple statement strings and cannot safely be compared as one source file.

The candidate layer excludes source files already used by exact matches or involved in exact-match ambiguity. It records the original statement SHA-256 and a separate token fingerprint SHA-256.

## Filename-only hints

The crosswalk also reports filename hints for unmatched ledger rows. It removes an optional 14-digit source timestamp and normalizes punctuation/case to find likely renamed source files. These are **navigation hints only**: they do not inspect SQL content, establish equivalence, or prove deployment. The exact-byte and token-candidate passes remain separate and authoritative for their limited evidence classes.

## Run

```bash
npm run audit:migration-provenance -- --ledger /path/to/unchanged-production-export.json
npm run audit:migration-provenance -- --ledger /path/to/unchanged-production-export.json --json
```

## Release controls

- Token equivalence is lexical evidence only, not PostgreSQL parsing, semantic equivalence, or proof of deployment.
- Candidate-only rows require human review against Git history and deployment artifacts.
- Catalog evidence is a separate check: presence of an object does not prove which migration created it.
- Never use this output to repair the migration ledger, mark migrations applied, or authorize replay.
- Keep the export unchanged and identify it by its SHA-256.
- No production database or deployment operation is performed by this command.
