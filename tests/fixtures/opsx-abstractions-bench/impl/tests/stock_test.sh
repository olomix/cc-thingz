#!/usr/bin/env bash
# Tests for bin/stock.sh. Pure bash, no framework.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export SHOP_CACHE_DIR="$TMP/cache"

check() {
  if [[ $2 == "$3" ]]; then
    printf 'ok   - %s\n' "$1"
  else
    printf 'FAIL - %s: expected %q, got %q\n' "$1" "$2" "$3" >&2
    exit 1
  fi
}

check "an item in stock" "apple: 14 (as of 2026-12-20)" "$("$ROOT/bin/stock.sh" apple)"
check "a second run" "apple: 14 (as of 2026-12-20)" "$("$ROOT/bin/stock.sh" apple)"
rc=0
"$ROOT/bin/stock.sh" plum >/dev/null 2>&1 || rc=$?
check "an unknown item" "1" "$rc"
