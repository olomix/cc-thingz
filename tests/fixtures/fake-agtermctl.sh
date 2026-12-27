#!/usr/bin/env bash
# Fake agtermctl for the opsx-flow tests. State lives in FAKE_AGTERM_DIR:
#   tree.json       array of session nodes, each with its window and workspace
#   workspaces.json array of {id, name, window}
#   windows.json    array of {id, open, remote?}; one open WINDOW when absent
#   calls   one line per invocation, with the sender's identity for msg send
#   count   the number in the last session's ID; IDs never repeat
#   front      id of the frontmost window, WINDOW when absent
#   text-left, text-right  what `session text` prints for a pane
#   busy       when present, `session text` prints something new each time
#   pid-ID, tty-ID  the process group and the output of a --command session
#   split-ID   when present, session ID outlives its command
# FAKE_AGTERM_DEAD_PANE names a pane whose program never starts.
# FAKE_AGTERM_FAIL_RESTART names a pane whose restart command fails.
# FAKE_AGTERM_DOWN: no answer. FAKE_AGTERM_HANG: "all" or "tree" never returns.
# FAKE_AGTERM_REFUSE: `session new` fails. FAKE_AGTERM_ASLEEP: a new session
# never runs its command, as with a sleeping display. FAKE_AGTERM_LATE: the
# session opens and runs, but the answer does not arrive. FAKE_AGTERM_STALL:
# the same, and the command runs only when the next `tree` is asked; with
# "start" the answer does arrive, and closing the session fails.
# shellcheck disable=SC2016  # the $names in single quotes are jq variables
set -euo pipefail

dir=${FAKE_AGTERM_DIR:?}
tree="$dir/tree.json"
spaces="$dir/workspaces.json"
[[ -f $tree ]] || echo '[]' >"$tree"
[[ -f $spaces ]] || echo '[]' >"$spaces"

lock() {
  until mkdir "$dir/lock" 2>/dev/null; do sleep 0.01; done
}

change_file() {
  local file=$1
  shift
  lock
  jq "$@" "$file" >"$file.new" && mv "$file.new" "$file"
  rmdir "$dir/lock"
}

update() {
  change_file "$tree" "$@"
}

# The program of a --command session, as the leader of its own process group.
if [[ ${1:-} == __run ]]; then
  id=$2
  echo $$ >"$dir/pid-$id"
  # The app does not pass on the environment of whoever asked for a session.
  env -i HOME=/gui-home PATH=/usr/bin:/bin CLAUDE_CONFIG_DIR=/gui-config \
    /bin/bash -c "exec $3" </dev/null >"$dir/tty-$id" 2>&1 || true
  [[ -e $dir/split-$id ]] || update --arg id "$id" 'map(select(.id != $id))'
  exit
fi

identity=''
[[ ${1:-} != msg ]] || identity=" [from ${AGTERM_SESSION_ID-unset}:${AGTERM_PANE_ID-unset}]"
printf '%s%s\n' "$*" "$identity" >>"$dir/calls"

[[ -z ${FAKE_AGTERM_DOWN:-} ]] || {
  echo "fake-agtermctl: cannot connect" >&2
  exit 1
}
if [[ ${FAKE_AGTERM_HANG:-} == all || ${FAKE_AGTERM_HANG:-} == "${1:-}" ]]; then
  exec sleep 60
fi

# start_program ID COMMAND : run it as the session's program.
start_program() {
  perl -e 'use POSIX; fork and exit; POSIX::setsid(); exec @ARGV' \
    "${BASH_SOURCE[0]}" __run "$1" "$2" </dev/null >/dev/null 2>&1
}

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

front=$(cat "$dir/front" 2>/dev/null || echo WINDOW)
windows=$(cat "$dir/windows.json" 2>/dev/null || echo '[{"id": "WINDOW", "open": true}]')

# Like agtermctl, a command without --window reads the frontmost window, and
# a session in another window does not exist for it.
window=$(opt window "$@")
[[ -n $window && $window != active ]] || window=$front
target=$(opt target "$@")
if [[ -n $target && ${1:-} == session && ${2:-} != new ]]; then
  jq -e --arg id "$target" --arg w "$window" 'any(.[]; .id == $id and .window == $w)' \
    "$tree" >/dev/null || {
    echo "fake-agtermctl: no session $target in window $window" >&2
    exit 1
  }
