#!/usr/bin/env bash
# Tests for the shop commands. Pure bash, no framework.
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

check "a price" "1.20 EUR" "$("$ROOT/bin/price.sh" apple)"
check "a price from the cache" "1.20 EUR" "$("$ROOT/bin/price.sh" apple)"
check "the cache counted one miss and one hit" "hits 1 misses 1" "$("$ROOT/bin/price.sh" --stats)"

# shellcheck source=/dev/null
. "$ROOT/lib/format.sh"
check "money with cents" "0.05 EUR" "$(format_money 5)"

# shellcheck source=/dev/null
. "$ROOT/lib/data.sh"
check "the header is not a row" "" "$(data_lookup "$ROOT/data/prices.txt" 2026-12-01 || true)"
