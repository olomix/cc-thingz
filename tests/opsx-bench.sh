#!/usr/bin/env bash
# Manual benchmarks of the revmux profiles that opsx-flow ships. Not part of
# the suite: `run` starts model reviewers and costs minutes and tokens.
#
#   opsx-bench.sh setup <fixture> <dir>   build the fixture repository in <dir>
#   opsx-bench.sh run <fixture>           review the fixture, print the result
#   opsx-bench.sh report <report.json> [<round dir>]
#
# Fixtures: spec (a plan, the profile opsx-spec) and abstractions (an
# implemented change, the profile opsx-impl-abstractions). Score the printed
# result by hand with the fixture's key.md.
# REVMUX_BIN names the revmux to run; the default is `revmux` on PATH.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TREE="$SCRIPT_DIR/../plugins/opsx-flow/skills/opsx-flow/revmux"
REVMUX=${REVMUX_BIN:-revmux}
FIXTURES="spec abstractions"

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

# The user's signing and hooks must not run on the fixture commits.
fixture_git() {
  git -C "$1" -c user.name=bench -c user.email=bench@example.com \
    -c commit.gpgsign=false -c core.hooksPath=/dev/null "${@:2}"
}

# fixture_dir <name> : the folder of a fixture, or an error that lists the
# names.
fixture_dir() {
  case ${1:-} in
    spec | abstractions) printf '%s/fixtures/opsx-%s-bench\n' "$SCRIPT_DIR" "$1" ;;
    *) die "unknown fixture '${1:-}'; the fixtures are: $FIXTURES" ;;
  esac
}

# change_name <repository> : the one change under openspec/changes.
change_name() {
  basename "$(find "$1/openspec/changes" -mindepth 1 -maxdepth 1 -type d | head -1)"
}

# setup <fixture> <dir> : a repository with the project in the first commit,
# the change's artifacts in the second and, for a fixture with an impl/
# folder, the implementation in a third. The answer key stays outside it.
setup() {
  local fixture dir=${2:-} change
  fixture="$(fixture_dir "${1:-}")"
  [[ -n $dir ]] || die "usage: opsx-bench.sh setup <fixture> <dir>"
  mkdir -p "$dir"
  [[ -z $(ls -A "$dir") ]] || die "setup: $dir is not empty"
  cp -R "$fixture/repo/." "$dir/"
  change="$(change_name "$dir")"
  git -C "$dir" init -q
  fixture_git "$dir" add -A -- . ':!openspec/changes'
  fixture_git "$dir" commit -qm "Add the project"
  fixture_git "$dir" add -- openspec/changes
  fixture_git "$dir" commit -qm "Propose $change"
  printf 'project %s\n' "$(git -C "$dir" rev-parse HEAD~1)"
  printf 'change %s\n' "$(git -C "$dir" rev-parse HEAD)"
  if [[ -d $fixture/impl ]]; then
    cp -R "$fixture/impl/." "$dir/"
    fixture_git "$dir" add -A -- .
    fixture_git "$dir" commit -qm "Implement $change"
    printf 'impl %s\n' "$(git -C "$dir" rev-parse HEAD)"
  fi
}

# largest_gap : the largest distance in seconds between two neighbours of
# the ISO timestamps on stdin, to one second.
largest_gap() {
  jq -Rrs '
    [split("\n")[] | select(length > 0) | sub("\\.[0-9]+"; "") | sub("[-+][0-9:]+$"; "Z")
      | strptime("%Y-%m-%dT%H:%M:%SZ") | mktime]
    | sort | [., .[1:]] | transpose | map(select(.[1] != null) | .[1] - .[0]) | max // 0'
}

