#!/usr/bin/env bash
# Fake agtermctl for the opsx-flow tests. State lives in FAKE_AGTERM_DIR:
#   tree.json  array of session nodes      calls   one line per invocation
#   front      id of the frontmost window, WINDOW when absent
#   text-left, text-right  what `session text` prints for a pane
#   busy       when present, `session text` prints something new each time
# FAKE_AGTERM_DEAD_PANE names a pane whose program never starts.
# FAKE_AGTERM_FAIL_RESTART names a pane whose restart command fails.
# shellcheck disable=SC2016  # the $names in single quotes are jq variables
set -euo pipefail

dir=${FAKE_AGTERM_DIR:?}
tree="$dir/tree.json"
[[ -f $tree ]] || echo '[]' >"$tree"
printf '%s\n' "$*" >>"$dir/calls"

# opt NAME ARGS... : print the value that follows --NAME.
opt() {
  local name=$1
  shift
  while (($#)); do
    if [[ $1 == "--$name" ]]; then
      echo "${2:-}"
      return
    fi
    shift
  done
}

update() {
  jq "$@" "$tree" >"$tree.new"
  mv "$tree.new" "$tree"
}

# Like agtermctl, a command without --window reads the frontmost window, and
# a session in another window does not exist for it.
window=$(opt window "$@")
[[ -n $window && $window != active ]] || window=$(cat "$dir/front" 2>/dev/null || echo WINDOW)
target=$(opt target "$@")
if [[ -n $target && ${1:-} == session && ${2:-} != new ]]; then
  jq -e --arg id "$target" --arg w "$window" 'any(.[]; .id == $id and .window == $w)' \
    "$tree" >/dev/null || {
    echo "fake-agtermctl: no session $target in window $window" >&2
    exit 1
  }
fi

case "${1:-} ${2:-}" in
  "tree --json")
    jq --arg w "$window" '{sessions: map(select(.window == $w))}' "$tree"
    ;;
  "session new")
    id=NEW-$(($(jq length "$tree") + 1))
    update --arg id "$id" --arg cwd "$(opt cwd "$@")" --arg w "$window" \
      '. + [{id: $id, window: $w, cwd: $cwd, foreground: null, splitForeground: null, surfaces: []}]'
    jq -cn --arg id "$id" '{ok: true, result: {id: $id}}'
    ;;
  "session split")
    update --arg id "$(opt target "$@")" 'map(if .id == $id then .surfaces = [
      {kind: "left", paneID: (.id + "-L")}, {kind: "right", paneID: (.id + "-R")}] else . end)'
    ;;
  "session restart")
    pane=$(opt pane-id "$@")
    [[ ${FAKE_AGTERM_FAIL_RESTART:-} != "$pane" ]] || exit 1
    if [[ ${FAKE_AGTERM_DEAD_PANE:-} != "$pane" ]]; then
      key=foreground prog=claude
      [[ $pane == *-R ]] && key=splitForeground prog=codex
      update --arg id "$(opt target "$@")" --arg key "$key" --arg prog "$prog" \
        'map(if .id == $id then .[$key] = [$prog] else . end)'
    fi
    ;;
  "session text")
    if [[ -e $dir/busy ]]; then
      echo "$RANDOM $RANDOM"
    else
      cat "$dir/text-$(opt pane "$@")" 2>/dev/null || true
    fi
    ;;
  "session close")
    update --arg id "$(opt target "$@")" 'map(select(.id != $id))'
    ;;
  "msg send") ;;
  *)
    echo "fake-agtermctl: unexpected: $*" >&2
    exit 64
    ;;
esac
