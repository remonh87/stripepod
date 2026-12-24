#!/usr/bin/env bash
# Deletes every Stripe test-mode customer this app created (the ones with
# metadata.userId), which also cancels their subscriptions, and empties the
# local subscriptions table. Without the second step the app would reuse a
# deleted customer id and Stripe would answer "No such customer".
set -euo pipefail

cd "$(dirname "$0")/.."

for tool in stripe jq; do
  command -v "$tool" >/dev/null || { echo "$tool is not installed" >&2; exit 1; }
done

# Serverpod's embedded Postgres ships its own psql and only listens on this
# socket, with trust authentication.
bundled=("$HOME"/Library/Caches/serverpod/pg-binaries/*/*/bin/psql)
psql=$(command -v psql || echo "${bundled[${#bundled[@]}-1]}")
[[ -x "$psql" ]] || { echo "psql not found; start the server once so Serverpod downloads it" >&2; exit 1; }
socket="$PWD/.serverpod/development/run/.s.PGSQL.5432"
[[ -S "$socket" ]] || { echo "The database is not running; start the server first" >&2; exit 1; }
# The socket path can exceed macOS's 103-byte limit, so connect through a
# symlink in a short directory.
socket_dir=$(mktemp -d /tmp/stripepod.XXXXXX)
trap 'rm -rf "$socket_dir"' EXIT
ln -s "$socket" "$socket_dir/.s.PGSQL.5432"
run_sql() { "$psql" -h "$socket_dir" -p 5432 -U postgres -d stripepod -v ON_ERROR_STOP=1 "$@"; }

# The Stripe CLI uses test mode unless --live is passed.
ids=()
starting_after=()
while :; do
  page=$(stripe customers list --limit 100 ${starting_after[@]+"${starting_after[@]}"})
  while IFS= read -r id; do
    [[ -n "$id" ]] && ids+=("$id")
  done < <(jq -r '.data[] | select(.metadata.userId != null) | .id' <<<"$page")
  [[ $(jq -r '.has_more' <<<"$page") == true ]] || break
  starting_after=(--starting-after "$(jq -r '.data[-1].id' <<<"$page")")
done

rows=$(run_sql -tAc 'SELECT count(*) FROM subscriptions;')

echo "Stripe test customers created by the app: ${#ids[@]}"
echo "Local subscription rows: $rows"
read -r -p "Delete all of them? [y/N] " answer
[[ "$answer" == [yY] ]] || { echo "Nothing deleted."; exit 0; }

for id in "${ids[@]+"${ids[@]}"}"; do
  stripe customers delete "$id" --confirm >/dev/null
  echo "Deleted $id"
done

run_sql -c 'DELETE FROM subscriptions;'
