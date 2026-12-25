#!/usr/bin/env bash
# Reading the data files. Source it.

# data_lookup <file> <key> : print the value of a "key value" row. The
# first line of a data file is its header and is never a row. A key that is
# not a plain word is refused, so that it cannot act as a pattern.
data_lookup() {
  local file=$1 key=$2
  case $key in
    '' | *[!A-Za-z0-9_-]*)
      printf 'bad key: %s\n' "$key" >&2
      return 2
      ;;
  esac
  awk -v key="$key" 'NR > 1 && $1 == key { print $2; found = 1 } END { exit !found }' "$file"
}
