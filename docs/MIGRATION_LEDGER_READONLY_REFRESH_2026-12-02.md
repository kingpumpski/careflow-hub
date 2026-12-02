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


## Duplicate-version SQL collision review

The six source files in the three duplicate groups were inspected individually.

| Duplicate version | Observed source interaction | Risk |
|---|---|---|
| `20260907140000` | `preauth_atomic_hardening.sql` defines atomic fingerprint/deduplication and creation RPCs; `preauth_versions_workflow_hardening.sql` creates version/submission tables and version/submit RPCs. | Distinct object families, but the same migration identity makes ordering and historical application ambiguous. |
| `20260907144000` | Both files create `public.preauth_documents` and define `public.register_preauth_document(uuid, integer, text, text, text, text, text, text, jsonb)`. The lifecycle variant adds columns/constraints, replaces the narrower unique key with a format-aware key, drops the same-signature function, and recreates it with different parameter meanings/defaults. | **Highest risk.** These are not independent migrations. Correct replay requires integrity first and lifecycle second; running only one variant or reversing order produces a materially different schema/RPC contract. |
| `20260907145000` | `preauth_audit_events.sql` creates the audit-event table and record RPC; `preauth_workflow_transitions.sql` defines the workflow transition RPC. | Different primary objects, but the duplicate version still prevents treating them as separately ordered applied migrations. The transition function shown in this file does not itself call the audit-event RPC. |

The disposable replay workflow reports a step named “Normalize duplicate migration versions for disposable replay”. That is a test-environment accommodation only. It does not resolve the production migration ledger, prove which SQL variants were applied, or authorize changing historical filenames.

### Required disposition

- Preserve both source files in each group while their original production provenance is unresolved.
- Verify the temporary replay normalizer preserves the intended order for the `20260907144000` pair and does not silently omit either file.
- Compare the final live `preauth_documents` relation, constraints, indexes, RLS policies, and exact `register_preauth_document` argument names/defaults/body with the two variants.
- Recover the original applied SQL from the verified backup/deployment artifact or a trusted historical source before assigning production provenance.
- If the original SQL cannot be recovered, plan a reviewed forward-only compatibility migration against a restored production copy. Do not rewrite or repair the production ledger.

This source review increases confidence about the collision mechanics, but it does not resolve CF-DB-01.


## Production catalog comparison for the document collision

A separate read-only catalog query against the connected production project returned:

- `to_regclass('public.preauth_documents')` is NULL: the relation defined by both duplicate `20260907144000` source variants is absent.
- The expected nine-argument function `public.register_preauth_document(uuid, integer, text, text, text, text, text, text, jsonb)` is absent.
- A different five-argument public wrapper exists: `public.register_preauth_document(uuid, integer, jsonb, text, uuid)`, returning `public.preauth_document_registry` through `security_internal.register_preauth_document(...)`.

This confirms the current production catalog is not simply the final schema produced by either of the two nine-argument source variants. It does not establish whether either source migration was applied historically and later superseded, whether the production feature was implemented through a separate lineage, or which original SQL was deployed. The migration ledger names alone cannot answer that.

**Disposition:** do not apply either duplicate source migration to production based on the current source tree. Reconcile the live `preauth_document_registry` contract, internal helper, table constraints, storage metadata, grants and application callers with the source migration history first. If the current production design is intentional, preserve it and design any future change as a forward-only migration from the actual live contract.


### Existing production registry contract (read-only)

The live `public.preauth_document_registry` relation has the following verified shape:

- Required columns: `preauth_id`, `version_number`, `snapshot`, `snapshot_hash`, `document_name`, and `facility_id`; it also stores `document_format`, `status`, `created_by`, and `created_at`.
- RLS is enabled (not forced).
- Authenticated SELECT is governed by a facility-membership and `preauth.read` policy.
- INSERT/UPDATE/DELETE policies require the appropriate `preauth.write` permission and facility checks; INSERT additionally binds `created_by` to `auth.uid()` and checks the parent pre-authorization facility.
- The internal five-argument `security_internal.register_preauth_document(uuid, integer, jsonb, text, uuid)` is SECURITY DEFINER with an empty search path. Its body checks authentication, `preauth.write`, facility access, matching frozen version snapshot, and idempotent document identity before inserting.

The catalog grant inventory showed no direct INSERT, UPDATE or DELETE table grant to `authenticated`; the registered mutation path is therefore the guarded function path, not direct client table writes. The table grants inventory did show SELECT plus REFERENCES/TRIGGER/TRUNCATE for authenticated; the latter three should remain a separate ACL review item and must not be expanded.

This is evidence that production has a coherent prepared-document registry contract different from the historical nine-argument document-metadata variants. It is not evidence that all pre-authorization workflow migrations are deployed or that the prepared-only end-to-end handoff is ready.
