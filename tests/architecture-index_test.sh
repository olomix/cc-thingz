#!/usr/bin/env bash
# Unit tests for the architecture-index skill of the opsx-flow plugin. Pure
# bash, no framework.
# Run: tests/architecture-index_test.sh  (exits non-zero on first failure)
#
# Every project the script reads or writes is a throwaway folder in a temp
# dir, so no test touches this repository's own files.
# shellcheck disable=SC2016  # the backticks in the test data are Markdown
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PLUGIN_DIR="$REPO_ROOT/plugins/opsx-flow"
SKILL_DIR="$PLUGIN_DIR/skills/architecture-index"
AI="$PLUGIN_DIR/scripts/architecture-index.sh"
MARKETPLACE="$REPO_ROOT/.claude-plugin/marketplace.json"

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

lacks() {
  ! contains "$@"
}

# no_home_paths <path...> : true when no existing path holds a home
# directory path. A path that does not exist yet is skipped, so grep's
# error status cannot pass for a clean result.
no_home_paths() {
  local path rc
  for path in "$@"; do
    [[ -e $path ]] || continue
    rc=0
    grep -rnE '/Users/|/home/' "$path" >/dev/null || rc=$?
    [[ $rc -eq 1 ]] || return 1
  done
}

frontmatter() {
  awk 'NR==1 && $0!="---"{exit} NR==1{next} $0=="---"{exit} {print}' "$1"
}

# flat : stdin as one line, so a phrase that wraps in the file still matches.
flat() {
  tr '\n' ' ' | tr -s ' '
}

# status_of <command...> : echo the command's exit status, output discarded.
status_of() {
  local rc=0
  "$@" >/dev/null 2>&1 || rc=$?
  echo "$rc"
}

# make_project : a temp project in $P with a source file and no index.
make_project() {
  TMP="$(mktemp -d)"
  P="$TMP/project"
  mkdir -p "$P/docs" "$P/lib"
  : >"$P/lib/cache.sh"
  : >"$P/lib/log.sh"
}

# write_index <body> : docs/architecture.md with the shipped header, the
# "## Index" heading and the body.
write_index() {
  {
    "$AI" header
    printf '## Index\n\n%s\n' "$1"
  } >"$P/docs/architecture.md"
}

CACHE_ENTRY='### Cache
- Location: `lib/cache.sh`
- Use for: all cached values.
- Rule: Do not write cache files directly.
'

# --- Tests: manifests and skill text ------------------------------------------

test_manifests() {
  local f="$PLUGIN_DIR/.claude-plugin/plugin.json"
  assert "plugin.json parses" jq empty "$f"
  assert_eq "the skill ships in the opsx-flow plugin" "opsx-flow" "$(jq -r .name "$f")"
  assert "the plugin's description names the index skill" \
    contains 'architecture-index' "$(jq -r .description "$f")"
  assert "the marketplace entry of opsx-flow names the index" \
    contains 'docs/architecture.md' \
    "$(jq -r '.plugins[] | select(.name == "opsx-flow") | .description' "$MARKETPLACE")"
  assert_eq "the marketplace lists no architecture-index plugin" "0" \
    "$(jq '[.plugins[] | select(.name == "architecture-index")] | length' "$MARKETPLACE")"
  assert "the folder of the retired plugin is gone" test ! -e "$REPO_ROOT/plugins/architecture-index"
  assert "the plugin holds the opsx-flow skill" test -f "$PLUGIN_DIR/skills/opsx-flow/SKILL.md"
  assert "the plugin holds the architecture-index skill" test -f "$SKILL_DIR/SKILL.md"
  assert_eq "one copy of the script exists" "1" \
    "$(find "$REPO_ROOT/plugins" -name 'architecture-index.sh' | wc -l | tr -d ' ')"
  assert "the header and the pointer are beside the scripts folder" \
    test -f "$PLUGIN_DIR/assets/header.md" -a -f "$PLUGIN_DIR/assets/pointer.md"
  # The repository is public: no home paths in what the plugin ships.
  assert "no home directory paths in the plugin" no_home_paths "$PLUGIN_DIR"
}

