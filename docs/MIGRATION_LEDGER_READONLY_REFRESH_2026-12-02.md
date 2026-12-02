# Migration ledger read-only refresh — 2026-12-02

**Project:** `jajfdgknctzqypdtvmxo` (claims tracker)  
**Observed project status:** `ACTIVE_HEALTHY`  
**Database:** PostgreSQL 17.11, `eu-west-1`  
**Repository main commit inspected:** `06efc2a26267944d066fb50b4caa4f57c2689617`

## Results

| Measure | Result |
|---|---:|
| Timestamped SQL migration files on main | 166 |
| Production `schema_migrations` rows | 74 |
| Rows with NULL/empty statement arrays | 0 |
| Rows with exactly one statement string | 74 |
| Total SQL statement strings | 74 |
| Total stored SQL statement characters | 214,051 |
| Names without a 14-digit source timestamp prefix | 41 |
| Names with a timestamp prefix different from ledger version | 33 |
| Duplicate source timestamp groups | 3 |

Duplicate groups:

| Version | Source files |
|---|---|
| `20260907140000` | `20260907140000_preauth_atomic_hardening.sql`; `20260907140000_preauth_versions_workflow_hardening.sql` |
| `20260907144000` | `20260907144000_preauth_document_integrity.sql`; `20260907144000_preauth_document_lifecycle.sql` |
| `20260907145000` | `20260907145000_preauth_audit_events.sql`; `20260907145000_preauth_workflow_transitions.sql` |

## Queries and methods

Production ledger shape was inspected read-only using:

```sql
select
  count(*) as ledger_rows,
  count(*) filter (
    where statements is null or cardinality(statements) = 0
  ) as rows_without_statements,
  count(*) filter (
    where name is null or btrim(name) = ''
  ) as rows_without_name,
  count(*) filter (
    where left(name, 14) ~ '^[0-9]{14}$'
      and left(name, 14) <> version
  ) as name_version_prefix_mismatches,
  min(version) as min_version,
  max(version) as max_version
from supabase_migrations.schema_migrations;
```

A separate shape query confirmed all 74 rows contain exactly one statement string and total 214,051 SQL characters. The repository count and duplicate groups were derived from the recursive Git tree at the stated main commit.

## Interpretation

A production ledger `version` is the applied migration identity. The optional source timestamp embedded in `name` may differ, especially for imported legacy migrations. Therefore, the 33 differing prefixes are not, by themselves, proof of a damaged ledger. Likewise, custom names without timestamps are not proof of missing source SQL.

This report does **not** claim exact-byte provenance. The full unchanged JSON export, its raw-file SHA-256 and the corresponding current-tree exact-byte/token crosswalk were not captured in this session. Historical crosswalk candidates remain unverified.

## Outstanding release gates

- Capture and hash the unchanged full 74-row export.
- Run exact-byte statement audit and candidate-only token crosswalk against current main.
- Reconcile all duplicate-version groups and unresolved historical rows using original deployment artifacts and live catalog evidence.
- Verify encrypted backup and a separate-project restore rehearsal.
- Test the reviewed forward-only sequence on empty disposable PostgreSQL and a restored production copy.
- Keep production migration apply blocked until all gates and explicit release approval are satisfied.

No production SQL, data, migration ledger, permissions, RLS, Auth, Storage, Edge Functions or feature flags were changed.
