#!/usr/bin/env bash
# Run a revmux round in a window that the user can watch, through the revmux
# skill's overlay launcher with the environment its Rex backend needs.
#
#   watch-review.sh [--change CHANGE] LAUNCHER [launcher argument]...
#
# LAUNCHER is the path of the revmux skill's scripts/launch-revmux.sh.
# Output and exit status are the launcher's own; 3 also means that
# LAUNCHER is not an executable file.
#
# In a Claude Code background job (see background-job.sh) the launcher does
# not run. revmux then fills a session of its own in the job's agterm
# workspace, which --change names. Report and exit status stay the same: 0, 1
# and 2 are revmux's, 3 means no report from revmux, 127 no revmux. When the
# session could not be opened or did not start, stderr has a line that begins
# with "watch-review: background job without a window:".
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=plugins/opsx-flow/scripts/background-job.sh
source "$here/background-job.sh"

change=''
if [[ ${1:-} == --change ]]; then
  change=${2:-}
  shift $(($# < 2 ? $# : 2))
fi

launcher=${1:-}
if [[ ! -f $launcher || ! -x $launcher ]]; then
  echo "watch-review: not an executable launcher: ${launcher:-(none given)}" >&2
  exit 3
fi
shift

# --- A background job ---------------------------------------------------------

# What revmux's launcher forwards beside PATH. ANTHROPIC_API_KEY is left out
# as it is there.
forwarded=(HOME XDG_CONFIG_HOME XDG_DATA_HOME CLAUDE_CONFIG_DIR CODEX_HOME
  OPENCODE_CONFIG OPENCODE_CONFIG_DIR TMPDIR FORCE_PROMPT_CACHING_5M
  CLAUDE_CODE_PROMPT_CACHE_TTL CLAUDE_CODE_SUBAGENT_PROMPT_CACHE_TTL
  ENABLE_PROMPT_CACHING_1H ENABLE_PROMPT_CACHING_1H_BEDROCK)

folder='' finished='' stopped=''

runner_pid() {
  cat "$folder/pid" 2>/dev/null || true
}

# Take the runner's place, so that a program which starts late runs nothing.
# Fail when the runner was first: then a review runs.
claim_start() {
  (set -C && : >"$folder/pid") 2>/dev/null
}

finish() {
  finished=1
  exit "$1"
}

# A failure that no line below expects would leave with 1, "the review found
# something". This trap closes no session: a signal can end up here too.
leave() {
  local status=$? pid
  [[ -n $finished ]] || status=3
  if [[ -n $folder && -z $stopped ]]; then
    pid=$(runner_pid)
    # Without a status a live runner still writes into the folder.
    if [[ -f $folder/status || -z $pid ]] || ! kill -0 "$pid" 2>/dev/null; then
      rm -rf "$folder"
    fi
  fi
  exit "$status"
}

# The review outlives this script, which the Bash tool stops at its time limit.
stop() {
  stopped=1
  finish "$1"
}

ended_early() {
  echo "watch-review: the session closed before the review finished" >&2
  cat "$folder/stderr" >&2 2>/dev/null || true
  finish 3
}

no_window() {
  echo "watch-review: background job without a window: $1" >&2
  finish 3
}

# Write the script that the session runs. A file, because a command line shows
# in ps and agterm reads it with different shells.
write_runner() {
  local name value
  {
    echo '#!/bin/bash'
    printf 'folder=%q\n' "$folder"
    # agterm can run the command of a session again after a restart.
    # shellcheck disable=SC2016  # these variables are the runner's
    echo 'set -C; { echo $$ >"$folder/pid"; } 2>/dev/null || exit 0; set +C'
    for name in PATH "${forwarded[@]}"; do
      [[ -n ${!name+x} ]] || continue
      value=${!name}
      # opencode reads a relative path from the caller's directory.
      [[ $name != OPENCODE_* || -z $value || $value == /* ]] || value=$PWD/$value
      printf 'export %s=%q\n' "$name" "$value"
    done
    printf '{ cd %q &&' "$PWD"
    printf ' %q' "$@"
    # shellcheck disable=SC2016
    echo ' >"$folder/report"; } 2>"$folder/stderr"'
    # shellcheck disable=SC2016
    echo 'echo $? >"$folder/status.new" && mv "$folder/status.new" "$folder/status"'
  } >"$folder/run"
}

review_in_session() {
  local arg previous='' run='' auto_exit="--auto-exit=${REVMUX_AUTO_EXIT:-30s}"
  for arg in "$@"; do
    [[ $previous != --run ]] || run=$arg
    case $arg in
      --run=*) run=${arg#--run=} ;;
      --auto-exit | --auto-exit=*) auto_exit='' ;;
      --no-tui)
        echo "watch-review: --no-tui needs no window, run revmux directly" >&2
        finish 3
        ;;
    esac
    previous=$arg
  done
  [[ $auto_exit != --auto-exit=0 ]] || auto_exit=''

  local revmux problem
  revmux=$(command -v revmux) || {
    echo "watch-review: revmux is not on PATH" >&2
    finish 127
  }
  problem=$(agterm_problem)
  [[ -z $problem ]] || no_window "$problem"

  # The path goes into the session's command, where no shell may read more
  # than one plain word.
  local base=${TMPDIR:-/tmp}
  [[ $base != *[!A-Za-z0-9/._-]* ]] || base=/tmp
  folder=$(mktemp -d "${base%/}/opsx-review.XXXXXX") || no_window "no folder for the session's script"
  write_runner "$revmux" "$@" ${auto_exit:+"$auto_exit"} || no_window "cannot write the session's script"

  local opened window session
  if opened=$(open_workspace_session "$change" --cwd "$PWD" --name "review${run:+ $run}" \
    --command "/bin/bash $folder/run"); then
    read -r window session <<<"$opened"
    echo "watch-review: the review runs in agterm://session/$session" >&2
  elif claim_start; then
    remove_empty_workspace "$change" || true
    no_window "agterm opened no session"
  else
    # agterm answered too late. A second review must not start beside this one.
    echo "watch-review: the review runs in agterm, in $(workspace_name "$change")" >&2
  fi

  local pid='' deadline=$((SECONDS + ${OPSX_FLOW_START_TIMEOUT:-30}))
  while [[ ! -f $folder/status ]]; do
    if [[ -z $pid ]]; then
      pid=$(runner_pid)
      if [[ -z $pid ]] && ((SECONDS >= deadline)) && claim_start; then
        agterm_call session close --target "$session" --window "$window" >/dev/null 2>&1 || true
        remove_empty_workspace "$change" || true
        no_window "the session did not start its program"
      fi
      # The runner took the file and ended before it wrote its PID.
      [[ -n $pid ]] || ((SECONDS < deadline + 5)) || ended_early
    elif ! kill -0 "$pid" 2>/dev/null; then
      # It can have ended between the two tests.
      [[ ! -f $folder/status ]] || break
      ended_early
    fi
    # A signal to the process group ends this sleep too.
    sleep 0.2 || true
  done

  local status
  status=$(cat "$folder/status")
  if [[ -s $folder/report ]]; then
    cat "$folder/report"
    finish "$status"
  fi
  echo "watch-review: revmux exited $status without a report" >&2
  cat "$folder/stderr" >&2 2>/dev/null || true
  [[ $status != [01] ]] || status=3
  finish "$status"
}

if in_background_job; then
  trap leave EXIT
  trap 'stop 129' HUP
  trap 'stop 130' INT
  trap 'stop 143' TERM
  review_in_session "$@"
fi

# --- Any other session --------------------------------------------------------

# TERM_PROGRAM can be missing in an agent's shell. Another value means a
# terminal that runs inside a Rex block, and that one shows the review.
if [[ -n ${REX_BLOCK:-} && ${TERM_PROGRAM:-rex} == rex ]]; then
  export TERM_PROGRAM=rex
  # Rex stopped setting REX_SESSION, which revmux 0.6.2 still requires.
  # Rex takes a block ID wherever it takes a session.
  export REX_SESSION=${REX_SESSION:-$REX_BLOCK}
  if ! command -v rex >/dev/null 2>&1 && [[ -n ${REX_BIN_DIR:-} ]]; then
    export PATH="$PATH:$REX_BIN_DIR"
  fi
fi

exec "$launcher" "$@"
