# Core operational facility-isolation release gate

**Diagnostic:** `supabase/diagnostics/core-operational-facility-rls-release-check.sql`

This is a read-only catalog diagnostic for the eight operational tables that must be facility-owned:

- `insurance_companies`
- `client_companies`
- `doctors`
- `procedures`
- `patients`
- `claims`
- `payments`
- `withholding_tax`

It checks that each relation exists, has a `facility_id` column, has RLS enabled, and has exactly four authenticated permissive policies for SELECT, INSERT, UPDATE and DELETE. It also checks facility membership in each applicable `USING` and `WITH CHECK` predicate, the expected workflow permission, and superuser/admin-only deletion. It separately blocks permissive policies granted to `PUBLIC`, policies granted to `anon`, and anonymous SELECT table grants.

## Interpretation

- `PASS` means the catalog shape matches the source policy contract.
- `BLOCKED_MISSING_FACILITY_COLUMN` or `BLOCKED_MISSING_TABLE` means the relevant schema release is absent.
- `BLOCKED_PUBLIC_POLICY` means a permissive `TO PUBLIC` policy applies to authenticated users too and can bypass the four scoped policies.
- `BLOCKED_ANON_ACCESS` means an anonymous policy or anonymous SELECT table grant remains.
- `BLOCKED_POLICY_COUNT` means an unexpected authenticated permissive policy may remain. PostgreSQL OR-combines permissive policies, so extra policies can defeat a correct facility-scoped policy.
- `BLOCKED_POLICY_CONTRACT` identifies the exact missing or incompatible policy predicates.

A catalog PASS is not multi-tenant behavioral acceptance. Before production activation, run the disposable two-facility acceptance tests, prove cross-facility reads and writes are denied, and reconcile all legacy rows. The existing core backfill diagnostic remains the authority for row counts and lineage candidates.

## Legacy-data safety

The source policy intentionally fails closed for rows whose `facility_id` is NULL. Do not infer ownership from email domains, names, timestamps, creator IDs, or an insurer relationship alone. Candidate lineage must be reviewed by the data owner and approved in a mapping register before any backfill.

This diagnostic performs SELECT/catalog reads only. It does not create facilities, memberships, assign rows, modify RLS, grant privileges, or change production data.
