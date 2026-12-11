#!/usr/bin/env bash
set -euo pipefail

if ! command -v supabase >/dev/null 2>&1 || ! command -v psql >/dev/null 2>&1; then
  echo "Supabase CLI and psql are required for the department-permission concurrency test." >&2
  exit 1
fi

status_output="$(supabase status -o env)"
db_url="$(printf '%s\n' "$status_output" | sed -n 's/^DB_URL="\(.*\)"$/\1/p')"
if [[ -z "$db_url" ]]; then
  echo "Unable to resolve the disposable local Supabase DB_URL." >&2
  exit 1
fi

race_dir="$(mktemp -d)"
trap 'rm -rf "$race_dir"' EXIT
start_ms="$(date +%s%3N)"

# Two independent PostgreSQL sessions overlap deliberately. Each holds the
# same transaction-scoped mutex for two seconds. Without serialization their
# combined duration is approximately two seconds; with it, approximately four.
(
  psql "$db_url" --no-psqlrc --set ON_ERROR_STOP=1 --quiet --command \
    "BEGIN; SELECT security_internal.lock_department_permission_lifecycle(); SELECT pg_sleep(2); COMMIT;" \
    >"$race_dir/first" 2>&1
) &
first_pid=$!
(
  psql "$db_url" --no-psqlrc --set ON_ERROR_STOP=1 --quiet --command \
    "BEGIN; SELECT security_internal.lock_department_permission_lifecycle(); SELECT pg_sleep(2); COMMIT;" \
    >"$race_dir/second" 2>&1
) &
second_pid=$!

wait "$first_pid" || { cat "$race_dir/first" >&2; exit 1; }
wait "$second_pid" || { cat "$race_dir/second" >&2; exit 1; }
elapsed_ms="$(( $(date +%s%3N) - start_ms ))"

if (( elapsed_ms < 3500 )); then
  echo "Expected the two independent lifecycle transactions to serialize; elapsed ${elapsed_ms}ms." >&2
  cat "$race_dir/first" "$race_dir/second" >&2
  exit 1
fi

echo "Department permission lifecycle mutex serialized two independent PostgreSQL sessions in ${elapsed_ms}ms."
