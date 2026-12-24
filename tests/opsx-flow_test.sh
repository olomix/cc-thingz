#!/usr/bin/env bash
# Unit tests for the opsx-flow plugin. Pure bash, no framework.
# Run: tests/opsx-flow_test.sh  (exits non-zero on first failure)
#
# council.sh runs against a fake agtermctl and fake codex, claude and
# mailbox-chat.py, so no test opens a session, starts an agent or needs
# agterm. Repositories are throwaway ones in a temp dir.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PLUGIN_DIR="$REPO_ROOT/plugins/opsx-flow"
SKILL_DIR="$PLUGIN_DIR/skills/opsx-flow"
COUNCIL="$SKILL_DIR/scripts/council.sh"
MARKETPLACE="$REPO_ROOT/.claude-plugin/marketplace.json"
FAKE_TOOL="$SCRIPT_DIR/fixtures/fake-council-tool.sh"

PASS_COUNT=0

assert() {
  local desc="$1"
  shift
  if "$@"; then
    PASS_COUNT=$((PASS_COUNT + 1))
    printf 'ok   - %s\n' "$desc"
  else
    printf 'FAIL - %s\n' "$desc" >&2
    exit 1
  fi
}

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [[ "$expected" == "$actual" ]]; then
    PASS_COUNT=$((PASS_COUNT + 1))
    printf 'ok   - %s\n' "$desc"
  else
    printf 'FAIL - %s\n' "$desc" >&2
    printf '       expected: %q\n' "$expected" >&2
    printf '       actual:   %q\n' "$actual" >&2
    exit 1
  fi
}

contains() {
  case "$2" in
    *"$1"*) return 0 ;;
    *) return 1 ;;
  esac
}

# jq_ok <filter> : true when the filter over stdin gives a true value.
jq_ok() {
  jq -e "$@" >/dev/null
}

lacks() {
  ! contains "$@"
}

frontmatter() {
  awk 'NR==1 && $0!="---"{exit} NR==1{next} $0=="---"{exit} {print}' "$1"
}

# status_of <command...> : echo the command's exit status, output discarded.
status_of() {
  local rc=0
  "$@" >/dev/null 2>&1 || rc=$?
  echo "$rc"
}

# make_sandbox : a temp dir with a git repo, a context file, the fake
# agterm state holding the driver's own session, and the environment that
# points council.sh at the fakes.
make_sandbox() {
  SANDBOX="$(mktemp -d)"
  REPO="$SANDBOX/repo"
  mkdir -p "$REPO/.opsx-flow" "$REPO/src" "$SANDBOX/agterm"
  git -C "$REPO" init -q
  echo one >"$REPO/src/a.txt"
  git -C "$REPO" add src
  git -C "$REPO" -c user.name=test -c user.email=test@example.com commit -qm init
  CONTEXT="$REPO/.opsx-flow/change.council-1.md"
  DECISION="$REPO/.opsx-flow/change.council-1.decision.md"
  echo '# context' >"$CONTEXT"

  export FAKE_AGTERM_DIR="$SANDBOX/agterm"
  echo '[{"id": "DRIVER", "window": "WINDOW", "cwd": "/driver", "surfaces": []}]' \
    >"$FAKE_AGTERM_DIR/tree.json"
  export AGTERMCTL="$SCRIPT_DIR/fixtures/fake-agtermctl.sh"
  export MAILBOX_CHAT="$FAKE_TOOL" CODEX_BIN="$FAKE_TOOL" CLAUDE_BIN="$FAKE_TOOL"
  export AGTERM_ENABLED=1 AGTERM_SESSION_ID=DRIVER AGTERM_WINDOW_ID=WINDOW
  export COUNCIL_POLL=0.1 COUNCIL_HANDSHAKE_TIMEOUT=2 COUNCIL_ALLOW_FILE="$SANDBOX/own-allow.txt"
  export XDG_CACHE_HOME="$SANDBOX/cache"
  unset CLAUDE_CONFIG_DIR CODEX_HOME COUNCIL_CODEX_MODEL COUNCIL_CODEX_NETWORK \
    FAKE_RECEIVER FAKE_AGTERM_DEAD_PANE FAKE_AGTERM_FAIL_RESTART COUNCIL_STALL
}