# shellcheck disable=SC2016  # the backticks below are Markdown, not shell
test_skill() {
  local f="$SKILL_DIR/SKILL.md" text header pointer
  text="$(flat <"$f")"
  assert_eq "skill name matches the directory" "architecture-index" \
    "$(frontmatter "$f" | awk -F': *' '/^name:/{print $2}')"
  assert "skill has a description" grep -q '^description:' <(frontmatter "$f")
  assert "skill reaches the script through CLAUDE_PLUGIN_ROOT" \
    contains "\${CLAUDE_PLUGIN_ROOT}/scripts/architecture-index.sh" "$text"
  assert "skill names no path through its own folder" lacks 'CLAUDE_SKILL_DIR' "$text"
  assert "the script is executable" test -x "$AI"
  for part in '### 1. No index' '### 2. A document without the section' \
    '### 3. An index exists' '### 4. Pointers, once the project has an index'; do
    assert "the skill has the part: $part" grep -qF "$part" "$f"
  done
  assert "the first run covers the whole repository" \
    contains 'Search the whole repository, not only the files of the current work' "$text"
  assert "the user confirms the list before the file is written" \
    contains 'Show the user the proposed entries and ask whether to write the file' "$text"
  assert "nothing shared or a no writes nothing" \
    contains 'Write no file, no pointer and no context line' "$text"
  assert "an existing document is edited only after a question" \
    contains 'Ask before any edit' "$text"
  assert "an existing document keeps its lines" contains 'change no other line' "$text"
  assert "a section that is not this index is left alone" \
    contains 'do not rewrite the section and do not do part 4' "$text"
  assert "a declined section writes nothing" contains 'After a no: stop, as in part 1. Write nothing' "$text"
  assert "the index holds only shared code" \
    contains 'Only code that more than one part of the project uses, or must use' "$text"
  assert "a later run judges the rules" contains 'does the rule still hold?' "$text"
  assert "a later run looks for missing entries" \
    contains 'look for shared abstractions that have no entry' "$text"
  assert "the index changes only after a yes" \
    contains 'Change the index only after the user confirms' "$text"
  assert "pointers need an index" \
    contains 'Do this part only when `ai.sh check` exits 0 or 1' "$text"
  assert "an instruction file is never created" contains 'Never create one' "$text"
  assert "a hand-written mention is shown and asked about" \
    contains 'Show the user the printed lines and ask whether to add the pointer too' "$text"
  assert "only the active context counts" \
    contains 'Only the active `context` value counts' "$text"
  assert "the other settings stay" contains 'keep every other setting' "$text"
  assert "the context is checked where a proposer gets it" \
    contains 'openspec instructions proposal --change <any change> --json' "$text"
  assert "a project without OpenSpec needs nothing" \
    contains 'A project without `openspec/` needs nothing here' "$text"

  header="$("$AI" header)"
  assert "the header says what the file is" contains '# Architecture index' "$header"
  assert "the header says how to use it" contains '## How to use it' "$header"
  assert "the header says when to change it" \
    contains 'Change it in the same commit that:' "$header"
  assert "the header names the three kinds of change" \
    contains 'removes an entry, or removes the last use of a part of one' "$header"
  assert "the header says what belongs in it" \
    contains 'Only code that more than one part of the project uses, or must use' "$header"
  assert "the header ends before the index" lacks '## Index' "$header"
  pointer="$(cat "$PLUGIN_DIR/assets/pointer.md")"
  assert "the pointer names the index" contains 'docs/architecture.md' "$pointer"
  assert "the pointer says when to read it" contains 'Read it before you add code' "$(flat <<<"$pointer")"
  assert "the pointer says when to update it" \
    contains 'Update it in the same commit' "$(flat <<<"$pointer")"
}

# --- Tests: entries and check -------------------------------------------------

