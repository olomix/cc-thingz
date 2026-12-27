#!/usr/bin/env bash
# session-park.sh — record a Claude Code session in a note so it can be
# resumed later.
#
# Usage:
#   session-park.sh info [--session-id ID] [--dir DIR]
#       Print `id=<session id>`, `dir=<directory the entry changes to>` and
#       `config_dir=<Claude config directory>`, and `worktree=<name>` when
#       the entry resumes with `claude --worktree`.
#   session-park.sh newest <note-path>...
#       Print the absolute path of the most recently modified note.
#   session-park.sh add [--session-id ID] [--dir DIR] <note-path> <title>
#       Put a resume entry for the session at the top of the note, unless the
#       note already holds the session ID. Prints `parked: <title>` or
#       `already parked: <existing heading>`.
#
# The session ID defaults to $CLAUDE_CODE_SESSION_ID. The directory defaults
# to the first working directory in the session transcript, so the resumed
# session starts where the original one did, whatever `cd` ran since.
#
# A session in a worktree under <checkout>/.claude/worktrees/ gets
# `claude --worktree <name> --resume <id>`, run from <checkout>. Any other
# worktree is entered with `cd`. A session that left its worktree gets the
# directory it entered the worktree from, or <checkout> when that directory is
# inside the worktree. --dir turns the worktree lookup off.
#
# A relative <note-path> is resolved against the FSNotes store only
# ($FSNOTES_DIR, else the iCloud path), never against the current directory.
#
# `add` holds an exclusive flock(2) lock on the note for the whole check and
# write, so concurrent runs on one note cannot drop each other's entries. The
# lock comes from lockf(1) (macOS), else flock(1); $SESSION_PARK_LOCK_TIMEOUT
# is the wait in seconds (default 10). FSNotes itself does not take the lock.
#
# Exit codes: 0 ok, 1 runtime error, 2 usage error.
set -euo pipefail

# Exit status of lockf(1) when it gives up waiting (EX_TEMPFAIL).
LOCK_TIMEOUT_STATUS=75

# Set by cmd_add; read by the EXIT trap.
WORK_DIR=""
NOTE_BACKUP=""

usage() {
  printf 'usage: session-park.sh info [--session-id ID] [--dir DIR]\n' >&2
  printf '       session-park.sh newest <note-path>...\n' >&2
  printf '       session-park.sh add [--session-id ID] [--dir DIR] <note-path> <title>\n' >&2
}

fail() {
  printf 'session-park: %s\n' "$1" >&2
  return 1
}

# A backup that still exists at exit means the note write did not finish.
cleanup() {
  [[ -z "$WORK_DIR" ]] || rm -rf "$WORK_DIR"
  if [[ -n "$NOTE_BACKUP" && -e "$NOTE_BACKUP" ]]; then
    printf 'session-park: the note may be incomplete; its previous content is in %s\n' \
      "$NOTE_BACKUP" >&2
  fi
}

# shell_quote <string> : print the string as one shell word. Not `printf %q`:
# Bash 3.2 escapes UTF-8 bytes one at a time and emits invalid UTF-8.
shell_quote() {
  local string="$1" escaped_quote="'\\''"
  local LC_ALL=C
  case "$string" in
    # zsh expands an unquoted word that starts with `=` to a command path.
    '' | =* | *[!A-Za-z0-9_./@%+=:,-]*)
      printf "'%s'" "${string//\'/$escaped_quote}"
      ;;
    *)
      printf '%s' "$string"
      ;;
  esac
}

claude_config_dir() {
  local dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
  case "$dir" in
    *$'\n'*)
      fail 'CLAUDE_CONFIG_DIR contains a newline'
      return 1
      ;;
  esac
  printf '%s\n' "$dir"
}

