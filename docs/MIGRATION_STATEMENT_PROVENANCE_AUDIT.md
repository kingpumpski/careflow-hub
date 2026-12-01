# Exact SQL statement provenance audit

This is a read-only evidence tool for reconciling the production Supabase migration ledger with SQL files in this repository. It does not connect to Supabase, mutate the database, repair migration history, or decide whether a migration is safe to replay.

## Export the production ledger

After confirming that you are connected to the intended project, run this **read-only** query in the Supabase SQL editor:

```sql
SELECT version, name, statements
FROM supabase_migrations.schema_migrations
ORDER BY version;
```

Export the complete result as JSON. Keep the original export unchanged and store it outside the repository if it contains SQL you do not want committed. The JSON must be either an array of rows or an object with a `rows` array. Each row must contain string `version` and `name` fields; `statements` may be an array of SQL strings or one SQL string.

Do not include database credentials, API keys, JWTs, or other secrets in the export. Do not edit the JSON to remove rows or reformat it before hashing.

## Run the audit

From the repository root:

```bash
npm run audit:migration-statements -- --ledger /path/to/production-migration-ledger.json
```

For machine-readable output:

```bash
npm run audit:migration-statements -- --ledger /path/to/production-migration-ledger.json --json
```

The report now includes the SHA-256 of the **original ledger export file bytes**, so the audit result can be tied to the exact evidence file. Preserve the raw export, that hash, the JSON audit report, and reviewer disposition together. Do not commit the raw export into the repository.

The tool separately computes SHA-256 over exact SQL statement UTF-8 bytes. It does not normalize whitespace, rewrite SQL, concatenate split statements, or use filename similarity as content proof. It reports exact single-statement source matches, ambiguous identical source files, unresolved rows, and duplicate ledger version groups.

## Interpret results carefully

- **Exact content match** proves that one exported ledger statement is byte-identical to one repository migration file. It does not prove that the migration's effects remain present or that replay is safe.
- **Unmatched** means the available exported statement payload did not exactly match a single current source file. It does not prove the migration was never applied; deployed SQL may have been transformed, split, renamed, or sourced from an unavailable historical revision.
- **Ambiguous** means more than one repository file has identical content. Human provenance review is required.
- **Duplicate ledger version** is an integrity exception. The tool reports every repeated version and row count; it does not silently deduplicate or reorder ledger rows.
- Rows with multiple recorded statements are deliberately not concatenated because the original file bytes and statement boundaries cannot safely be inferred.

Retain the raw export, its SHA-256, the audit JSON output, and reviewer disposition together as release evidence. Resolve each row using Git history, deployment artifacts, and catalog/function definitions. Do not rename or rewrite applied migrations, run `migration repair`, or dispatch production deployment based solely on this report.

The production release gate remains unchanged: a verified backup and restored-copy rehearsal, a complete ordered forward-only migration crosswalk, and explicit production approval are still mandatory.
