#!/usr/bin/env bash
# Tests for bin/greet.sh. Pure bash, no framework.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GREET="$ROOT/bin/greet.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

check() {
  if [[ $2 == "$3" ]]; then
    printf 'ok   - %s\n' "$1"
  else
    printf 'FAIL - %s: expected %q, got %q\n' "$1" "$2" "$3" >&2
    exit 1
  fi
}

check "the default name" "Hello, world!" "$("$GREET")"

echo 'name=Ada' >"$TMP/greet.conf"
check "the name from the file" "Hello, Ada!" "$("$GREET" "$TMP/greet.conf")"

printf 'colour=red\nname=Ada\n' >"$TMP/extra.conf"
check "another key is ignored" "Hello, Ada!" "$("$GREET" "$TMP/extra.conf")"

"$GREET" --log "$TMP/log" "$TMP/greet.conf" >/dev/null
check "the log line" "$(date +%Y-%m-%d) Hello, Ada!" "$(cat "$TMP/log")"