calls() {
  cat "$FAKE_AGTERM_DIR/calls"
}

# restart_line <pane> : the shell line a pane was started with.
restart_line() {
  grep -- "--pane-id $1 " "$FAKE_AGTERM_DIR/calls" | sed 's/.*--command //'
}

open_sessions() {
  jq -r 'map(.id) | join(",")' "$FAKE_AGTERM_DIR/tree.json"
}

settings_files() {
  find "$XDG_CACHE_HOME" -name 'council-settings.*' 2>/dev/null | wc -l | tr -d ' '
}

# rule_matches <pattern> <command> : match as Claude Code does for a Bash
# rule: "*" is any text, and a rule that ends in " *" also takes the bare
# command.
rule_matches() {
  # shellcheck disable=SC2053  # the right side is a glob on purpose
  [[ $2 == $1 ]] || { [[ $1 == *' *' ]] && [[ $2 == "${1% \*}" ]]; }
}

# verdict <settings json> <command> : allow or refuse, as dontAsk decides
# from the Bash rules. Claude Code's built-in read-only commands need no
# allow rule.
verdict() {
  local rule allowed=refuse
  case ${2%% *} in
    ls | cat | head | tail | grep | rg | find | diff | wc) allowed=allow ;;
  esac
  while IFS= read -r rule; do
    if rule_matches "$rule" "$2"; then
      echo refuse
      return
    fi
  done < <(jq -r '.permissions.deny[] | select(startswith("Bash(")) | .[5:-1]' <<<"$1")
  while IFS= read -r rule; do
    if rule_matches "$rule" "$2"; then allowed=allow; fi
  done < <(jq -r '.permissions.allow[] | select(startswith("Bash(")) | .[5:-1]' <<<"$1")
  echo "$allowed"
}

# --- Tests: manifests and skill ---------------------------------------------

test_manifests() {
  local f="$PLUGIN_DIR/.claude-plugin/plugin.json"
  assert "plugin.json parses" jq empty "$f"
  assert_eq "plugin.json names the plugin" "opsx-flow" "$(jq -r .name "$f")"
  assert "plugin.json has a version" test -n "$(jq -r '.version // empty' "$f")"
  assert_eq "marketplace lists opsx-flow once" "1" \
    "$(jq '[.plugins[] | select(.name == "opsx-flow")] | length' "$MARKETPLACE")"
  assert_eq "marketplace source points at the plugin" "./plugins/opsx-flow" \
    "$(jq -r '.plugins[] | select(.name == "opsx-flow") | .source' "$MARKETPLACE")"
}

test_skill() {
  local f="$SKILL_DIR/SKILL.md"
  assert_eq "skill name matches the directory" "opsx-flow" \
    "$(frontmatter "$f" | awk -F': *' '/^name:/{print $2}')"
  assert "skill has a description" grep -q '^description:' <(frontmatter "$f")
  assert "skill reaches the script through CLAUDE_SKILL_DIR" \
    grep -qF "\${CLAUDE_SKILL_DIR}/scripts/council.sh" "$f"
  assert "the skill raises revmux's hard timeout on the command line" \
    grep -qF -- '--hard-timeout=45m' "$f"
  assert "the rules file is shipped" test -f "$SKILL_DIR/council-rules.md"
  assert "council.sh is executable" test -x "$COUNCIL"
  # The repository is public: no home paths in what the plugin ships.
  assert "no home directory paths in the plugin" \
    bash -c "! grep -rnE '/Users/|/home/' '$PLUGIN_DIR'"
}

# --- Tests: check -------------------------------------------------------------