# resolve_session_id <override> : print the session ID, or fail when none is
# known or it holds characters that could break out of the note's code block.
resolve_session_id() {
  local id="${1:-${CLAUDE_CODE_SESSION_ID:-}}"
  if [[ -z "$id" ]]; then
    fail 'no session ID: CLAUDE_CODE_SESSION_ID is unset; pass --session-id'
    return 1
  fi
  if [[ ! "$id" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then
    fail "invalid session ID: $id"
    return 1
  fi
  printf '%s\n' "$id"
}

# transcript_path <session-id> : print the path of the session transcript.
# When there is none to read, print nothing and say why on stderr.
transcript_path() {
  local id="$1" config_dir transcript
  config_dir="$(claude_config_dir)" || return 1
  if ! command -v jq >/dev/null 2>&1; then
    printf 'session-park: jq is not installed, so the session transcript cannot be read\n' >&2
    return 0
  fi
  for transcript in "$config_dir"/projects/*/"$id".jsonl; do
    [[ -f "$transcript" ]] || continue
    printf '%s\n' "$transcript"
    return 0
  done
  printf 'session-park: no transcript for session %s under %s\n' \
    "$id" "$config_dir" >&2
}

# transcript_start_dir <transcript> : print the first working directory in
# the transcript, or nothing. Fails when it holds a control character.
transcript_start_dir() {
  local out
  # jq checks for control characters: $(...) would drop trailing newlines.
  # The transcript is still being written; ignore a torn last line.
  out="$(jq -rn 'first(inputs | .cwd? // empty)
    | if test("\\p{Cc}") then "control" else "ok \(.)" end' \
    "$1" 2>/dev/null || true)"
  case "$out" in
    control)
      fail 'session directory contains a control character'
      return 1
      ;;
    'ok '*)
      printf '%s\n' "${out#ok }"
      ;;
  esac
}

# last_worktree <transcript> : print five lines about the last worktree in the
# transcript: path, name, recorded branch (may be empty), original directory,
# and `in` or `left`. Prints nothing when the session never used a worktree.
last_worktree() {
  local transcript="$1" marker='"type":"worktree-state"' start out
  local usable='def usable: type == "object" and
    ([.worktreePath, .worktreeName, .originalCwd]
      | all(type == "string" and . != ""));'
  # Claude repeats the state every few turns, so all that matters is near the
  # end: parse only the marked lines, then only what follows the last of them.
  start="$({ grep -nF "$marker" "$transcript" || true; } |
    jq -rRn "$usable"' last(inputs | index(":") as $at
      | .[:$at] as $line | .[$at + 1:] | fromjson?
      | select(.type == "worktree-state" and (.worktreeSession | usable))
      | $line) // empty')" || return 1
  [[ -n "$start" ]] || return 0

  # A null record alone does not mean the session left: exit writes one too.
  # It left when it went on outside the worktree after the first null.
  out="$(tail -n "+$start" "$transcript" |
    { grep -F -e "$marker" -e '"cwd":' || true; } |
    jq -rRn 'reduce (inputs | fromjson? | objects) as $r ({};
        if .wt == null then .wt = $r.worktreeSession
        elif $r.type == "worktree-state" then
          if $r.worktreeSession == null then .unbound = true else . end
        elif .unbound and ($r.cwd | type) == "string" then .cwd = $r.cwd
        else . end)
      | .wt.worktreePath as $path
      | (if .cwd == null or .cwd == $path or (.cwd | startswith($path + "/"))
         then "in" else "left" end) as $state
      | [$path, .wt.worktreeName, (.wt.worktreeBranch // ""),
         .wt.originalCwd, $state]
      | if any(test("\\p{Cc}")) then "control" else .[] end')" || return 1
  if [[ "$out" == control ]]; then
    fail 'the worktree record of the session contains a control character'
    return 1
  fi
  printf '%s\n' "$out"
}

# worktree_branch <path> : print the branch checked out in the worktree.
# Prints nothing when the path is not a worktree or HEAD is detached.
worktree_branch() {
  local path="$1" top
  # In a leftover plain directory git would answer for the enclosing checkout.
  [[ -e "$path/.git" ]] || return 0
  top="$(git -C "$path" rev-parse --show-toplevel 2>/dev/null)" || return 0
  [[ "$top" -ef "$path" ]] || return 0
  git -C "$path" symbolic-ref --quiet --short HEAD 2>/dev/null || true
}

# resolve_target <dir-override> <session-id> : decide how to return to the
# session. Sets
#   target_dir       directory to `cd` into
#   target_worktree  name for `claude --worktree`, or empty
#   target_leaf      directory name of that worktree
#   target_branch    branch of that worktree, or empty when unknown
#   target_is_external  1 when target_dir is a worktree that --worktree
#                    cannot name, else empty
resolve_target() {
  local override="$1" id="$2" transcript="" record=""
  target_dir="$override"
  target_worktree=""
  target_leaf=""
  target_branch=""
  target_is_external=""

  if [[ -z "$override" ]]; then
    transcript="$(transcript_path "$id")" || return 1
  fi
  if [[ -n "$transcript" ]]; then
    record="$(last_worktree "$transcript")" || return 1
    if [[ -n "$record" ]]; then
      resolve_worktree_target "$record"
      return 0
    fi
    target_dir="$(transcript_start_dir "$transcript")" || return 1
    [[ -n "$target_dir" ]] ||
      printf 'session-park: the transcript of session %s records no working directory\n' \
        "$id" >&2
  fi

  if [[ -z "$target_dir" ]]; then
    printf 'session-park: using the current directory; pass --dir if the session started elsewhere\n' >&2
    target_dir="$PWD"
  fi
  case "$target_dir" in
    *$'\n'*)
      fail 'session directory contains a newline'
      return 1
      ;;
  esac
}

# resolve_worktree_target <record> : set the target_* variables from the five
# lines that last_worktree prints.
resolve_worktree_target() {
  local path name branch original state checkout=""
  {
    IFS= read -r path
    IFS= read -r name
    IFS= read -r branch
    IFS= read -r original
    IFS= read -r state
  } <<< "$1"

  if [[ "${path%/*}" == ?*/.claude/worktrees ]]; then
    checkout="${path%/.claude/worktrees/*}"
  fi

  if [[ "$state" == left ]]; then
    target_dir="$original"
    if [[ -n "$checkout" && "$original/" == "$path/"* ]]; then
      target_dir="$checkout"
    fi
  elif [[ -n "$checkout" ]]; then
    target_dir="$checkout"
    target_worktree="$name"
    target_leaf="${path##*/}"
    # The recorded branch is the one at entry; the session may have switched.
    target_branch="$(worktree_branch "$path")"
    [[ -n "$target_branch" ]] || target_branch="$branch"
  else
    target_dir="$path"
    target_is_external=1
  fi
}