test_check() {
  local out rc
  make_project

  assert_eq "no file: check exits 2" "2" "$(status_of "$AI" -C "$P" check)"
  assert_eq "no file: entries exits 2" "2" "$(status_of "$AI" -C "$P" entries)"
  out="$("$AI" -C "$P" check 2>&1)" || true
  assert "no file: check says so" contains 'docs/architecture.md does not exist' "$out"

  printf '# Architecture\n\nA hand-written text.\n' >"$P/docs/architecture.md"
  assert_eq "a document without the section: check exits 2" "2" "$(status_of "$AI" -C "$P" check)"
  out="$("$AI" -C "$P" check 2>&1)" || true
  assert "a document without the section: check says so" contains 'has no "## Index" section' "$out"
  assert_eq "a document without the section: entries exits 2" "2" "$(status_of "$AI" -C "$P" entries)"

  write_index "$CACHE_ENTRY"
  assert_eq "a current index: check exits 0" "0" "$(status_of "$AI" -C "$P" check)"
  assert_eq "a current index: one entry with its path" $'Cache\tlib/cache.sh' "$("$AI" -C "$P" entries)"
  assert_eq "a current index: entries exits 0" "0" "$(status_of "$AI" -C "$P" entries)"
  assert "a current index: check says current" contains 'current:' "$("$AI" -C "$P" check)"

  write_index "$CACHE_ENTRY"'
### Log
- Location: `lib/log.sh`, `lib/gone.sh`
- Rule: Use it.
'
  rc=0
  out="$("$AI" -C "$P" check)" || rc=$?
  assert_eq "a missing path: check exits 1" "1" "$rc"
  assert_eq "a missing path: the entry and the path are named" 'missing: Log: lib/gone.sh' "$out"
  assert_eq "two paths on one line are two rows" "3" "$("$AI" -C "$P" entries | wc -l | tr -d ' ')"

  write_index '### Bare
- Use for: something.
- Rule: Use it.
'
  rc=0
  out="$("$AI" -C "$P" check)" || rc=$?
  assert_eq "an entry without a location: check exits 1" "1" "$rc"
  assert_eq "an entry without a location is named" 'no location: Bare' "$out"
  assert_eq "entries prints such an entry with an empty path" $'Bare\t' "$("$AI" -C "$P" entries)"

  write_index '### Loose
- Location: somewhere in lib
- Rule: Use it.
'
  rc=0
  out="$("$AI" -C "$P" check)" || rc=$?
  assert_eq "a location line without a path: check exits 1" "1" "$rc"
  assert_eq "a location line without a path is named" 'no path: Loose' "$out"

  # The index ends at the next "## " heading.
  write_index "$CACHE_ENTRY"'
## Notes

### Not an entry
- Location: `lib/nowhere.sh`
'
  assert_eq "a later section is not part of the index" "0" "$(status_of "$AI" -C "$P" check)"
  assert "a later section is not counted" contains '(1 entries)' "$("$AI" -C "$P" check)"
  assert_eq "a later section adds no entry" $'Cache\tlib/cache.sh' "$("$AI" -C "$P" entries)"

  # A location can be a folder.
  write_index '### Lib
- Location: `lib/`
- Rule: Use it.
'
  assert_eq "a folder is a valid location" "0" "$(status_of "$AI" -C "$P" check)"

  # CRLF line endings.
  write_index "$CACHE_ENTRY"
  sed -i.bak $'s/$/\r/' "$P/docs/architecture.md" && rm "$P/docs/architecture.md.bak"
  assert_eq "an index with CRLF line endings is current" "0" "$(status_of "$AI" -C "$P" check)"
  assert_eq "its entry and path are read without the carriage return" $'Cache\tlib/cache.sh' \
    "$("$AI" -C "$P" entries)"

  assert_eq "an unknown command is an error" "64" "$(status_of "$AI" -C "$P" nope)"
  rm -rf "$TMP"
}

# --- Tests: pointers ----------------------------------------------------------

# pointer_count <file> : how often the file holds the pointer's heading.
pointer_count() {
  grep -c '^## Shared abstractions$' "$1" || true
}

