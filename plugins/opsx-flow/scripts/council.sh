#!/usr/bin/env bash
# Run the opsx-flow council: a Claude Code and a Codex in one agterm split
# that decide non-obvious findings together. See SKILL.md, "Council".
#
#   council.sh check
#   council.sh start --cwd DIR --name NAME --context FILE [--change CHANGE]
#       [--add-dir DIR]...
#       (--add-dir: one more folder the chair can search, for this council;
#       --change: names the workspace of a background job)
#   council.sh send  --session SID --pane PANE_ID --context FILE
#   council.sh wait  --session SID --context FILE --decision FILE [--timeout SECONDS]
#   council.sh tell  --session SID --pane PANE_ID TEXT  (mail one member)
#   council.sh panes --session SID  (print the text of both panes)
#   council.sh close --session SID
#   council.sh cleanup [--change CHANGE]  (remove the empty workspace of a
#       background job and print what is left; nothing to do elsewhere)
#   council.sh settings [DIR]  (print the chair's settings for repo DIR, with
#       the folders of the user's council-dirs.txt and none from --add-dir)
#
# Exit: 0 ok, 1 failure, 2 the council session is gone, 3 a member changed
# the worktree, 4 both members stopped without a decision, 5 no council is
# possible here (not inside agterm, a tool is missing, or a background job
# cannot reach agterm), 124 timeout.
#
# AGTERMCTL, MAILBOX_CHAT, CODEX_BIN and CLAUDE_BIN name the tools this
# script itself runs or looks for; the tests replace them. The chair's model
# comes from claude-model.sh, which has its own variables.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(dirname "$here")
rules="$plugin_dir/council-rules.md"
ctl=${AGTERMCTL:-agtermctl}
mailbox=${MAILBOX_CHAT:-mailbox-chat.py}
codex_bin=${CODEX_BIN:-codex}
claude_bin=${CLAUDE_BIN:-claude}
# shellcheck source=plugins/opsx-flow/scripts/background-job.sh
source "$here/background-job.sh"
poll=${COUNCIL_POLL:-5}
# Without --window agtermctl reads the frontmost window, which changes when
# the user looks at another one. A background job finds the window of its
# session itself, see follow_session.
win=${AGTERM_WINDOW_ID:-active}

die() {
  echo "council: $*" >&2
  exit 1
}

# Print the tree node of session $1, or nothing when it is not open.
node() {
  "$ctl" tree --json --window "$win" | jq -c --arg s "$1" '[.. | objects | select(.id? == $s)][0] // empty'
}

# In a background job, let the commands below act on the window that holds
# session $1. A failed lookup is no error: node then finds no session.
follow_session() {
  in_background_job || return 0
  local window
  window=$(session_window "$1") || window=''
  win=${window:-active}
}

# What the members must leave untouched: the head commit and the worktree
# outside .opsx-flow. Empty outside a git repository.
fingerprint() {
  git -C "$1" rev-parse HEAD 2>/dev/null || return 0
  git -C "$1" status --porcelain -- . ':!.opsx-flow' | shasum | cut -d' ' -f1
}

save_guard() {
  { echo "$1"; fingerprint "$1"; } >"$2.guard"
}

