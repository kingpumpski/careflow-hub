# Facility RLS migration provenance investigation — 2026-12-02

**Production ledger row:** `20260921160938` / `fix_facility_policy_recursion_runtime`  
**Production statement SHA-256:** `ed89596452e54c10e0a3e05e510f7609b040eabfeb8d663b229fdc76d54e269d`  
**Token fingerprint:** `667d64dd81b82294ac03583687b9bfb924de4ba80e15bceca0707a8b42f880a9`  
**Token count:** 145

## New Git-history evidence

The ledger export's stored statement contains two policy replacements:
- `public.facilities.facilities_select_member`
- `public.facility_memberships.facility_memberships_select_member`

Both policy expressions use `public.user_has_facility_access(...)` and allow the `superuser` / `admin` roles through `public.user_roles`.

The two previously identified token-equivalent source candidates have now been checked against Git history:

| Candidate | First/current source commit | Commit time (UTC) | Commit message |
|---|---|---|---|
| `20260910113000_system_admin_facility_select.sql` | `4d0bc4c6ebd280a004ced0969352f09c840ee5ae` | 2026-09-10 11:56:08 | `fix: grant system administrators global facility visibility` |
| `20260921161000_fix_facility_rls_runtime_recursion.sql` | `09d541a33c0b38f2c77dbff1f42b9263d2efd7f6` | 2026-09-21 16:10:19 | `fix: correct facility RLS recursion` |

The second candidate's filename and commit message align more closely with the production ledger name `fix_facility_policy_recursion_runtime`. Its commit was recorded 41 seconds after the production ledger version timestamp (16:09:38 UTC). Its migration comments also describe a runtime correction for facility tenancy RLS recursion observed in deployed databases.

The production statement and both source candidates have the same token fingerprint and token count. Their comments and formatting differ, so this is not byte-level provenance. The first candidate predates the ledger timestamp by eleven days; the second is temporally and semantically the stronger candidate.

## Classification and release decision

**Classification: preferred candidate, not confirmed deployment provenance.**

The temporal proximity, filename, commit message, and runtime-correction comments make `20260921161000_fix_facility_rls_runtime_recursion.sql` the strongest current explanation for this ledger row. They do not prove that this exact source file was the SQL deployed to production. The production version timestamp precedes the source commit timestamp, and no deployment artifact or immutable deployment log tying this commit/blob to the ledger row has been produced in this investigation.

Do not change the audit's original `ambiguous` classification to `confirmed`. Do not edit the production migration ledger, replay either candidate, rename historical migration files, or use this inference as permission for production DDL.

## Next evidence needed

1. Recover the deployment artifact or release record for the 2026-09-21 production database change.
2. If unavailable, retain this as a documented preferred candidate with unresolved deployment provenance.
3. Compare the live `pg_policies` definitions and relevant function definitions with both candidate effects as catalog corroboration only; catalog state cannot independently prove which migration created it.
4. Keep the overall production migration release gate blocked until the full ledger crosswalk and restored-production-copy rehearsal are complete.

## Sources

- Production ledger export: version `20260921160938`, name `fix_facility_policy_recursion_runtime`, statement hash above.
- Candidate A Git commit: `4d0bc4c6ebd280a004ced0969352f09c840ee5ae`.
- Candidate B Git commit: `09d541a33c0b38f2c77dbff1f42b9263d2efd7f6`.
- Exact-byte and token-candidate migration audit captured 2026-12-02.
