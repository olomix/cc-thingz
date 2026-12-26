#!/usr/bin/env bash
# Run the revmux skill's overlay launcher with the environment its Rex
# backend needs. Everywhere else, agterm included, it changes nothing.
#
#   watch-review.sh LAUNCHER [launcher argument]...
#
# LAUNCHER is the path of the revmux skill's scripts/launch-revmux.sh.
# Output and exit status are the launcher's own; 3 also means that
# LAUNCHER is not an executable file.
set -euo pipefail

launcher=${1:-}
if [[ ! -f $launcher || ! -x $launcher ]]; then
  echo "watch-review: not an executable launcher: ${launcher:-(none given)}" >&2
  exit 3
fi
shift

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
