#!/usr/bin/env bash
# The cache of the shop commands: one file per key, with counters for hits
# and misses. Source it.

SHOP_CACHE_DIR=${SHOP_CACHE_DIR:-.cache}

# cache_count <hits|misses> : add one to a counter.
cache_count() {
  local file="$SHOP_CACHE_DIR/stats.$1" n=0
  mkdir -p "$SHOP_CACHE_DIR"
  [[ ! -f $file ]] || n=$(cat "$file")
  echo $((n + 1)) >"$file"
}

# cache_get <key> : print the cached value and return 0, or return 1.
cache_get() {
  local file="$SHOP_CACHE_DIR/value.$1"
  if [[ -f $file ]]; then
    cache_count hits
    cat "$file"
    return 0
  fi
  cache_count misses
  return 1
}

# cache_put <key> <value> : keep a value.
cache_put() {
  mkdir -p "$SHOP_CACHE_DIR"
  printf '%s\n' "$2" >"$SHOP_CACHE_DIR/value.$1"
}

# cache_stats : print "hits N misses M".
cache_stats() {
  local hits=0 misses=0
  [[ ! -f $SHOP_CACHE_DIR/stats.hits ]] || hits=$(cat "$SHOP_CACHE_DIR/stats.hits")
  [[ ! -f $SHOP_CACHE_DIR/stats.misses ]] || misses=$(cat "$SHOP_CACHE_DIR/stats.misses")
  printf 'hits %s misses %s\n' "$hits" "$misses"
}