# resolve_notes_dir : print the FSNotes store directory. Same resolution
# order as the fsnotes plugin's fsnotes-lib.sh; plugins are installed
# separately, so that file cannot be sourced from here.
resolve_notes_dir() {
  if [[ -n "${FSNOTES_DIR:-}" ]]; then
    if [[ -d "$FSNOTES_DIR" ]]; then
      printf '%s\n' "$FSNOTES_DIR"
      return 0
    fi
    fail "FSNOTES_DIR is set but not a directory: $FSNOTES_DIR"
    return 1
  fi

  local primary="$HOME/Library/Mobile Documents/iCloud~co~fluder~fsnotes/Documents"
  if [[ -d "$primary" ]]; then
    printf '%s\n' "$primary"
    return 0
  fi

  local matches=() candidate
  for candidate in "$HOME/Library/Mobile Documents/"*fsnotes*/Documents; do
    [[ -d "$candidate" ]] && matches+=("$candidate")
  done
  if [[ "${#matches[@]}" -eq 1 ]]; then
    printf '%s\n' "${matches[0]}"
    return 0
  fi
  fail 'could not locate the FSNotes notes directory; set FSNOTES_DIR'
}

# resolve_note_path <path> : print the absolute path of an existing note.
resolve_note_path() {
  local path="$1" store
  if [[ "$path" != /* ]]; then
    store="$(resolve_notes_dir)" || return 1
    path="$store/${path#./}"
  fi
  if [[ ! -f "$path" ]]; then
    fail "note not found: $path"
    return 1
  fi
  printf '%s\n' "$path"
}

# clean_title <title> : print the title as one trimmed line.
clean_title() {
  local title
  title="$(printf '%s' "$1" | tr '[:cntrl:]' ' ' | tr -s ' ')"
  title="${title#"${title%%[! ]*}"}"
  title="${title%"${title##*[! ]}"}"
  # A leading "#" would change the heading level of the entry.
  title="${title#"${title%%[!# ]*}"}"
  if [[ -z "$title" ]]; then
    fail 'title is empty'
    return 1
  fi
  printf '%s\n' "$title"
}

# parked_heading <note> <session-id> : print the `## ` heading of the entry
# that holds the session ID. Returns 1 when the note does not hold it.
parked_heading() {
  # The note goes in on stdin: awk reads an operand like `a=b.markdown` as a
  # variable assignment, not as a file.
  awk -v id="$2" '
    function is_id_char(c) { return c ~ /[A-Za-z0-9_-]/ }
    /^## / { heading = substr($0, 4) }
    {
      rest = $0
      while ((at = index(rest, id)) > 0) {
        before = at > 1 ? substr(rest, at - 1, 1) : ""
        after = substr(rest, at + length(id), 1)
        if (!is_id_char(before) && !is_id_char(after)) {
          print heading
          found = 1
          exit
        }
        rest = substr(rest, at + length(id))
      }
    }
    END { exit found ? 0 : 1 }
  ' < "$1"
}

# insert_entry <note> <entry-file> : print the note with the entry placed
# below the `# Title` line, or at the very top when there is no title line.
insert_entry() {
  awk -v entry_file="$2" '
    function print_entry(   line) {
      while ((getline line < entry_file) > 0) print line
      close(entry_file)
    }
    NR == 1 && /^# / { print; print ""; print_entry(); titled = 1; next }
    NR == 1 { print_entry(); pending_gap = 1 }
    titled && !body_started && /^[[:space:]]*$/ { next }
    titled && !body_started { print ""; body_started = 1 }
    pending_gap { print ""; pending_gap = 0 }
    { print }
    END { if (NR == 0) print_entry() }
  ' < "$1"
}

# replace_note_content <note> <new-content-file> : overwrite the note in place
# and keep its previous content in $NOTE_BACKUP until the write is verified.
# Every step is checked by hand: callers use `|| return`, and Bash turns
# `set -e` off inside a function called that way.
replace_note_content() {
  local note="$1" new="$2" backup
  if ! backup="$(mktemp "${TMPDIR:-/tmp}/session-park-backup.XXXXXX")"; then
    fail "could not create a backup file; $note is unchanged"
    return 1
  fi
  # The note is not touched until a complete copy of it exists.
  if ! cp "$note" "$backup" || ! cmp -s "$note" "$backup"; then
    rm -f "$backup"
    fail "could not back up $note; it is unchanged"
    return 1
  fi
  NOTE_BACKUP="$backup"

  # Write in place: a rename would drop the extended attributes that FSNotes
  # and iCloud keep on the note file.
  if cat "$new" > "$note" && cmp -s "$new" "$note"; then
    rm -f "$NOTE_BACKUP"
    NOTE_BACKUP=""
    return 0
  fi
  if cmp -s "$NOTE_BACKUP" "$note" ||
    { cat "$NOTE_BACKUP" > "$note" && cmp -s "$NOTE_BACKUP" "$note"; }; then
    rm -f "$NOTE_BACKUP"
    NOTE_BACKUP=""
    fail "could not write $note; it is unchanged"
    return 1
  fi
  # cleanup reports where the previous content is.
  fail "could not write $note"
  return 1
}

# run_locked <note> <command...> : run the command while holding an exclusive
# lock on the note. The lock is on the note file itself, so every run agrees
# on it whatever its TMPDIR, and it ends with the process that holds it.
run_locked() {
  local note="$1" timeout="${SESSION_PARK_LOCK_TIMEOUT:-10}" status=0
  shift
  if [[ ! "$timeout" =~ ^[0-9]+$ ]]; then
    fail "SESSION_PARK_LOCK_TIMEOUT must be whole seconds: $timeout"
    return 1
  fi
  if command -v lockf >/dev/null 2>&1; then
    lockf -k -s -t "$timeout" "$note" "$@" || status=$?
  elif command -v flock >/dev/null 2>&1; then
    flock -w "$timeout" -E "$LOCK_TIMEOUT_STATUS" "$note" "$@" || status=$?
  else
    printf 'session-park: no lockf or flock; writing without a lock\n' >&2
    "$@" || status=$?
  fi
  case "$status" in
    0 | 1 | 2)
      return "$status"
      ;;
    "$LOCK_TIMEOUT_STATUS")
      fail "another session-park run holds $note; try again"
      return 1
      ;;
  esac
  # Any other status comes from the lock tool itself (it could not open or
  # lock the note) or from a signal; keep the documented 0/1/2 contract.
  fail "could not lock $note (status $status)"
  return 1
}

# print_entry <title> <session-id> <config-dir> : print the note entry for the
# resolved target. The fixed comment text must hold no shell syntax and the
# comments must stay above `cd`: interactive zsh runs `#` lines by default.
print_entry() {
  local title="$1" id="$2" config_dir="$3" worktree_dir chain=""
  printf '## %s\n' "$title"
  printf '```bash\n'
  printf '# CLAUDE_CONFIG_DIR=%s\n' "$(shell_quote "$config_dir")"
  if [[ -n "$target_worktree" ]]; then
    worktree_dir=".claude/worktrees/$target_leaf"
    [[ -z "$target_branch" ]] ||
      printf '# worktree branch: %s\n' "$(shell_quote "$target_branch")"
    printf '# stops when the worktree is gone and this branch exists, because --worktree resets it: %s\n' \
      "$(shell_quote "worktree-$target_leaf")"
    [[ -z "$target_branch" ]] ||
      printf '# to go on, restore the worktree on the branch you want, for example: git worktree add %s %s\n' \
        "$(shell_quote "$worktree_dir")" "$(shell_quote "$target_branch")"
  fi
  [[ -z "$target_worktree$target_is_external" ]] || chain=' &&'
  printf 'cd %s%s\n' "$(shell_quote "$target_dir")" "$chain"
  if [[ -n "$target_worktree" ]]; then
    # `env git` cannot be a function, an alias or a stale hash entry: a git
    # that fails to start would turn `!` into a pass.
    printf '{ [ -e %s ] || ! env git show-ref --verify --quiet %s; } &&\n' \
      "$(shell_quote "$worktree_dir/.git")" \
      "$(shell_quote "refs/heads/worktree-$target_leaf")"
    printf 'claude --worktree %s --resume %s\n' \
      "$(shell_quote "$target_worktree")" "$id"
  else
    printf 'claude --resume %s\n' "$id"
  fi
  printf '```\n'
}

cmd_info() {
  local id config_dir
  id="$(resolve_session_id "$opt_session_id")" || return 1
  resolve_target "$opt_dir" "$id" || return 1
  config_dir="$(claude_config_dir)" || return 1
  printf 'id=%s\ndir=%s\nconfig_dir=%s\n' "$id" "$target_dir" "$config_dir"
  [[ -z "$target_worktree" ]] || printf 'worktree=%s\n' "$target_worktree"
}

cmd_newest() {
  if [[ $# -eq 0 ]]; then
    usage
    return 2
  fi
  local candidate path newest=""
  for candidate in "$@"; do
    path="$(resolve_note_path "$candidate")" || return 1
    if [[ -z "$newest" || "$path" -nt "$newest" ]]; then
      newest="$path"
    fi
  done
  printf '%s\n' "$newest"
}

cmd_add() {
  if [[ $# -ne 2 ]]; then
    usage
    return 2
  fi
  local note title id config_dir heading
  note="$(resolve_note_path "$1")" || return 1
  title="$(clean_title "$2")" || return 1
  id="$(resolve_session_id "$opt_session_id")" || return 1

  if heading="$(parked_heading "$note" "$id")"; then
    printf 'already parked: %s\n' "${heading:-<no heading>}"
    return 0
  fi

  resolve_target "$opt_dir" "$id" || return 1
  config_dir="$(claude_config_dir)" || return 1

  WORK_DIR="$(mktemp -d)"
  print_entry "$title" "$id" "$config_dir" > "$WORK_DIR/entry"
  insert_entry "$note" "$WORK_DIR/entry" > "$WORK_DIR/note"
  if ! parked_heading "$WORK_DIR/note" "$id" >/dev/null; then
    fail "could not build the new content of $note; it is unchanged"
    return 1
  fi
  replace_note_content "$note" "$WORK_DIR/note" || return 1
  printf 'parked: %s\n' "$title"
}

main() {
  trap cleanup EXIT
  # Exit through the EXIT trap, so an interrupted write is reported.
  trap 'exit 130' INT
  trap 'exit 143' TERM

  local original_args=("$@")
  local command="${1:-}"
  [[ $# -gt 0 ]] && shift
  opt_session_id=""
  opt_dir=""
  local positional=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --session-id | --dir)
        if [[ $# -lt 2 || -z "$2" ]]; then
          printf 'session-park: %s needs a value\n' "$1" >&2
          usage
          return 2
        fi
        if [[ "$1" == --dir ]]; then opt_dir="$2"; else opt_session_id="$2"; fi
        shift 2
        ;;
      --)
        shift
        positional+=("$@")
        break
        ;;
      *)
        positional+=("$1")
        shift
        ;;
    esac
  done

  case "$command" in
    info)
      if [[ ${#positional[@]} -ne 0 ]]; then
        usage
        return 2
      fi
      cmd_info
      ;;
    newest)
      cmd_newest ${positional[@]+"${positional[@]}"}
      ;;
    add)
      if [[ ${#positional[@]} -ne 2 ]]; then
        usage
        return 2
      fi
      if [[ -n "${SESSION_PARK_LOCK_HELD:-}" ]]; then
        cmd_add "${positional[@]}"
        return
      fi
      # Run the same command again under the lock, so the lock lives exactly
      # as long as that process and the code needs no fd juggling.
      local note
      note="$(resolve_note_path "${positional[0]}")" || return 1
      run_locked "$note" env SESSION_PARK_LOCK_HELD=1 \
        "$BASH" "${BASH_SOURCE[0]}" "${original_args[@]}"
      ;;
    *)
      usage
      return 2
      ;;
  esac
}

main "$@"