# The chair can write only in .opsx-flow. What needs approval is refused
# without a prompt: nobody watches these panes. Claude Code's built-in
# read-only commands (cat, grep, find) run without a rule inside its
# working directories; they are the chair's only search, this Claude Code
# has no Grep tool. Allow rules from the user's own settings still apply,
# so the deny list names the rg options that run a program and the usual
# state changes, also behind a leading option (`git -C . push`): a deny
# wins over every allow. The merge helpers stand by name because
# "git merge*" would also refuse the read-only merge-base.
#
# $1 is the repository. The write rule names it in full: a `./` rule
# follows the chair's current directory, which a `cd` into an extra folder
# moves. $2 holds the extra folders, one physical path per line. They go
# into the settings and not on the launch line: `claude --add-dir` loads
# the folder's skills, commands and agents, and asks to trust it at every
# start.
claude_settings() {
  local repo
  repo=$(physical "$1")
  # The list the skill ships, then the user's own, which stays out of the
  # skill's repository.
  local own=${COUNCIL_ALLOW_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/opsx-flow/council-allow.txt}
  local extra
  extra=$(cat "$plugin_dir/council-allow.txt" 2>/dev/null || true)$'\n'$(cat "$own" 2>/dev/null || true)
  # The sandbox key: with the user's sandbox auto-allow, Bash would run
  # with no rule and could write in every working directory.
  jq -cn --arg extra "$extra" --arg scratch "Edit(/$repo/.opsx-flow/**)" --arg dirs "${2:-}" '
    ($extra | split("\n") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length > 0 and (startswith("#") | not)))) as $lines |
    {sandbox: {autoAllowBashIfSandboxed: false},
    permissions: {additionalDirectories: ($dirs | split("\n") | map(select(length > 0))),
    allow: ([
    "Read", "Glob", "Grep", "Skill", "WebSearch", "WebFetch", $scratch,
    "Bash(mailbox-chat.py say --stdin*)", "Bash(mailbox-chat.py status)",
    "Bash(git status *)", "Bash(git log *)", "Bash(git diff *)", "Bash(git show *)",
    "Bash(git blame *)", "Bash(git describe *)", "Bash(git merge-base *)",
    "Bash(git rev-parse *)", "Bash(ls)", "Bash(ls *)",
    "Bash(openspec list*)", "Bash(openspec show*)", "Bash(openspec status*)"
  ] + ($lines | map(select(startswith("!") | not)))), deny: ([
    "Bash(git * --output*)", "Bash(git difftool*)",
    "Bash(rg *--pre*)", "Bash(rg *--hostname-bin*)",
    "Bash(git -*)", "Bash(kubectl -*)", "Bash(helm -*)", "Bash(terraform -*)",
    "Bash(git *--no-index*)", "Bash(git *--contents*)", "Bash(git diff */dev/null*)",
    "Bash(git commit*)", "Bash(git push*)", "Bash(git reset*)", "Bash(git checkout*)",
    "Bash(git switch*)", "Bash(git restore*)", "Bash(git merge *)", "Bash(git rebase*)",
    "Bash(git mergetool*)", "Bash(git merge-file*)", "Bash(git merge-index*)",
    "Bash(git merge-octopus*)", "Bash(git merge-one-file*)", "Bash(git merge-ours*)",
    "Bash(git merge-recursive*)", "Bash(git merge-resolve*)",
    "Bash(git merge-subtree*)", "Bash(git merge-tree*)",
    "Bash(git add*)", "Bash(git rm*)", "Bash(git mv*)", "Bash(git stash*)",
    "Bash(git clean*)", "Bash(git apply*)", "Bash(git am *)", "Bash(git cherry-pick*)",
    "Bash(git revert*)", "Bash(git tag*)", "Bash(git branch*)",
    "Bash(kubectl delete*)", "Bash(kubectl apply*)", "Bash(kubectl patch*)",
    "Bash(kubectl edit*)", "Bash(kubectl create*)", "Bash(kubectl replace*)",
    "Bash(kubectl scale*)", "Bash(kubectl rollout*)", "Bash(kubectl exec*)",
    "Bash(helm install*)", "Bash(helm upgrade*)", "Bash(helm uninstall*)",
    "Bash(helm rollback*)", "Bash(terraform apply*)", "Bash(terraform destroy*)",
    "Bash(terraform import*)",
    "Read(~/.aws/**)", "Read(~/.ssh/**)", "Read(~/.kube/**)", "Read(~/.gnupg/**)",
    "Read(//**/.env*)", "Read(//**/*.tfstate*)", "Read(//**/*.tfvars*)"
  ] + ($lines | map(select(startswith("!")) | .[1:])))}}'
}

# Print the absolute path of folder $1 with symbolic links resolved.
physical() {
  (cd "$1" && pwd -P)
}

