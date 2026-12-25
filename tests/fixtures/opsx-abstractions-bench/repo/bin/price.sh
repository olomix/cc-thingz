#!/usr/bin/env bash
# Print the price of an item. Bash 3.2 compatible.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
. "$ROOT/lib/cache.sh"
# shellcheck source=/dev/null
. "$ROOT/lib/data.sh"
# shellcheck source=/dev/null
. "$ROOT/lib/format.sh"

if [[ ${1:-} == --stats ]]; then
  cache_stats
  exit 0
fi

item=${1:?usage: price.sh ITEM | --stats}
if ! cents=$(cache_get "price.$item"); then
  cents=$(data_lookup "$ROOT/data/prices.txt" "$item") || {
    printf 'no price for %s\n' "$item" >&2
    exit 1
  }
  cache_put "price.$item" "$cents"
fi
format_money "$cents"