test_check() {
  make_sandbox
  assert_eq "check passes inside agterm with every tool" "0" "$(status_of "$COUNCIL" check)"
  assert_eq "check exits 5 outside agterm" "5" \
    "$(AGTERM_ENABLED='' status_of "$COUNCIL" check)"
  assert_eq "check exits 5 when codex is missing" "5" \
    "$(CODEX_BIN="$SANDBOX/no-such-codex" status_of "$COUNCIL" check)"
  local err
  err="$(MAILBOX_CHAT="$SANDBOX/no-such-mailbox" "$COUNCIL" check 2>&1 || true)"
  assert "check names the missing tool" contains "no-such-mailbox is not on PATH" "$err"
  assert_eq "start exits 5 when no council can run" "5" \
    "$(AGTERM_ENABLED='' status_of "$COUNCIL" start --cwd "$REPO" --context "$CONTEXT")"
  assert_eq "a refused start opens no session" "DRIVER" "$(open_sessions)"
  rm -rf "$SANDBOX"
}

# --- Tests: settings ----------------------------------------------------------

test_settings() {
  make_sandbox
  local json
  json="$("$COUNCIL" settings "$REPO")"
  assert "settings are valid JSON" jq empty <<<"$json"
  assert "the chair may write only the repository's scratch folder" \
    contains "\"Edit(/$(cd "$REPO" && pwd -P)/.opsx-flow/**)\"" "$json"
  assert_eq "no other edit rule is allowed" "1" \
    "$(jq '[.permissions.allow[] | select(startswith("Edit") or startswith("Write"))] | length' <<<"$json")"
  assert "the web tools are allowed" \
    jq_ok '.permissions.allow | index("WebSearch") and index("WebFetch")' <<<"$json"
  assert "the shipped list allows no infrastructure command" \
    jq_ok '.permissions.allow | all(test("kubectl|helm|aws|terraform") | not)' <<<"$json"
  assert "the shipped list denies reading secrets" \
    jq_ok '.permissions.deny | index("Bash(kubectl *secret*)")' <<<"$json"
  assert "credential files are not readable" \
    jq_ok '.permissions.deny | index("Read(~/.aws/**)") and index("Read(//**/.env*)")' <<<"$json"
  assert "no rule keeps its ! marker" \
    jq_ok '[.permissions.allow[], .permissions.deny[]] | all(startswith("!") | not)' <<<"$json"
  local cmd
  while IFS= read -r cmd; do
    assert_eq "allowed: $cmd" "allow" "$(verdict "$json" "$cmd")"
  done <"$SCRIPT_DIR/fixtures/council-commands-allowed.txt"
  while IFS= read -r cmd; do
    assert_eq "refused: $cmd" "refuse" "$(verdict "$json" "$cmd")"
  done <"$SCRIPT_DIR/fixtures/council-commands-refused.txt"

  # The deny rules must hold when the user's own list allows the whole tool.
  printf 'Bash(%s *)\n' git kubectl helm aws terraform rg grep >"$COUNCIL_ALLOW_FILE"
  json="$("$COUNCIL" settings "$REPO")"
  while IFS= read -r cmd; do
    assert_eq "allowed by the user's rule: $cmd" "allow" "$(verdict "$json" "$cmd")"
  done <"$SCRIPT_DIR/fixtures/council-commands-optin-allowed.txt"
  while IFS= read -r cmd; do
    assert_eq "denied over the user's rule: $cmd" "refuse" "$(verdict "$json" "$cmd")"
  done <"$SCRIPT_DIR/fixtures/council-commands-denied.txt"

  printf '# mine\nBash(gcloud compute instances list*)\n  !Bash(gcloud secrets *)  \n\n' \
    >"$COUNCIL_ALLOW_FILE"
  json="$("$COUNCIL" settings "$REPO")"
  assert "the user's own allow rule is added" \
    jq_ok '.permissions.allow | index("Bash(gcloud compute instances list*)")' <<<"$json"
  assert "the user's own deny rule is added" \
    jq_ok '.permissions.deny | index("Bash(gcloud secrets *)")' <<<"$json"
  assert "comments are not rules" \
    jq_ok '[.permissions.allow[], .permissions.deny[]] | all(startswith("#") | not)' <<<"$json"
  rm -rf "$SANDBOX"
}

