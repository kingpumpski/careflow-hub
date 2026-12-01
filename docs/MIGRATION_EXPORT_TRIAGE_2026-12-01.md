# Production migration export triage — 2026-12-01

**Repository:** `kingpumpski/careflow-hub`  
**Source baseline:** `54b0b9ca8b4034e436ac33208e946728ea914714`  
**Production export:** user-supplied `Pasted text(20261201-024006).txt`  
**Export SHA-256:** `c05cfe8eaa525744900b7b38a882f6e2a7e4eef3433bb7fb860bee6f6a1bb940`

## Scope and evidence integrity

This is a preliminary filename-level triage of the supplied export against the current `main` migration tree. It is not a completed SQL-content provenance crosswalk and does not establish that any source migration was or was not applied.

The export contains 74 ledger rows. The inspected rows have unique version values and unique ledger names, each row carries one SQL statement, and the highest version is `20260921160938`. The current repository tree contains 153 SQL migration files.

The export must remain unchanged and outside the repository. Keep the original file, its SHA-256, any machine-readable audit output, and reviewer dispositions together as release evidence.

## Filename-level observations

The following counts were produced by comparing ledger `name` values with current migration basenames:

| Classification | Rows | Meaning |
|---|---:|---|
| Exact basename match | 15 | Ledger name exactly equals one current migration basename (without `.sql`). |
| UUID punctuation-normalized match | 10 | A unique candidate appears only after treating hyphens and underscores as equivalent in the basename. |
| No normalized basename match | 49 | No current migration basename matches under that narrow punctuation normalization. |
| **Total** | **74** | Every ledger row is counted once. |

The UUID punctuation normalization only accommodates the export's underscore-form UUID names versus the repository's hyphen-form UUID filenames. It is a search aid, not a claim that the SQL content is equivalent. The 49 unmatched names may refer to transformed SQL, older source revisions, renamed files, combined/split migrations, or unavailable deployment artifacts.

The repository contains duplicate source timestamp groups at:

- `20260907140000`
- `20260907144000`
- `20260907145000`

These source collisions must be resolved through Git history and deployment evidence. Do not rename or rewrite historical migration files to make the timestamps unique.

## Important content-level limitation

The repository's existing `audit:migration-statements` command compares exact UTF-8 SQL bytes. The supplied export stores compacted SQL statements, so filename similarity and exact-byte non-matches must not be treated as proof of non-application. A complete content-level review still needs to compare the exported statements with source history and any authoritative deployed SQL artifacts. If a token-level SQL comparison is introduced, it must report candidate similarity only and retain exact statement hashes; it must not silently upgrade a normalized match to verified provenance.

No complete exact-byte or token-level crosswalk is claimed in this document. No individual ledger row has been approved for replay or repair on the basis of this triage.

## Prioritized next steps

1. **Recover historical source evidence:** retrieve the exact source revisions or deployment bundles associated with the 49 unmatched names and all three duplicate timestamp groups.
2. **Complete statement-level disposition:** for every one of the 74 rows, record exact source file/revision, statement checksum, evidence source, reviewer, and status (`verified`, `candidate`, `unresolved`, or `ambiguous`).
3. **Reconcile live catalog evidence:** map current tables, columns, constraints, functions, triggers, RLS policies, grants and Storage policies to the migration effects they are expected to establish. Catalog presence alone does not prove historical source provenance.
4. **Build a forward-only release manifest:** distinguish already represented changes, unapplied changes, superseded changes, and changes requiring a new additive corrective migration. Preserve original applied history.
5. **Rehearse on a verified restored copy:** run the entire proposed release order and feature-specific contract tests before any production release decision.

## Safety decision

- Production migration ledger repair is not authorized.
- Do not run `supabase migration repair`, rename applied migrations, or use filename similarity to mark migrations as applied.
- Do not run `supabase db push --linked`.
- No production DDL, DML, grants, RLS, Auth, Storage, Edge Function deployment, or feature-flag activation is authorized by this triage.
- The production project identity still requires explicit confirmation before any production write or deployment.
- Backup feature development remains paused; do not modify PR #128. The required verified backup and separate-project restore rehearsal remains a release prerequisite, not permission to resume backup feature development.