test_pointers() {
  local out before
  make_project
  write_index "$CACHE_ENTRY"

  # Both files absent.
  out="$("$AI" -C "$P" pointers)"
  assert "an absent CLAUDE.md is reported" contains 'CLAUDE.md: absent' "$out"
  assert "an absent AGENTS.md is reported" contains 'AGENTS.md: absent' "$out"
  assert "no OpenSpec is reported, with no error" contains 'openspec/config.yaml: absent' "$out"
  "$AI" -C "$P" pointers --write >/dev/null
  assert "an absent file is not created" test ! -e "$P/CLAUDE.md" -a ! -e "$P/AGENTS.md"

  # Both files exist.
  echo '# Claude' >"$P/CLAUDE.md"
  echo '# Agents' >"$P/AGENTS.md"
  out="$("$AI" -C "$P" pointers)"
  assert "a file with no pointer is reported" contains 'CLAUDE.md: names nothing, in CLAUDE.md' "$out"
  assert_eq "a report writes nothing" "0" "$(pointer_count "$P/CLAUDE.md")"
  "$AI" -C "$P" pointers --write >/dev/null
  assert_eq "CLAUDE.md gets the pointer once" "1" "$(pointer_count "$P/CLAUDE.md")"
  assert_eq "AGENTS.md gets the pointer once" "1" "$(pointer_count "$P/AGENTS.md")"
  assert "the pointer names the index" grep -qF 'docs/architecture.md' "$P/CLAUDE.md"
  assert "the first line of the file is kept" grep -qx '# Claude' "$P/CLAUDE.md"
  before="$(cat "$P/CLAUDE.md" "$P/AGENTS.md")"
  out="$("$AI" -C "$P" pointers --write)"
  assert_eq "a second run changes nothing" "$before" "$(cat "$P/CLAUDE.md" "$P/AGENTS.md")"
  assert "a second run reports the pointer" contains 'CLAUDE.md: holds the pointer' "$out"

  # AGENTS.md is a link to CLAUDE.md: one real file, one pointer.
  rm "$P/AGENTS.md"
  echo '# Claude' >"$P/CLAUDE.md"
  ln -s CLAUDE.md "$P/AGENTS.md"
  out="$("$AI" -C "$P" pointers)"
  assert "a link is reported with its real file" contains 'AGENTS.md: names nothing, in CLAUDE.md' "$out"
  "$AI" -C "$P" pointers --write >/dev/null
  assert_eq "a shared file gets one pointer" "1" "$(pointer_count "$P/CLAUDE.md")"
  assert "the link is still a link" test -L "$P/AGENTS.md"
  out="$("$AI" -C "$P" pointers)"
  assert "both names report the pointer of the one file" \
    contains 'AGENTS.md: holds the pointer, in CLAUDE.md' "$out"

  # A link into a subfolder of the repository.
  rm "$P/AGENTS.md"
  mkdir -p "$P/.config"
  echo '# Agents' >"$P/.config/agents.md"
  ln -s .config/agents.md "$P/AGENTS.md"
  "$AI" -C "$P" pointers --write >/dev/null
  assert_eq "the target of a link gets the pointer" "1" "$(pointer_count "$P/.config/agents.md")"
  assert "that link is still a link" test -L "$P/AGENTS.md"

  # A broken link.
  rm "$P/AGENTS.md"
  ln -s missing.md "$P/AGENTS.md"
  out="$("$AI" -C "$P" pointers --write)"
  assert "a broken link is reported" contains 'AGENTS.md: broken link to missing.md' "$out"
  assert "a broken link creates no file" test ! -e "$P/missing.md"

  # A link out of the repository.
  rm "$P/AGENTS.md"
  echo '# Elsewhere' >"$TMP/outside.md"
  ln -s "$TMP/outside.md" "$P/AGENTS.md"
  out="$("$AI" -C "$P" pointers --write)"
  assert "a link out of the repository is reported" contains 'AGENTS.md: link out of the repository' "$out"
  assert_eq "a file outside the repository is not written" "# Elsewhere" "$(cat "$TMP/outside.md")"
  rm "$P/AGENTS.md"

  # A hand-written mention of the path.
  printf '# Claude\n\nSee docs/architecture.md for the big picture.\n' >"$P/CLAUDE.md"
  out="$("$AI" -C "$P" pointers)"
  assert "a mention is not the pointer" contains 'CLAUDE.md: names the path only, in CLAUDE.md' "$out"
  assert "the mentioning line is shown" contains '3:See docs/architecture.md for the big picture.' "$out"
  "$AI" -C "$P" pointers --write >/dev/null
  assert_eq "a plain write leaves a mention alone" "0" "$(pointer_count "$P/CLAUDE.md")"
  "$AI" -C "$P" pointers --write CLAUDE.md >/dev/null
  assert_eq "a named file with a mention gets the pointer" "1" "$(pointer_count "$P/CLAUDE.md")"

  # Two names of one file that only mentions the path: the named one decides,
  # whichever of the two it is.
  printf '# Claude\n\nSee docs/architecture.md.\n' >"$P/CLAUDE.md"
  ln -s CLAUDE.md "$P/AGENTS.md"
  "$AI" -C "$P" pointers --write AGENTS.md >/dev/null
  assert_eq "the second name of a shared file with a mention can be named" "1" \
    "$(pointer_count "$P/CLAUDE.md")"
  "$AI" -C "$P" pointers --write CLAUDE.md AGENTS.md >/dev/null
  assert_eq "naming both names of a shared file writes once" "1" "$(pointer_count "$P/CLAUDE.md")"
  rm "$P/AGENTS.md"

  # A cycle of links ends, and is reported as broken.
  rm "$P/CLAUDE.md"
  ln -s AGENTS.md "$P/CLAUDE.md"
  ln -s CLAUDE.md "$P/AGENTS.md"
  out="$("$AI" -C "$P" pointers --write)"
  assert "a cycle of links is reported as broken" contains 'CLAUDE.md: broken link to AGENTS.md' "$out"
  rm "$P/CLAUDE.md" "$P/AGENTS.md"

  # A link whose target goes through a linked folder and "..": the real
  # file is the one the system opens, not the one the text suggests.
  mkdir -p "$P/docs/shared"
  ln -s docs/shared "$P/shared"
  echo '# Real' >"$P/docs/README.md"
  echo '# Wrong' >"$P/README.md"
  ln -s shared/../README.md "$P/CLAUDE.md"
  "$AI" -C "$P" pointers --write >/dev/null
  assert_eq "the pointer goes into the file the link really opens" "1" "$(pointer_count "$P/docs/README.md")"
  assert_eq "the file of the same name in the root is not written" "# Wrong" "$(cat "$P/README.md")"
  rm "$P/CLAUDE.md" "$P/shared" "$P/README.md"

  # A pointer in a file with CRLF line endings is recognized.
  { printf '# Claude\n\n'; cat "$PLUGIN_DIR/assets/pointer.md"; } | sed $'s/$/\r/' >"$P/CLAUDE.md"
  out="$("$AI" -C "$P" pointers)"
  assert "a pointer with CRLF line endings is the pointer" \
    contains 'CLAUDE.md: holds the pointer' "$out"

  # The heading alone, over other text, is not the pointer.
  printf '# Claude\n\n## Shared abstractions\n\nWe like them.\n\n## Other\n\ndocs/architecture.md\n' >"$P/CLAUDE.md"
  out="$("$AI" -C "$P" pointers)"
  assert "a heading without the path under it is not the pointer" \
    contains 'CLAUDE.md: names the path only' "$out"

  # OpenSpec.
  mkdir -p "$P/openspec"
  printf 'schema: spec-driven\n' >"$P/openspec/config.yaml"
  out="$("$AI" -C "$P" pointers)"
  assert "a config without the path is reported" \
    contains 'openspec/config.yaml: does not mention the path' "$out"
  printf 'schema: spec-driven\n# context: |\n#   Read docs/architecture.md\n' >"$P/openspec/config.yaml"
  out="$("$AI" -C "$P" pointers)"
  assert "a config that mentions the path asks for a look at the active context" \
    contains 'openspec/config.yaml: mentions the path; check that it is in the active context' "$out"
  assert "the mentioning line of the config is shown" contains '3:#   Read docs/architecture.md' "$out"
  before="$(cat "$P/openspec/config.yaml")"
  "$AI" -C "$P" pointers --write >/dev/null
  assert_eq "the script never edits the config" "$before" "$(cat "$P/openspec/config.yaml")"

  # No index: nothing to point at.
  rm "$P/docs/architecture.md"
  echo '# Claude' >"$P/CLAUDE.md"
  assert_eq "without an index the write exits 2" "2" "$(status_of "$AI" -C "$P" pointers --write)"
  assert_eq "without an index nothing is written" "# Claude" "$(cat "$P/CLAUDE.md")"
  assert_eq "without an index the report still works" "0" "$(status_of "$AI" -C "$P" pointers)"
  printf '# Architecture\n' >"$P/docs/architecture.md"
  assert_eq "a document without the section is no index for the write" "2" \
    "$(status_of "$AI" -C "$P" pointers --write)"
  rm -rf "$TMP"
}

# --- Runner -------------------------------------------------------------------

main() {
  test_manifests
  test_skill
  test_check
  test_pointers

  printf '\nAll %d assertions passed.\n' "$PASS_COUNT"
}

main "$@"