# --- Tests: start -------------------------------------------------------------

test_start() {
  make_sandbox
  local out
  out="$(CLAUDE_CONFIG_DIR="/cfg/my profile" "$COUNCIL" start --cwd "$REPO" --name "council x" --context "$CONTEXT")"
  assert_eq "start prints the new session" "NEW-2" "$(jq -r .session <<<"$out")"
  assert_eq "start prints the chair's pane" "NEW-2-L" "$(jq -r .claudePane <<<"$out")"
  assert_eq "start prints Codex's pane" "NEW-2-R" "$(jq -r .codexPane <<<"$out")"
  assert_eq "the newest astra is chosen" "gpt-9-astra" "$(jq -r .codexModel <<<"$out")"
  assert "the session is placed after the driver's" \
    contains "session new --cwd $REPO --after DRIVER" "$(calls)"
  assert "the new session is not selected" contains "--no-select" "$(calls)"
  assert_eq "Codex starts before the chair" "NEW-2-R NEW-2-L" \
    "$(grep 'session restart' "$FAKE_AGTERM_DIR/calls" | sed 's/.*--pane-id \([^ ]*\).*/\1/' | tr '\n' ' ' | sed 's/ $//')"
  assert "every restart names its session" \
    bash -c "! grep 'session restart' '$FAKE_AGTERM_DIR/calls' | grep -v -- '--target NEW-2 --window WINDOW'"

  local codex claude
  codex="$(restart_line NEW-2-R)"
  claude="$(restart_line NEW-2-L)"
  assert "Codex runs in the scratch folder" contains "cd $REPO/.opsx-flow &&" "$codex"
  assert "Codex is sandboxed and never asks" contains "-s workspace-write -a never" "$codex"
  assert "Codex runs without the shared server" contains "codex --no-daemon" "$codex"
  assert "Codex gets the model and high effort" \
    contains "-m gpt-9-astra -c model_reasoning_effort=high" "$codex"
  assert "Codex can search the web" contains "--search" "$codex"
  assert "Codex has no command network by default" \
    contains "sandbox_workspace_write.network_access=false" "$codex"
  assert "Codex gets no writable root from the user's config" \
    contains 'sandbox_workspace_write.writable_roots=\[\]' "$codex"
  assert "Codex is pointed at the rules" contains "council-rules.md" "$codex"
  assert "Codex is pointed at the context" contains "$CONTEXT" "$codex"
  assert "the chair runs in the repository" contains "cd $REPO &&" "$claude"
  assert "the chair refuses what it is not allowed" contains "--permission-mode dontAsk" "$claude"
  assert "the chair gets its settings from a file outside the repository" \
    contains "--settings $XDG_CACHE_HOME/opsx-flow/council-settings." "$claude"
  assert_eq "the settings file stays for the running council" "1" "$(settings_files)"
  assert "the settings file holds the permissions" \
    jq_ok '.permissions.deny | index("Bash(git push*)")' \
    "$(find "$XDG_CACHE_HOME" -name 'council-settings.*')"
  assert "the chair gets the model and high effort" contains "--model fable --effort high" "$claude"
  assert "no extra folder is added by default" lacks "--add-dir" "$claude"
  assert "the chair keeps the driver's profile" contains "CLAUDE_CONFIG_DIR=/cfg/my\\ profile" "$claude"
  assert "the guard file is written" test -f "$CONTEXT.guard"
  assert_eq "the guard records the repository" "$REPO" "$(head -1 "$CONTEXT.guard")"
  rm -rf "$SANDBOX"

  make_sandbox
  out="$(COUNCIL_CODEX_NETWORK=1 COUNCIL_CODEX_MODEL=gpt-x "$COUNCIL" start --cwd "$REPO" --context "$CONTEXT")"
  codex="$(restart_line NEW-2-R)"
  assert "the network switch opens Codex's command network" \
    contains "sandbox_workspace_write.network_access=true" "$codex"
  assert "the model override is used" contains "-m gpt-x " "$codex"
  assert "no profile is set when the driver has none" lacks "CLAUDE_CONFIG_DIR" "$(restart_line NEW-2-L)"
  rm -rf "$SANDBOX"

  make_sandbox
  mkdir -p "$SANDBOX/other one" "$SANDBOX/two"
  "$COUNCIL" start --cwd "$REPO" --context "$CONTEXT" \
    --add-dir "$SANDBOX/other one" --add-dir "$SANDBOX/two" >/dev/null
  assert "the chair gets each extra folder" contains \
    "--add-dir $SANDBOX/other\\ one --add-dir $SANDBOX/two -n " "$(restart_line NEW-2-L)"
  assert "Codex needs no extra folder" lacks "--add-dir" "$(restart_line NEW-2-R)"
  : >"$FAKE_AGTERM_DIR/calls"
  assert_eq "start refuses an extra folder that does not exist" "1" \
    "$(status_of "$COUNCIL" start --cwd "$REPO" --context "$CONTEXT" --add-dir "$SANDBOX/none")"
  assert "that start opens no session" lacks "session new" "$(calls)"
  rm -rf "$SANDBOX"
}

