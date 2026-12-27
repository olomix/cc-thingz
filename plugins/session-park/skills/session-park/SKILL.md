---
name: session-park
description: >-
  Park the current Claude Code session so it can be resumed later: add its
  directory and `claude --resume <id>` command to the top of the user's
  FSNotes note that lists unfinished Claude sessions, unless the session is
  already there. Use when the user says "park this session", "save this
  session for later", "add this to my unfinished sessions", or wants to stop
  now and come back to this work. Needs the `fsnotes` plugin.
allowed-tools: Bash, Read, Write, Skill, Task
---

You record the current session in the user's note of unfinished Claude
sessions. The note is a list of entries, newest first, each in this shape:

````
## <short title>
```bash
# CLAUDE_CONFIG_DIR=<Claude config directory of the session>
cd <directory the session started in>
claude --resume <session ID>
```
````

For a session in a worktree under `<checkout>/.claude/worktrees/` the block is:

````
```bash
# CLAUDE_CONFIG_DIR=<Claude config directory of the session>
# worktree branch: <branch>
# stops when the worktree is gone and this branch exists, because --worktree resets it: worktree-<directory>
# to go on, restore the worktree on the branch you want, for example: git worktree add .claude/worktrees/<directory> <branch>
cd <checkout> &&
{ [ -e .claude/worktrees/<directory>/.git ] || ! env git show-ref --verify --quiet refs/heads/worktree-<directory>; } &&
claude --worktree <name> --resume <session ID>
```
````

For any other git worktree it is `cd <worktree> &&` and
`claude --resume <session ID>`. A session that left its worktree gets the first
form, with the directory it entered the worktree from, or the main checkout
when that directory is inside the worktree.

The check for an existing entry and the insert are done by a deterministic
script, `P` below, in this skill's directory:

```sh
P="${CLAUDE_SKILL_DIR}/scripts/session-park.sh"
"$P" <command> <args...>
```

The script finds the session ID (`CLAUDE_CODE_SESSION_ID`), the start
directory or the worktree of the session (from the session transcript) and the
Claude config directory by itself. Do not work them out by hand and do not edit the note
yourself to add the entry.

## Steps

1. **Find the note with the `fsnotes` skill.** Invoke the `fsnotes:fsnotes`
   skill and follow its search playbook: a `title` search for `unfinished claude sessions`. If the
   user named a different note, search for that one instead.

   A search hit is `relative/path:line:text`. The note path is the part
   before `:line:text`, relative to the notes directory, not to your shell's
   directory. Pass every candidate path to `newest`; it prints the absolute
   path of the most recently modified one, which is the note to use:

   ```sh
   "$P" newest '<path>' ['<path>'...]
   ```

   Write an apostrophe inside a single-quoted path as `'\''`
   (`'Team'\''s sessions.markdown'`).

   - **No hit for a note the user named:** stop and ask. Do not fall back to
     another note and do not create one.
   - **No hit for the default title:** try a `text` search for
     `--resume`. Use a hit only if the note is clearly a list of
     sessions, not a note that mentions the command in passing. If there is
     still no list, create one with the `fsnotes` create playbook: title
     `Unfinished Claude sessions`, body just the `# Unfinished Claude sessions`
     line. Tell the user you created it.
2. **Write a title.** A few words that say what this session is about, under
   one line, specific enough to recognise in a long list (for example
   `billing: retry webhook deliveries`). If the list prefixes titles with a
   project name, do the same. Use no backticks, quotes or `$` in it.
3. **Park the session.** Put both arguments in single quotes, so the shell
   expands nothing inside them:

   ```sh
   "$P" add '<note-path>' '<title>'
   ```

   `<note-path>` is the path that `newest` printed, or the path the `fsnotes`
   create playbook returned; an apostrophe in it is written as `'\''`.
4. **Report the result** in one line, with an `fsnotes://` link to the note
   built by the `fsnotes` skill's link script:
   - `parked: <title>` — the entry is now at the top of the note.
   - `already parked: <heading>` — the note already holds this session; it
     was not changed. Say under which heading it is.

## Script reference

- `session-park.sh add [--session-id ID] [--dir DIR] <note-path> <title>` —
  add the entry below the note's `# Title` line unless the note already
  holds the session ID. Never writes a second entry for the same session.
- `session-park.sh newest <note-path>...` — print the absolute path of the
  most recently modified of the given notes.
- `session-park.sh info [--session-id ID] [--dir DIR]` — print `id=…`,
  `dir=…` and `config_dir=…`, and `worktree=…` when the entry uses
  `claude --worktree`, without touching any note; use it to answer
  "what is this session's ID?".

`--dir` also turns the worktree lookup off: the entry is then `cd DIR` and
plain `claude --resume`. For a session parked from another session, pass its
ID with `--session-id`; an ended session counts as still in its worktree.

A relative `<note-path>` is resolved against the notes directory only, never
against the current directory.

Exit codes: 0 ok (parked or already parked), 1 runtime error (no session ID,
note not found, note not written), 2 usage error.

If the script reports that `CLAUDE_CODE_SESSION_ID` is unset, pass the ID
with `--session-id`; this session's ID is `${CLAUDE_SESSION_ID}`. If it warns
that it is `using the current directory`, the line before says why (no `jq`,
no transcript, or no directory in the transcript): pass `--dir` with the
directory the session started in when you know it differs. If it reports
that the note may be incomplete, give the user the backup path it printed
and stop.
