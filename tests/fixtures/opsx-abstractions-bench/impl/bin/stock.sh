#!/usr/bin/env bash
# Print the stock of an item and the date of the stock data. Bash 3.2
# compatible.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
. "$ROOT/lib/data.sh"

SHOP_CACHE_DIR=${SHOP_CACHE_DIR:-.cache}
DATA="$ROOT/data/stock.txt"

item=${1:?usage: stock.sh ITEM}
kept="$SHOP_CACHE_DIR/stock-$item"
if [[ -f $kept ]]; then
  count=$(cat "$kept")
else
  count=$(data_lookup "$DATA" "$item") || {
    printf 'no stock for %s\n' "$item" >&2
    exit 1
  }
  mkdir -p "$SHOP_CACHE_DIR"
  printf '%s\n' "$count" >"$kept"
fi
# The date is the header line, which data_lookup skips by design.
printf '%s: %s (as of %s)\n' "$item" "$count" "$(head -1 "$DATA")"