test_start_failures() {
  make_sandbox
  local err rc=0
  err="$(FAKE_RECEIVER=none "$COUNCIL" start --cwd "$REPO" --context "$CONTEXT" 2>&1)" || rc=$?
  assert_eq "start fails when Codex never registers for mail" "1" "$rc"
  assert "the failure names the handshake" contains "handshake failed" "$err"
  assert_eq "the failed session is closed" "DRIVER" "$(open_sessions)"
  rm -rf "$SANDBOX"

  make_sandbox
  assert_eq "start fails when the chair never starts" "1" \
    "$(FAKE_AGTERM_DEAD_PANE=NEW-2-L status_of "$COUNCIL" start --cwd "$REPO" --context "$CONTEXT")"
  assert_eq "that session is closed too" "DRIVER" "$(open_sessions)"
  assert_eq "a failed start leaves no settings file" "0" "$(settings_files)"
  assert_eq "start fails when a pane cannot be restarted" "1" \
    "$(FAKE_AGTERM_FAIL_RESTART=NEW-2-R status_of "$COUNCIL" start --cwd "$REPO" --context "$CONTEXT")"
  assert_eq "that session is closed as well" "DRIVER" "$(open_sessions)"
  : >"$FAKE_AGTERM_DIR/calls"
  assert_eq "start refuses a launch line that is too long" "1" \
    "$(status_of "$COUNCIL" start --cwd "$REPO" --name "$(printf 'n%.0s' {1..5000})" --context "$CONTEXT")"
  assert "a refused launch line opens no session" lacks "session new" "$(calls)"
  printf ' Do you trust the files in this folder?\n /some/checkout\n' >"$FAKE_AGTERM_DIR/text-left"
  local trust_err
  trust_err="$("$COUNCIL" start --cwd "$REPO" --context "$CONTEXT" 2>&1 || true)"
  assert "start fails when the chair waits at a trust prompt" contains "trust prompt" "$trust_err"
  assert "the failure shows the pane, which names the folder" contains "/some/checkout" "$trust_err"
  assert_eq "that session is closed, too" "DRIVER" "$(open_sessions)"
  rm "$FAKE_AGTERM_DIR/text-left"
  assert_eq "start needs an existing context file" "1" \
    "$(status_of "$COUNCIL" start --cwd "$REPO" --context "$SANDBOX/none.md")"
  rm -rf "$SANDBOX"
}

# --- Tests: send, wait, close -------------------------------------------------

# council_up : start a council and set SID.
council_up() {
  SID="$("$COUNCIL" start --cwd "$REPO" --context "$CONTEXT" | jq -r .session)"
}

