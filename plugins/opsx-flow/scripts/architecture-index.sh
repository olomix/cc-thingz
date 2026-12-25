#!/usr/bin/env bash
# The model-free part of the architecture-index skill.
#
#   architecture-index.sh [-C DIR] entries
#   architecture-index.sh [-C DIR] check
#   architecture-index.sh [-C DIR] pointers [--write [FILE...]]
#   architecture-index.sh header
#
# DIR is the repository root; the default is the current folder.
# check exits 0 when the index is current, 1 on differences, 2 when the
# project has no index. entries prints "name<TAB>path" lines (an empty path:
# no usable location) and exits 0 with an index and 2 without one; the
# opsx-flow skill reads it too, to match entries with the paths of a change.
# Bash 3.2 compatible.
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INDEX=docs/architecture.md
POINTER_HEADING='## Shared abstractions'

die() {
  printf '%s\n' "$*" >&2
  exit 64
}

# index_rows : one line per entry and path of the "## Index" section:
# "<name>\t<state>\t<path>", state being path, no-path (a Location line
# without a code span) or no-location. Exit 2 without the file or section.
index_rows() {
  if [[ ! -f $ROOT/$INDEX ]]; then
    printf 'no index: %s does not exist\n' "$INDEX" >&2
    return 2
  fi
  # A file can have CRLF line endings: a carriage return is not text.
  if ! grep -qx '## Index' < <(tr -d '\r' <"$ROOT/$INDEX"); then
    printf 'no index: %s has no "## Index" section\n' "$INDEX" >&2
    return 2
  fi
  awk '
    function flush() {
      if (name != "" && !located) printf "%s\tno-location\t\n", name
    }
    { sub(/\r$/, "") }
    $0 == "## Index" { on = 1; next }
    on && /^## / { flush(); name = ""; on = 0 }
    !on { next }
    /^### / { flush(); name = substr($0, 5); located = 0; next }
    name != "" && /^- Location:/ {
      located = 1
      line = $0
      found = 0
      while (match(line, /`[^`]+`/)) {
        printf "%s\tpath\t%s\n", name, substr(line, RSTART + 1, RLENGTH - 2)
        line = substr(line, RSTART + RLENGTH)
        found = 1
      }
      if (!found) printf "%s\tno-path\t\n", name
    }
    END { if (on) flush() }
  ' "$ROOT/$INDEX"
}

entries() {
  local rows
  rows="$(index_rows)" || return $?
  [[ -z $rows ]] || printf '%s\n' "$rows" | awk -F '\t' '{ printf "%s\t%s\n", $1, $3 }'
}

check() {
  local rows name state path differences=0
  rows="$(index_rows)" || return $?
  while IFS=$'\t' read -r name state path; do
    [[ -n $name ]] || continue
    case $state in
      no-location)
        printf 'no location: %s\n' "$name"
        differences=1
        ;;
      no-path)
        printf 'no path: %s\n' "$name"
        differences=1
        ;;
      path)
        if [[ ! -e $ROOT/$path ]]; then
          printf 'missing: %s: %s\n' "$name" "$path"
          differences=1
        fi
        ;;
    esac
  done <<<"$rows"
  [[ $differences -eq 0 ]] || return 1
  printf 'current: every location of the index exists (%s entries)\n' \
    "$(printf '%s\n' "$rows" | awk -F '\t' 'NF && !seen[$1]++ { n++ } END { print n + 0 }')"
}

# resolve <path> : the real file a path leads to through symbolic links,
# or nothing when a link is broken.
resolve() {
  local path=$1 target dir
  # False for a dangling link and for a cycle, which would never end below.
  [[ -e $path ]] || return 0
  while [[ -L $path ]]; do
    target="$(readlink "$path")"
    case $target in
      /*) path=$target ;;
      *) path="$(dirname "$path")/$target" ;;
    esac
  done
  # -P: ".." must apply to the physical folder, as the file tests do.
  dir="$(cd -P "$(dirname "$path")" 2>/dev/null && pwd -P)" || return 0
  [[ -e $dir/$(basename "$path") ]] || return 0
  printf '%s/%s\n' "$dir" "$(basename "$path")"
}

# pointer_state <file> : pointer (the shipped heading with the path under
# it), mention (the path elsewhere) or none.
pointer_state() {
  if awk -v heading="$POINTER_HEADING" -v needle="$INDEX" '
      { sub(/\r$/, "") }
      $0 == heading { on = 1; next }
      on && /^#/ { on = 0 }
      on && index($0, needle) { found = 1 }
      END { exit !found }' "$1"; then
    echo pointer
  elif grep -qF "$INDEX" "$1"; then
    echo mention
  else
    echo none
  fi
}

# instruction_file <name> : "<name>\t<kind>\t<real path>", kind being
# absent, broken, outside or one of the pointer states.
instruction_file() {
  local name=$1 real
  if [[ ! -e $ROOT/$name && ! -L $ROOT/$name ]]; then
    printf '%s\tabsent\t\n' "$name"
    return
  fi
  real="$(resolve "$ROOT/$name")"
  if [[ -z $real ]]; then
    printf '%s\tbroken\t%s\n' "$name" "$(readlink "$ROOT/$name")"
    return
  fi
  case $real in
    "$REAL_ROOT"/*) printf '%s\t%s\t%s\n' "$name" "$(pointer_state "$real")" "$real" ;;
    *) printf '%s\toutside\t%s\n' "$name" "$real" ;;
  esac
}

pointers() {
  local name kind real write=0 named="" config="$ROOT/openspec/config.yaml"
  if [[ ${1:-} == --write ]]; then
    write=1
    shift
    named=" $* "
    # Without an index there is nothing to point at.
    index_rows >/dev/null || return 2
  fi
  # The state is read again for each name, so a second name of a file that
  # just got the pointer finds it there and writes nothing.
  for name in CLAUDE.md AGENTS.md; do
    IFS=$'\t' read -r name kind real < <(instruction_file "$name")
    case $kind in
      absent) printf '%s: absent\n' "$name" ;;
      broken) printf '%s: broken link to %s\n' "$name" "$real" ;;
      outside) printf '%s: link out of the repository, to %s\n' "$name" "$real" ;;
      *)
        if [[ $write -eq 1 ]] &&
          { [[ $kind == none ]] || [[ $kind == mention && $named == *" $name "* ]]; }; then
          { printf '\n'; cat "$PLUGIN_DIR/assets/pointer.md"; } >>"$real"
          kind=pointer
          printf '%s: wrote the pointer into %s\n' "$name" "${real#"$REAL_ROOT"/}"
        else
          printf '%s: %s, in %s\n' "$name" "$(state_words "$kind")" "${real#"$REAL_ROOT"/}"
          if [[ $kind == mention ]]; then
            grep -nF "$INDEX" "$real" | sed 's/^/  /'
          fi
        fi
        ;;
    esac
  done
  if [[ ! -f $config ]]; then
    printf 'openspec/config.yaml: absent\n'
  elif grep -qF "$INDEX" "$config"; then
    printf 'openspec/config.yaml: mentions the path; check that it is in the active context\n'
    grep -nF "$INDEX" "$config" | sed 's/^/  /'
  else
    printf 'openspec/config.yaml: does not mention the path\n'
  fi
}

state_words() {
  case $1 in
    pointer) echo 'holds the pointer' ;;
    mention) echo 'names the path only' ;;
    *) echo 'names nothing' ;;
  esac
}

ROOT=.
if [[ ${1:-} == -C ]]; then
  [[ $# -ge 2 ]] || die "usage: architecture-index.sh [-C DIR] entries|check|pointers [--write [FILE...]]|header"
  ROOT=$2
  shift 2
fi
[[ -d $ROOT ]] || die "no such folder: $ROOT"
REAL_ROOT="$(cd -P "$ROOT" && pwd -P)"

case ${1:-} in
  entries) entries ;;
  check) check ;;
  pointers)
    shift
    pointers "$@"
    ;;
  header) cat "$PLUGIN_DIR/assets/header.md" ;;
  *) die "usage: architecture-index.sh [-C DIR] entries|check|pointers [--write [FILE...]]|header" ;;
esac
