#!/usr/bin/env bash
# Stands in for codex, claude and mailbox-chat.py in the opsx-flow tests.
# The answer depends on the arguments, so one script serves all three.
set -euo pipefail

case "$*" in
  "debug models")
    echo '{"models": [{"slug": "gpt-9-sol"}, {"slug": "gpt-9-astra"}, {"slug": "gpt-8-astra"}]}'
    ;;
  status)
    printf '{"receiver": "%s"}\n' "${FAKE_RECEIVER:-codex}"
    ;;
esac