# silences <round dir> <repository> <marker file> : the longest silence of
# each reviewer. revmux records only a few events for a Codex reviewer, so
# its silence comes from the Codex session file of this run.
silences() {
  local round=$1 repo=$2 marker=$3 agent session
  [[ -f $round/events.jsonl ]] || return 0
  printf '\nLongest silence (seconds)\n'
  while IFS= read -r agent; do
    printf '  %s (events.jsonl, an upper limit): %s\n' "$agent" \
      "$(jq -r --arg a "$agent" 'select(.agent == $a) | .at' "$round/events.jsonl" | largest_gap)"
  done < <(jq -r 'select(.kind == "agent_started" and .text != null) | .agent' \
    "$round/events.jsonl" | sort -u)
  [[ -d ${CODEX_HOME:-$HOME/.codex}/sessions && -n $marker ]] || return 0
  while IFS= read -r session; do
    grep -qF "\"cwd\":\"$repo\"" "$session" || continue
    printf '  codex session %s: %s\n' "$(basename "$session")" \
      "$(jq -r '.timestamp // empty' "$session" | largest_gap)"
  done < <(find "${CODEX_HOME:-$HOME/.codex}/sessions" -name 'rollout-*.jsonl' -newer "$marker")
}

# report <report.json> [<round dir>] : print what the run measured. Exit 3
# for a run that must not be scored at all.
report() {
  local file=$1 round=${2:-}
  [[ -f $file ]] || die "report: no file $file"
  if ! jq -e '.sources.expected == .sources.reported and (.sources.degraded | length) == 0' \
    "$file" >/dev/null; then
    printf 'incomplete: %s of %s reviewers reported; degraded: %s\n' \
      "$(jq -r '.sources.reported' "$file")" "$(jq -r '.sources.expected' "$file")" \
      "$(jq -c '.sources.degraded' "$file")"
    printf 'Do not score this run. Run it again with the same files.\n'
    return 3
  fi
  if jq -e '[.findings[] | select(.verdict == "unverified")] | length > 0' "$file" >/dev/null ||
    { [[ -n $round && -f $round/events.jsonl ]] &&
      jq -es '[.[] | select(.kind == "agent_degraded" and (.agent | startswith("verify")))]
        | length > 0' "$round/events.jsonl" >/dev/null; }; then
    printf 'verify incomplete: do not score the final severities of this run.\n\n'
  fi
  printf 'Stages\n'
  jq -r '.stats.stages[] | "  \(.name): \(.duration_ms / 1000 | floor) s, \(.tokens) tokens"' "$file"
  printf '  total: %s s, %s tokens\n' \
    "$(jq -r '.stats.duration_ms / 1000 | floor' "$file")" "$(jq -r '.stats.tokens' "$file")"
  if [[ -n $round && -f $round/stages/1-found.json ]]; then
    printf '\nRaised by the reviewers\n'
    jq -r '.findings[] | "  [\(.sources | join("+"))] [\(.severity)] \(.file):\(.line) \(.title)"' \
      "$round/stages/1-found.json"
  fi
  # Every list of the report, so that an item revmux kept under another
  # verdict is not scored as dropped.
  printf '\nFinal findings\n'
  jq -r '
    def row(list): "  [\(list)] [\((.sources // []) | join("+"))] [\(.severity // "-"), "
      + "\(.verdict // "-")] \(.file // "-"):\(.line // 0) \(.title)";
    (.findings[]? | row("finding")), (.open_questions[]? | row("open question")),
    (.pre_existing[]? | row("pre-existing")), (.immaterial[]? | row("immaterial")),
    (.rejected[]? | row("rejected"))' "$file"
}

# write_spec_input <scope file> <goal file> <commits file> <change> : the
# round input for a plan.
write_spec_input() {
  cat >"$1" <<EOF
# Scope

- Under review: a plan, not code. The OpenSpec change
  \`openspec/changes/$4/\` (proposal.md, design.md, tasks.md and its delta
  spec). No code implements it yet.
- See it:

\`\`\`
git diff $(sed -n 's/^project //p' "$3")..$(sed -n 's/^change //p' "$3")
\`\`\`

- Read in full: the four artifacts, the scripts under \`bin/\`, the tests
  and \`README.md\`.
- The architecture decision is the section "Architecture decision" of
  design.md.
EOF
  cat >"$2" <<'EOF'
# Goal

- Can this plan go to implementation as written?
- It is correct only if its statements about the existing code are true,
  its design fits that code, and every requirement has a task that
  delivers it.
- Finding nothing is a valid answer.
EOF
}

# write_impl_input <scope file> <goal file> <commits file> <change> : the
# round input for an implemented change.
write_impl_input() {
  cat >"$1" <<EOF
# Scope

- Under review: the implementation of the OpenSpec change
  \`openspec/changes/$4/\`.
- See it:

\`\`\`
git diff $(sed -n 's/^change //p' "$3")..$(sed -n 's/^impl //p' "$3")
\`\`\`

- Read in full: the changed files, the modules under \`lib/\`, and the
  change's design.md with its section "Abstractions this change touches".
- The project has an index of its shared abstractions:
  \`docs/architecture.md\`. Its entries "Cache" and "Data lookup" locate
  code that this change touches or could have used.
EOF
  cat >"$2" <<'EOF'
# Goal

- Does the new code use what the project already has?
- It is correct only if it builds no second mechanism beside an existing
  abstraction without a stated reason that holds, and leaves no code
  without a caller.
- Finding nothing is a valid answer.
EOF
}

run() {
  local fixture name=${1:-} profile
  fixture="$(fixture_dir "$name")"
  case $name in
    spec) profile=opsx-spec ;;
    *) profile=opsx-impl-abstractions ;;
  esac
  command -v "$REVMUX" >/dev/null 2>&1 || die "run: $REVMUX is not installed"
  # run changes folder below: a relative path to the binary must survive it.
  case $REVMUX in
    /*) ;;
    */*) REVMUX="$PWD/$REVMUX" ;;
  esac
  local work repo tasks tree paths rc=0 round marker change
  work="$(mktemp -d)"
  repo="$work/repo"
  tasks="$work/tasks"
  marker="$work/started"
  tree="$(cd "$TREE" && pwd)"
  setup "$name" "$repo" >"$work/commits"
  repo="$(cd "$repo" && pwd -P)"
  change="$(change_name "$repo")"
  cd "$repo"
  paths="$("$REVMUX" new --task bench --run 01-bench --config-dir "$tree" --tasks-dir "$tasks")"
  round="$(jq -r '.round_dir' <<<"$paths")"
  if [[ -d $fixture/impl ]]; then
    write_impl_input "$(jq -r '.scope' <<<"$paths")" "$(jq -r '.goal' <<<"$paths")" \
      "$work/commits" "$change"
  else
    write_spec_input "$(jq -r '.scope' <<<"$paths")" "$(jq -r '.goal' <<<"$paths")" \
      "$work/commits" "$change"
  fi
  touch "$marker"
  "$REVMUX" --task bench --run 01-bench --profile="$profile" --config-dir "$tree" \
    --tasks-dir "$tasks" --idle-timeout=7m --hard-timeout=45m --no-tui \
    >"$work/report.json" 2>"$work/revmux.log" || rc=$?
  # revmux exits 1 when it reports findings: that is a completed review.
  [[ $rc -le 1 ]] || die "run: revmux exited $rc, see $work/revmux.log"
  printf '%s\nprofile %s\nwork folder %s\n\n' "$("$REVMUX" --version 2>&1 | head -1)" \
    "$profile" "$work"
  report "$work/report.json" "$round" || return $?
  silences "$round" "$repo" "$marker"
}

case ${1:-} in
  setup) setup "${2:-}" "${3:-}" ;;
  run) run "${2:-}" ;;
  report) report "${2:-}" "${3:-}" ;;
  *) die "usage: opsx-bench.sh setup <fixture> <dir> | run <fixture> | report <report.json> [<round dir>]" ;;
esac