# Print the folders of the user's own list, one physical path per line. A
# line that is no existing folder is skipped with a warning: the folder can
# be on a volume that is not mounted now.
user_dirs() {
  local file=${COUNCIL_DIRS_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/opsx-flow/council-dirs.txt}
  local line dir
  [[ -f $file ]] || return 0
  # The second test keeps a last line that has no newline.
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line#"${line%%[![:space:]]*}"}
    line=${line%"${line##*[![:space:]]}"}
    [[ -n $line && $line != \#* ]] || continue
    # Only this form is expanded: the file is data, never shell text.
    # shellcheck disable=SC2088  # a literal "~/" in the file is the match
    [[ $line == '~/'* ]] && line=$HOME/${line#'~/'}
    if [[ $line != /* ]] || ! dir=$(physical "$line" 2>/dev/null); then
      echo "council: skipped a line of $file that is not an absolute path of an existing folder: $line" >&2
      continue
    fi
    echo "$dir"
  done <"$file"
}

# Print the lines of stdin without blank lines and without repeats.
unique_lines() {
  awk 'length && !seen[$0]++'
}

# The newest astra the installed Codex lists; empty keeps Codex's own default.
codex_model() {
  if [[ -n ${COUNCIL_CODEX_MODEL:-} ]]; then
    echo "$COUNCIL_CODEX_MODEL"
    return
  fi
  "$codex_bin" debug models 2>/dev/null |
    jq -r '[.models[] | select(.slug | test("astra"))][0].slug // empty' 2>/dev/null || true
}

# Say why no council can run here, and exit 5; silent when one can.
check() {
  in_background_job ||
    [[ ${AGTERM_ENABLED:-} == 1 && -n ${AGTERM_SESSION_ID:-} && -n ${AGTERM_WINDOW_ID:-} ]] || {
    echo "council: not inside an agterm session" >&2
    exit 5
  }
  local tool problem
  for tool in "$ctl" jq "$claude_bin" "$codex_bin" "$mailbox"; do
    command -v "$tool" >/dev/null || {
      echo "council: $tool is not on PATH" >&2
      exit 5
    }
  done
  in_background_job || return 0
  problem=$(agterm_problem)
  [[ -z $problem ]] || {
    echo "council: this is a background job, whose environment is not that of your terminal, and $problem" >&2
    exit 5
  }
}

# A start that fails must leave no session, no empty workspace and no
# settings file behind. start clears these names when the council is up.
council_sid='' settings_file='' in_workspace='' change=''
abandon_start() {
  [[ -z $council_sid ]] || close_session "$council_sid"
  [[ -z $in_workspace ]] || remove_empty_workspace "$change" || true
  [[ -z $settings_file ]] || rm -f "$settings_file"
}

start() {
  local cwd='' name='council' context='' add_dirs=''
  while (($#)); do
    case $1 in
      --cwd) cwd=$2 ;;
      --name) name=$2 ;;
      --context) context=$2 ;;
      --change) change=$2 ;;
      # Another checkout the questions are about: outside its working
      # directories the chair may only use the Read tool.
      --add-dir)
        [[ -d ${2:-} ]] || die "start: --add-dir ${2:-} is not a directory"
        add_dirs+=$(physical "$2")$'\n'
        ;;
      *) die "start: unknown option $1" ;;
    esac
    shift 2
  done
  check
  [[ -d $cwd && -f $context && -f $rules ]] || die "start: need --cwd DIR and --context FILE"
  in_background_job || [[ -n $(node "$AGTERM_SESSION_ID") ]] || die "this session is not in agterm's tree"

  local chair_model chair_effort
  chair_model=$("$here/claude-model.sh" choose) || die "start: no model for the chair"
  read -r chair_model chair_effort <<<"$chair_model"

  local scratch="$cwd/.opsx-flow"
  mkdir -p "$scratch"
  save_guard "$cwd" "$context"

  # The settings go in a file that neither member can write: as an argument
  # they would fill most of the 4096 bytes a launch line may have.
  local state=${XDG_CACHE_HOME:-$HOME/.cache}/opsx-flow
  mkdir -p "$state"
  find "$state" -name 'council-settings.*' -mtime +7 -delete 2>/dev/null || true
  settings_file=$(mktemp "$state/council-settings.XXXXXX")
  trap abandon_start EXIT
  claude_settings "$cwd" "$({ printf '%s' "$add_dirs"; user_dirs; } | unique_lines)" >"$settings_file"

  local claude_env='' codex_env='' model model_arg='' codex_net=false
  # Off by default: with network on, nothing stops a command that changes
  # a cluster or a cloud account, and nobody is there to approve it.
  # Both values are always passed, so the user's config.toml cannot widen them.
  [[ ${COUNCIL_CODEX_NETWORK:-} == 1 ]] && codex_net=true
  [[ -n ${CLAUDE_CONFIG_DIR:-} ]] && claude_env=$(printf 'CLAUDE_CONFIG_DIR=%q ' "$CLAUDE_CONFIG_DIR")
  [[ -n ${CODEX_HOME:-} ]] && codex_env=$(printf 'CODEX_HOME=%q ' "$CODEX_HOME")
  model=$(codex_model)
  [[ -n $model ]] && model_arg=$(printf -- '-m %q ' "$model")

  local prompt codex_line claude_line
  # Codex goes first: it takes mail only after its first prompt has run.
  # Codex runs in the scratch folder: its sandbox lets it write there and in
  # temp folders, which its mailbox sends need, and nowhere else in the repo.
  prompt="You are the Codex member of an opsx-flow council. The repository is $cwd; you run in its scratch folder and cannot write outside it. Read $rules and then $context, and do what the rules say for Codex."
  codex_line=$(printf 'cd %q && %scommand codex --no-daemon %s-c model_reasoning_effort=high -s workspace-write -a never -c sandbox_workspace_write.network_access=%s -c %q --search %q' \
    "$scratch" "$codex_env" "$model_arg" "$codex_net" 'sandbox_workspace_write.writable_roots=[]' "$prompt")
  prompt="You are the Claude member (the chair) of an opsx-flow council. Read $rules and then $context, and do what the rules say for the chair."
  # A directory with the layout of a bare repository inside a clone would
  # bring its own git configuration: the chair's git must not use one. The
  # pair is appended to those the pane's environment already holds.
  # shellcheck disable=SC2016  # the pane's shell expands this text, not this script
  local git_guard='if [[ ${GIT_CONFIG_COUNT:-0} =~ ^(0|[1-9][0-9]{0,8})$ ]]; then export GIT_CONFIG_KEY_${GIT_CONFIG_COUNT:-0}=safe.bareRepository GIT_CONFIG_VALUE_${GIT_CONFIG_COUNT:-0}=explicit GIT_CONFIG_COUNT=$((${GIT_CONFIG_COUNT:-0}+1)); else echo "council: GIT_CONFIG_COUNT is not a number, the chair does not start" >&2; false; fi'
  claude_line=$(printf 'cd %q && %s && %sclaude --model %s --effort %s --permission-mode dontAsk --settings %q -n %q %q' \
    "$cwd" "$git_guard" "$claude_env" "$chair_model" "$chair_effort" "$settings_file" "$name" "$prompt")
  ((${#codex_line} <= 4096 && ${#claude_line} <= 4096)) || die "launch line over 4096 bytes"

  if in_background_job; then
    local opened
    in_workspace=1
    opened=$(open_workspace_session "$change" --cwd "$cwd" --name "$name") ||
      die "agterm opened no session"
    read -r win council_sid <<<"$opened"
  else
    council_sid=$("$ctl" session new --cwd "$cwd" --after "$AGTERM_SESSION_ID" --name "$name" \
      --no-select --window "$win" --json | jq -r '.result.id // empty')
  fi
  local sid=$council_sid
  [[ -n $sid ]] || die "session new returned no id"
  "$ctl" session split on --target "$sid" --window "$win" >/dev/null || die "split failed"

  local n left right
  n=$(node "$sid")
  left=$(jq -r '.surfaces[] | select(.kind == "left") | .paneID' <<<"$n")
  right=$(jq -r '.surfaces[] | select(.kind == "right") | .paneID' <<<"$n")
  [[ -n $left && -n $right ]] || die "no pane ids for session $sid"

  "$ctl" session restart --target "$sid" --window "$win" --pane-id "$right" \
    --command "$codex_line" >/dev/null || die "cannot start codex"
  "$ctl" session restart --target "$sid" --window "$win" --pane-id "$left" \
    --command "$claude_line" >/dev/null || die "cannot start claude"

  # A restart reply proves only that a shell exists. Wait until both programs
  # run and Codex has registered for mail.
  local deadline=$((SECONDS + ${COUNCIL_HANDSHAKE_TIMEOUT:-180})) fg sfg left_text ready=0 recv=''
  while ((SECONDS < deadline)); do
    sleep "$poll"
    n=$(node "$sid")
    [[ -n $n ]] || die "session $sid closed during start"
    fg=$(jq -r '.foreground // [] | join(" ")' <<<"$n")
    sfg=$(jq -r '.splitForeground // [] | join(" ")' <<<"$n")
    recv=$(AGTERM_SESSION_ID=$sid AGTERM_PANE_ID=$left AGTERM_PANE=left \
      "$mailbox" status 2>/dev/null | jq -r '.receiver // empty' 2>/dev/null || true)
    # Claude Code asks before it works in a folder it does not trust yet,
    # and nobody is there to answer.
    left_text=$("$ctl" session text --target "$sid" --window "$win" --pane left 2>/dev/null || true)
    if grep -Eqi 'do you trust|trust this folder|trust the files|is this a directory you created|one you trust\?' <<<"$left_text"; then
      {
        echo "council: the chair's pane showed:"
        grep -v '^[[:space:]]*$' <<<"$left_text" | tail -15
      } >&2
      die "the chair waits at a trust prompt: start claude once in the folder it names, or take that folder out of --add-dir or of council-dirs.txt"
    fi
    if [[ $fg != *claude* || $sfg != *codex* || $recv != codex ]]; then
      ready=0
    elif ((!ready)); then
      # Claude can draw the trust prompt a moment after it starts: look at
      # the pane once more before the council counts as up.
      ready=1
    else
      jq -n --arg s "$sid" --arg c "$left" --arg x "$right" --arg m "$model" --arg cm "$chair_model" \
        '{session: $s, claudePane: $c, codexPane: $x, codexModel: $m, claudeModel: $cm, link: ("agterm://session/" + $s)}'
      council_sid='' settings_file='' in_workspace=''
      return 0
    fi
  done
  {
    echo "council: handshake failed (claude: '$fg', codex: '$sfg', receiver: '$recv')."
    echo "The panes showed:"
    "$ctl" session text --target "$sid" --window "$win" --pane left | grep -v '^[[:space:]]*$' | tail -15 || true
    echo '---'
    "$ctl" session text --target "$sid" --window "$win" --pane right | grep -v '^[[:space:]]*$' | tail -15 || true
  } >&2
  exit 1
}

send() {
  local sid='' pane='' context=''
  while (($#)); do
    case $1 in
      --session) sid=$2 ;;
      --pane) pane=$2 ;;
      --context) context=$2 ;;
      *) die "send: unknown option $1" ;;
    esac
    shift 2
  done
  [[ -n $sid && -n $pane && -f $context ]] || die "send: need --session, --pane and --context FILE"
  follow_session "$sid"
  [[ -n $(node "$sid") ]] || exit 2
  save_guard "$(jq -r '.cwd' <<<"$(node "$sid")")" "$context"
  "$ctl" msg send --to "$sid:$pane" \
    "opsx-flow driver: a new batch for the council. Read $context and run a new round by $rules."
}

# Exit wait with status $1, or with 3 when a member changed repository $2,
# whose state at hand-over is in guard file $3.
leave_wait() {
  if [[ $(fingerprint "$2") != "$(tail -n +2 "$3")" ]]; then
    echo "council: the head commit or the worktree of $2 changed during the council" >&2
    exit 3
  fi
  exit "$1"
}

wait_decision() {
  local sid='' context='' decision='' timeout=2700
  while (($#)); do
    case $1 in
      --session) sid=$2 ;;
      --context) context=$2 ;;
      --decision) decision=$2 ;;
      --timeout) timeout=$2 ;;
      *) die "wait: unknown option $1" ;;
    esac
    shift 2
  done
  [[ -n $sid && -n $decision && -f $context.guard ]] ||
    die "wait: need --session, --decision FILE and the --context FILE that was handed over"
  # Before the clock starts: a slow lookup must not use up the timeout.
  follow_session "$sid"
  local deadline=$((SECONDS + timeout)) repo screen last_screen='' changed=$SECONDS
  local stall=${COUNCIL_STALL:-240}
  repo=$(head -1 "$context.guard")
  while ((SECONDS < deadline)); do
    # The end marker shows that the chair finished writing the file.
    if [[ -f $decision ]] && grep -q 'council: end' <<<"$(tail -n 3 "$decision")"; then
      leave_wait 0 "$repo" "$context.guard"
    fi
    [[ -n $(node "$sid") ]] || leave_wait 2 "$repo" "$context.guard"
    # A working agent redraws its pane all the time. Two still panes and no
    # decision mean that the council stopped, so do not wait out the timeout.
    screen=$({
      "$ctl" session text --target "$sid" --window "$win" --pane left
      "$ctl" session text --target "$sid" --window "$win" --pane right
    } 2>/dev/null | shasum)
    if [[ $screen != "$last_screen" ]]; then
      last_screen=$screen
      changed=$SECONDS
    elif ((SECONDS - changed >= stall)); then
      echo "council: no activity in either pane for ${stall}s and no decision file" >&2
      leave_wait 4 "$repo" "$context.guard"
    fi
    sleep "$poll"
  done
  leave_wait 124 "$repo" "$context.guard"
}

close_session() {
  "$ctl" session close --target "$1" --window "$win" >/dev/null 2>&1 || true
}

close() {
  [[ ${1:-} == --session && -n ${2:-} ]] || die "close: need --session SID"
  follow_session "$2"
  close_session "$2"
}

tell() {
  [[ $# -eq 5 && $1 == --session && $3 == --pane ]] || die "tell: need --session SID --pane PANE_ID TEXT"
  follow_session "$2"
  [[ -n $(node "$2") ]] || exit 2
  "$ctl" msg send --to "$2:$4" "$5"
}

panes() {
  [[ ${1:-} == --session && -n ${2:-} ]] || die "panes: need --session SID"
  follow_session "$2"
  [[ -n $(node "$2") ]] || exit 2
  local pane
  for pane in left right; do
    echo "--- $pane"
    "$ctl" session text --target "$2" --window "$win" --pane "$pane"
  done
}

cleanup() {
  [[ $# -eq 0 || ($# -eq 2 && $1 == --change) ]] || die "cleanup: only --change CHANGE"
  in_background_job || return 0
  local name found sessions
  name=$(workspace_name "${2:-}")
  if ! remove_empty_workspace "${2:-}" || ! found=$(find_workspace "${2:-}"); then
    die "agterm does not answer: the workspace \"$name\" can still be there"
  fi
  if [[ -z $found ]]; then
    echo "council: there is no workspace \"$name\" now"
  else
    read -r _ _ sessions <<<"$found"
    echo "council: the workspace \"$name\" stays, sessions in it: $sessions"
  fi
}

cmd=${1:-}
shift || true
case $cmd in
  check) check ;;
  settings) claude_settings "${1:-.}" "$(user_dirs | unique_lines)" ;;
  start) start "$@" ;;
  send) send "$@" ;;
  wait) wait_decision "$@" ;;
  tell) tell "$@" ;;
  panes) panes "$@" ;;
  close) close "$@" ;;
  cleanup) cleanup "$@" ;;
  *) die "usage: council.sh check|start|send|wait|tell|panes|close|cleanup|settings ..." ;;
esac