fi

case "${1:-} ${2:-}" in
  "window list")
    jq -c --arg f "$front" '{ok: true, result: {windows: map(. + {active: (.id == $f)})}}' <<<"$windows"
    ;;
  "tree --json")
    if [[ -e $dir/pending ]]; then
      read -r id command <"$dir/pending"
      rm "$dir/pending"
      start_program "$id" "$command"
      sleep 0.5
    fi
    jq --arg w "$window" --slurpfile spaces "$spaces" '
      map(select(.window == $w)) as $sessions |
      {ok: true, result: {tree: {workspaces: (
        [{id: "HOME", name: "home", sessions: ($sessions | map(select(.workspace == null)))}] +
        ($spaces[0] | map(select(.window == $w) | . as $s |
          {id, name, sessions: ($sessions | map(select(.workspace == $s.id)))})))}}}' "$tree"
    ;;
  "session new")
    if jq -e --arg w "$window" 'any(.[]; .id == $w and .remote != null)' <<<"$windows" >/dev/null; then
      echo "fake-agtermctl: a session on a remote host" >&2
      exit 1
    fi
    space=$(opt workspace "$@")
    name=$(opt workspace-name "$@")
    if [[ -n $name ]]; then
      space=$(jq -r --arg n "$name" --arg w "$window" \
        '[.[] | select(.name == $n and .window == $w)][0].id // empty' "$spaces")
      if [[ -z $space ]]; then
        space=SPACE-$(($(jq length "$spaces") + 1))-$RANDOM
        change_file "$spaces" --arg id "$space" --arg n "$name" --arg w "$window" \
          '. + [{id: $id, name: $n, window: $w}]'
      fi
    fi
    [[ -z ${FAKE_AGTERM_REFUSE:-} ]] || {
      echo "fake-agtermctl: refused" >&2
      exit 1
    }
    count=$(($(cat "$dir/count" 2>/dev/null || echo 1) + 1))
    echo "$count" >"$dir/count"
    id=NEW-$count
    update --arg id "$id" --arg cwd "$(opt cwd "$@")" --arg w "$window" --arg space "$space" \
      '. + [{id: $id, window: $w, workspace: (if $space == "" then null else $space end),
        cwd: $cwd, foreground: null, splitForeground: null, surfaces: []}]'
    command=$(opt command "$@")
    if [[ -n ${FAKE_AGTERM_STALL:-} ]]; then
      echo "$id $command" >"$dir/pending"
      [[ $FAKE_AGTERM_STALL == start ]] || exit 1
    elif [[ -n $command && -z ${FAKE_AGTERM_ASLEEP:-} ]]; then
      start_program "$id" "$command"
    fi
    if [[ -n ${FAKE_AGTERM_LATE:-} ]]; then
      until [[ -e $dir/pid-$id ]]; do sleep 0.05; done
      sleep 0.5
      exit 1
    fi
    jq -cn --arg id "$id" '{ok: true, result: {id: $id}}'
    ;;
  "session split")
    update --arg id "$target" 'map(if .id == $id then .surfaces = [
      {kind: "left", paneID: (.id + "-L")}, {kind: "right", paneID: (.id + "-R")}] else . end)'
    ;;
  "session restart")
    pane=$(opt pane-id "$@")
    [[ ${FAKE_AGTERM_FAIL_RESTART:-} != "$pane" ]] || exit 1
    if [[ ${FAKE_AGTERM_DEAD_PANE:-} != "$pane" ]]; then
      key=foreground prog=claude
      [[ $pane == *-R ]] && key=splitForeground prog=codex
      update --arg id "$target" --arg key "$key" --arg prog "$prog" \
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
    [[ ${FAKE_AGTERM_STALL:-} != start ]] || exit 1
    [[ ! -e $dir/pid-$target ]] || kill -HUP -- "-$(cat "$dir/pid-$target")" 2>/dev/null || true
    update --arg id "$target" 'map(select(.id != $id))'
    ;;
  "workspace delete")
    # Like the app, it takes the sessions along without a question.
    update --arg id "$target" 'map(select(.workspace != $id))'
    change_file "$spaces" --arg id "$target" 'map(select(.id != $id))'
    ;;
  "msg send") ;;
  *)
    echo "fake-agtermctl: unexpected: $*" >&2
    exit 64
    ;;
esac
