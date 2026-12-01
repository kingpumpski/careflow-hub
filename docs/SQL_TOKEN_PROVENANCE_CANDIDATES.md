# SQL token-equivalence candidate comparison

The exact migration statement audit intentionally requires byte-identical UTF-8 content. This helper provides a separate, conservative candidate-generation layer for cases where exported SQL has different whitespace or comments.

## What it does

- Ignores whitespace, line comments, and nested block comments.
- Folds unquoted SQL words to lowercase, consistent with PostgreSQL's case-insensitive treatment of unquoted identifiers and keywords.
- Preserves quoted identifiers, string literals, dollar-quoted function bodies, numeric spelling, operators, and punctuation.
- Rejects unterminated comments and quoted values rather than guessing.

## What it does not prove

This is a lexical comparator, not a PostgreSQL parser or semantic equivalence checker. It does not expand aliases, resolve search paths, reorder clauses, normalize literals, or establish that a migration's effects remain present. A token-equivalent result must be labelled **candidate only** and reviewed against Git history, deployed catalog/function definitions, and deployment artifacts. Never use it to mark a migration applied, repair the migration ledger, or authorize replay.

Dollar-quoted function bodies are deliberately preserved as a single exact token. This avoids pretending to understand procedural SQL. Differences inside those bodies therefore remain visible.

Run its contract tests with:

```bash
node --test scripts/tests/sql-token-provenance.test.mjs
```
