#!/usr/bin/env bash
# Choose between Fable and Opus for the Claude members that opsx-flow
# starts, from the usage report of Claude Code.
#
#   claude-model.sh choose       print "fable high" or "opus xhigh"
#   claude-model.sh tree DIR     make the same choice and print the folder
#       for revmux's --config-dir: DIR for Fable, for Opus the path of a copy
#       of DIR whose Fable reviewers run on Opus
#   claude-model.sh used-limit   after a refusal, print which limit ran out:
#       "fable", "shared" or "unknown"
#
# The reason goes to stderr. Exit: 0 ok, also when the limit is unknown;
# 1 a wrong argument or setting, or a copy that cannot be made.
#
# OPSX_FLOW_CLAUDE_MODEL=fable|opus forces the model, without a check.
# OPSX_FLOW_FABLE_MAX is the used percentage that selects Opus, 90 by default.
# CLAUDE_BIN and OPSX_FLOW_CALL_TIMEOUT (seconds) are for the tests.
set -euo pipefail

claude_bin=${CLAUDE_BIN:-claude}
call_timeout=${OPSX_FLOW_CALL_TIMEOUT:-30}

say() {
  echo "claude-model: $*" >&2
}

die() {
  say "$*"
  exit 1
}

# With the user's "verbose" setting Claude Code prints a list of messages
# in place of the result alone.
result='(if type == "array" then map(select(.type == "result")) | last else . end)'

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Run Claude Code with the arguments after $1 and put its stdout in file $1.
# A file and no pipe: a child that outlives the alarm would hold a pipe open.
# revmux takes the API key from its agents too, so without it the report is
# about the account they use.
ask_claude() {
  local out=$1
  shift
  # shellcheck disable=SC2016  # perl's variables, not the shell's
  { env -u ANTHROPIC_API_KEY perl -e 'alarm shift; exec @ARGV or exit 127' "$call_timeout" \
    "$claude_bin" "$@" --safe-mode --no-session-persistence --output-format json \
    >"$out"; } 2>/dev/null
}

# The shares of the limits, in percent: empty when the report has none, "?"
# when it has one that cannot be read. others holds one word for each
# limit besides these three.
fable='' all_models='' session='' others='' reader='' problem='' haiku_problem=''

read_text() {
  local line share
  while IFS= read -r line; do
    [[ $line == 'Current '* ]] || continue
    share='?'
    [[ $line =~ :\ ([0-9]+)(\.[0-9]+)?%\ used ]] && share=$((10#${BASH_REMATCH[1]}))
    case $line in
      'Current week ('*Fable*'):'*) fable=$share ;;
      'Current week (all models):'*) all_models=$share ;;
      'Current session'*) session=$share ;;
      *) others+=" $share" ;;
    esac
  done <"$work/report"
}

is_share() {
  [[ $1 =~ ^[0-9]+$ ]]
}

# Fill the shares that the text did not give, by a question to Haiku.
read_with_haiku() {
  local schema question answer h_fable h_all h_session
  question='The input is a usage report of Claude Code. Extract the used percent of the weekly Fable limit, of the weekly limit for all models, and of the current session. Give null for each one that the report does not state.'
  schema='{"type":"object","properties":{"fable_percent":{"type":["number","null"]},"all_models_percent":{"type":["number","null"]},"session_percent":{"type":["number","null"]}},"required":["fable_percent","all_models_percent","session_percent"]}'
  ask_claude "$work/haiku" -p "$question" --model haiku --json-schema "$schema" <"$work/report" || {
    haiku_problem='Haiku, which had to read the report, failed or gave no answer in time'
    return 0
  }
  answer=$(jq -er "$result"' | .structured_output | objects | [.fable_percent, .all_models_percent, .session_percent]
    | map(if type == "number" and . >= 0 and . <= 100 then floor else "?" end) | join(" ")' \
    "$work/haiku" 2>/dev/null) || {
    haiku_problem='Haiku, which had to read the report, gave no usable answer'
    return 0
  }
  read -r h_fable h_all h_session <<<"$answer"
  if ! is_share "$fable" && is_share "$h_fable"; then
    fable=$h_fable reader=' (read by Haiku)'
  fi
  if ! is_share "$all_models" && is_share "$h_all"; then
    all_models=$h_all reader=' (read by Haiku)'
  fi
  if ! is_share "$session" && is_share "$h_session"; then
    session=$h_session reader=' (read by Haiku)'
  fi
}

