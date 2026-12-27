#!/usr/bin/env bash
# Stands in for codex, claude and mailbox-chat.py in the opsx-flow tests.
# The answer depends on the arguments, so one script serves all three.
#
# The usage report of claude: FAKE_FABLE, FAKE_ALL, FAKE_SESSION and
# FAKE_SONNET are the used shares, "" leaves the line out; without FAKE_FABLE
# there is no report.
# FAKE_VERBOSE wraps each answer as the verbose setting does.
# FAKE_USAGE is reworded, relabeled, invalid, error or hang. FAKE_HAIKU is what Haiku
# answers, a JSON object; without it Haiku fails. FAKE_CLAUDE_CALLS is the
# file that records these calls.
set -euo pipefail

record() {
  [[ -z ${FAKE_CLAUDE_CALLS:-} ]] ||
    echo "$1 key=${ANTHROPIC_API_KEY:-none} config=${CLAUDE_CONFIG_DIR:-none} $2" >>"$FAKE_CLAUDE_CALLS"
}

# shape : the answer on stdin as Claude Code prints it.
shape() {
  if [[ -n ${FAKE_VERBOSE:-} ]]; then
    jq '[{type: "system"}, {type: "assistant"}, . + {type: "result"}]'
  else
    cat
  fi
}

usage_report() {
  echo 'You are currently using your subscription to power your Claude Code usage'
  echo
  [[ -z ${FAKE_SESSION:-} ]] || echo "Current session: $FAKE_SESSION% used · resets 3pm"
  [[ -z ${FAKE_ALL-66} ]] || echo "Current week (all models): ${FAKE_ALL-66}% used · resets Dec 28 at 3pm"
  [[ -z ${FAKE_SONNET:-} ]] || echo "Current week (Sonnet only): $FAKE_SONNET% used · resets Dec 28 at 3pm"
  if [[ ${FAKE_USAGE:-} == reworded ]]; then
    echo "Fable weekly limit - $FAKE_FABLE percent consumed"
  elif [[ ${FAKE_USAGE:-} == relabeled ]]; then
    echo "Current week Fable: $FAKE_FABLE% used · resets Dec 28 at 3pm"
  elif [[ -n $FAKE_FABLE ]]; then
    echo "Current week (Fable): $FAKE_FABLE% used · resets Dec 28 at 3pm"
  fi
  printf '\nLast 24h · 10 requests\n  88%%  Start fresh when you switch tasks\n'
}

case "$*" in
  "debug models")
    echo '{"models": [{"slug": "gpt-9-sol"}, {"slug": "gpt-9-astra"}, {"slug": "gpt-8-astra"}]}'
    ;;
  status)
    printf '{"receiver": "%s"}\n' "${FAKE_RECEIVER:-codex}"
    ;;
  "-p /usage "*)
    record usage "$*"
    case ${FAKE_USAGE:-} in
      invalid) echo 'no JSON' ;;
      error) exit 1 ;;
      # Not exec: the child outlives this script and keeps its stdout.
      hang) sleep 4 ;;
      *) [[ -z ${FAKE_FABLE+set} ]] || usage_report | jq -Rs '{is_error: false, result: .}' | shape ;;
    esac
    ;;
  *"--model haiku"*"--json-schema"*)
    record haiku "$*"
    grep 'Claude Code usage' >/dev/null || exit 1
    [[ -n ${FAKE_HAIKU:-} ]] || exit 1
    jq -n --argjson o "$FAKE_HAIKU" '{is_error: false, structured_output: $o}' | shape
    ;;
esac