test_send() {
  make_sandbox
  council_up
  local second="$REPO/.opsx-flow/change.council-2.md"
  echo '# batch 2' >"$second"
  # The user looks at another window: the council must still be found.
  echo OTHER >"$FAKE_AGTERM_DIR/front"
  "$COUNCIL" send --session "$SID" --pane NEW-2-L --context "$second" >/dev/null
  assert "send mails the chair the new context" \
    contains "msg send --to NEW-2:NEW-2-L" "$(calls)"
  assert "the mail names the context file" contains "Read $second" "$(calls)"
  assert "send writes the batch's guard" test -f "$second.guard"
  assert_eq "the guard records the council's repository" "$REPO" "$(head -1 "$second.guard")"
  "$COUNCIL" close --session "$SID"
  assert_eq "close removes the session" "DRIVER" "$(open_sessions)"
  assert_eq "send exits 2 when the session is gone" "2" \
    "$(status_of "$COUNCIL" send --session "$SID" --pane NEW-2-L --context "$second")"
  rm -rf "$SANDBOX"
}

test_wait() {
  make_sandbox
  council_up
  touch "$FAKE_AGTERM_DIR/busy"
  wait_rc() {
    status_of "$COUNCIL" wait --session "$SID" --context "$CONTEXT" --decision "$DECISION" --timeout 1
  }
  assert_eq "wait times out without a decision" "124" "$(wait_rc)"
  echo OTHER >"$FAKE_AGTERM_DIR/front"
  assert_eq "another frontmost window does not look like a closed session" "124" "$(wait_rc)"
  echo two >>"$REPO/src/a.txt"
  assert_eq "a changed worktree exits 3 without a decision too" "3" "$(wait_rc)"
  echo one >"$REPO/src/a.txt"
  printf '# decision\n## Q1\n' >"$DECISION"
  assert_eq "a decision without the end marker is not taken" "124" "$(wait_rc)"
  printf '<!-- council: end -->\n' >>"$DECISION"
  assert_eq "a finished decision ends the wait" "0" "$(wait_rc)"
  echo scratch >"$REPO/.opsx-flow/notes.md"
  assert_eq "a write in the scratch folder is not a change" "0" "$(wait_rc)"
  echo two >>"$REPO/src/a.txt"
  assert_eq "a changed worktree exits 3" "3" "$(wait_rc)"
  echo one >"$REPO/src/a.txt"

  rm "$DECISION" "$FAKE_AGTERM_DIR/busy"
  echo idle >"$FAKE_AGTERM_DIR/text-left"
  stall_rc() {
    COUNCIL_STALL=1 status_of "$COUNCIL" wait --session "$SID" --context "$CONTEXT" \
      --decision "$DECISION" --timeout 20
  }
  assert_eq "two still panes and no decision exit 4" "4" "$(stall_rc)"
  echo two >>"$REPO/src/a.txt"
  assert_eq "a change wins over two still panes" "3" "$(stall_rc)"
  "$COUNCIL" close --session "$SID"
  assert_eq "a change wins over a closed session" "3" "$(wait_rc)"
  echo one >"$REPO/src/a.txt"
  assert_eq "a closed session exits 2" "2" "$(wait_rc)"
  # Last, because the commit stays: the head commit is part of the guard.
  git -C "$REPO" -c user.name=test -c user.email=test@example.com commit -q --allow-empty -m sneaky
  assert_eq "a new commit exits 3" "3" "$(wait_rc)"
  assert_eq "wait needs the context that was handed over" "1" \
    "$(status_of "$COUNCIL" wait --session "$SID" --context "$SANDBOX/other.md" --decision "$DECISION")"
  rm -rf "$SANDBOX"
}

# --- Runner -------------------------------------------------------------------

main() {
  test_manifests
  test_skill
  test_check
  test_settings
  test_start
  test_start_failures
  test_send
  test_wait

  printf '\nAll %d assertions passed.\n' "$PASS_COUNT"
}

main "$@"