# Read the shares. $1 is "fable" when only that share is needed, else "all".
# problem says why there is no report.
read_limits() {
  if ! ask_claude "$work/usage" -p /usage </dev/null; then
    problem='the usage command failed or gave no answer in time'
    return 0
  fi
  if ! jq -er "$result"' | select(.is_error != true) | .result | strings | select(length > 0)' \
    "$work/usage" >"$work/report" 2>/dev/null; then
    problem='the usage command printed no report'
    return 0
  fi
  read_text
  if ! is_share "$fable" || { [[ $1 == all ]] &&
    { [[ $session == '?' ]] || ! is_share "$all_models"; }; }; then
    read_with_haiku
  fi
}

threshold() {
  local max=${OPSX_FLOW_FABLE_MAX:-90}
  if [[ ! $max =~ ^(0|[1-9][0-9]?|100)$ ]]; then
    say "OPSX_FLOW_FABLE_MAX is not a whole number from 0 to 100: '$max'; 90 is used"
    max=90
  fi
  echo "$max"
}

choose() {
  local max
  case ${OPSX_FLOW_CLAUDE_MODEL:-} in
    opus)
      say 'Opus: forced by OPSX_FLOW_CLAUDE_MODEL'
      echo 'opus xhigh'
      return
      ;;
    fable)
      say 'Fable: forced by OPSX_FLOW_CLAUDE_MODEL'
      echo 'fable high'
      return
      ;;
    '') ;;
    *) die "OPSX_FLOW_CLAUDE_MODEL must be fable or opus, not '$OPSX_FLOW_CLAUDE_MODEL'" ;;
  esac
  max=$(threshold)
  read_limits fable
  if ! is_share "$fable"; then
    say "Fable: its limit is unknown, ${problem:-${haiku_problem:-the usage report states no share for Fable}}"
    echo 'fable high'
  elif ((fable >= max)); then
    say "Opus: $fable% of the Fable limit is used$reader, the threshold is $max%"
    echo 'opus xhigh'
  else
    say "Fable: $fable% of its limit is used$reader, the threshold is $max%"
    echo 'fable high'
  fi
}

used_limit() {
  local max share answer=''
  max=$(threshold)
  read_limits all
  for share in $all_models $session $others; do
    if is_share "$share" && ((share >= 100)); then
      answer=shared
    fi
  done
  if [[ -z $answer ]]; then
    if is_share "$fable" && ((fable >= max)) && is_share "$all_models" && [[ $session$others != *'?'* ]]; then
      answer=fable
    else
      answer=unknown
    fi
  fi
  say "$answer: ${problem:-used are Fable ${fable:-not stated}, all models ${all_models:-not stated}, session ${session:-not stated}, others${others:- none} (percent)$reader${haiku_problem:+; $haiku_problem}, the threshold is $max%}"
  echo "$answer"
}

# Replace the Fable reviewers in the front matter of profile $1 by Opus.
# Status 3: the front matter still names Fable.
profile_to_opus() {
  awk '
    NR == 1 && $0 == "---" { front = 1; print; next }
    front && $0 == "---" { front = 0 }
    front {
      gsub(/claude\/fable(:[a-z]+)?/, "claude/opus:xhigh")
      sub(/name: fable/, "name: opus")
      if (tolower($0) ~ /fable/) left = 1
    }
    { print }
    END { exit left ? 3 : 0 }' "$1" >"$work/profile" || return
  cat "$work/profile" >"$1"
}

tree() {
  local dir=${1:-} choice state copy profile rc
  [[ -d $dir/prompts/profiles ]] || die "tree: no prompt tree at '$dir'"
  choice=$(choose)
  if [[ $choice == fable* ]]; then
    echo "$dir"
    return
  fi
  state=${XDG_CACHE_HOME:-$HOME/.cache}/opsx-flow
  mkdir -p "$state"
  # Six characters are what mktemp makes below: remove nothing else.
  find "$state" -mindepth 1 -maxdepth 1 -type d -name 'revmux-tree.??????' -mtime +7 \
    -exec rm -rf {} + 2>/dev/null || true
  copy=$(mktemp -d "$state/revmux-tree.XXXXXX")
  # Never with -p or -a: the copy would get the date of an old plugin, and
  # the next call would delete it while a round uses it.
  cp -R "$dir/." "$copy/" || {
    rm -rf "$copy"
    die "tree: cannot copy $dir"
  }
  # An installed plugin can be read-only, and cp keeps that.
  chmod -R u+w "$copy"
  for profile in "$copy"/prompts/profiles/*.md; do
    rc=0
    profile_to_opus "$profile" || rc=$?
    ((rc == 0)) && continue
    rm -rf "$copy"
    ((rc != 3)) || die "tree: ${profile##*/} still names Fable after the replacement"
    die "tree: cannot rewrite ${profile##*/}"
  done
  echo "$copy"
}

case ${1:-} in
  choose) choose ;;
  tree) tree "${2:-}" ;;
  used-limit) used_limit ;;
  *) die 'usage: claude-model.sh choose | tree DIR | used-limit' ;;
esac
