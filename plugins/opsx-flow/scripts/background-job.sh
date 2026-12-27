# shellcheck shell=bash
# Where council.sh and watch-review.sh open windows when the run is a Claude
# Code background job. They source this file; it runs nothing by itself.
#
# Such a job runs under a daemon, so its environment is that of the terminal
# which first started the daemon. Its windows go into an agterm workspace of
# their own instead, "opsx-flow: <change> (<job id>)".
#
# AGTERMCTL names the agterm command, OPSX_FLOW_AGTERM_TIMEOUT the seconds
# one call may take.

background_job_id=''
if [[ -n ${CLAUDE_JOB_DIR:-} ]]; then
  background_job_id=$(basename "$CLAUDE_JOB_DIR")
  # Unset, not empty: agtermctl msg send refuses an empty identity.
  unset "${!AGTERM_@}" "${!REX_@}" TERM_PROGRAM
fi

in_background_job() {
  [[ -n $background_job_id ]]
}

# Run agtermctl, which waits for a hanging app without a limit of its own.
agterm_call() {
  # shellcheck disable=SC2016  # perl's variables, not the shell's
  perl -e 'alarm shift; exec @ARGV or exit 127' "${OPSX_FLOW_AGTERM_TIMEOUT:-10}" \
    "${AGTERMCTL:-agtermctl}" "$@"
}

# Print the open windows of this machine, the frontmost first. A window with
# "remote" mirrors another host, and a session opened there runs on that host.
local_windows() {
  local list
  list=$(agterm_call window list --json 2>/dev/null) || return 1
  jq -r '[.result.windows[] | select(.open and .remote == null)]
    | sort_by(.active | not) | .[].id' <<<"$list"
}

# Print why agterm cannot be used, or nothing when it can.
agterm_problem() {
  local tool windows
  for tool in "${AGTERMCTL:-agtermctl}" jq; do
    command -v "$tool" >/dev/null || {
      echo "$tool is not on PATH"
      return
    }
  done
  if ! windows=$(local_windows); then
    echo "agterm does not answer"
  elif [[ -z $windows ]]; then
    echo "agterm has no open window of this machine"
  # A hanging app still answers the window list, from a cache.
  elif ! agterm_call tree --json --window "${windows%%$'\n'*}" >/dev/null 2>&1; then
    echo "agterm does not answer"
  fi
}

# Print the name of the workspace for change $1, which may be empty.
workspace_name() {
  echo "opsx-flow${1:+: $1} ($background_job_id)"
}

# Print "<window> <workspace> <number of sessions>" for the workspace of
# change $1, or nothing when there is none. Fail when agterm does not answer.
find_workspace() {
  local name windows window tree found
  name=$(workspace_name "$1")
  windows=$(local_windows) || return 1
  for window in $windows; do
    tree=$(agterm_call tree --json --window "$window" 2>/dev/null) || return 1
    found=$(jq -r --arg n "$name" '[.result.tree.workspaces[]? | select(.name == $n)][0]
      | select(. != null) | "\(.id) \(.sessions | length)"' <<<"$tree") || return 1
    if [[ -n $found ]]; then
      echo "$window $found"
      return
    fi
  done
}

# Open a session in the workspace of change $1, without selecting it, with the
# other arguments for `session new`. Print "<window> <session>" and no more.
open_workspace_session() {
  local change=$1 found windows window id place reply session
  shift
  found=$(find_workspace "$change") || return 1
  if [[ -n $found ]]; then
    read -r window id _ <<<"$found"
    place=(--workspace "$id")
  else
    windows=$(local_windows) || return 1
    window=${windows%%$'\n'*}
    place=(--workspace-name "$(workspace_name "$change")" --create-workspace)
  fi
  [[ -n $window ]] || return 1
  reply=$(agterm_call session new "${place[@]}" --no-select --window "$window" --json "$@") || return 1
  session=$(jq -r '.result.id // empty' <<<"$reply") || return 1
  [[ -n $session ]] || return 1
  echo "$window $session"
}

# Print the window that holds session $1, or nothing. Fail when agterm does
# not answer.
session_window() {
  local windows window tree
  windows=$(local_windows) || return 1
  for window in $windows; do
    tree=$(agterm_call tree --json --window "$window" 2>/dev/null) || return 1
    if jq -e --arg s "$1" 'any(.result.tree.workspaces[]?.sessions[]?; .id == $s)' \
      <<<"$tree" >/dev/null; then
      echo "$window"
      return
    fi
  done
}

# Remove the workspace of change $1 when it holds no session.
remove_empty_workspace() {
  local found window id sessions
  found=$(find_workspace "$1") || return 1
  [[ -n $found ]] || return 0
  read -r window id sessions <<<"$found"
  ((sessions == 0)) || return 0
  agterm_call workspace delete --target "$id" --window "$window" >/dev/null
}
