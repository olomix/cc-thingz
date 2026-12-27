# Proposal

## Why

A session that ran in a Claude Code worktree is parked with the first
directory of its transcript and a plain `claude --resume <id>`. That entry
names a wrong or deleted directory when the session moved between worktrees,
omits the worktree when the session entered it later, and fails when Claude
removed the worktree on exit. Claude itself prints
`claude --worktree <name> --resume <id>` for a kept worktree.

## What Changes

- An entry for a session that is in a worktree under `.claude/worktrees/`
  changes to the main checkout and resumes with
  `claude --worktree <name> --resume <id>`. A comment gives the branch. The
  entry stops when the worktree is gone and its branch still exists, because
  `--worktree` would reset that branch.
- The same holds for a session that already ended in its worktree.
- An entry for a session that is in a git worktree at any other place
  changes to that worktree and resumes with plain `claude --resume <id>`.
- An entry for a session that left its worktree changes to the directory the
  session entered the worktree from.
- `info` also prints the worktree name when the entry uses `--worktree`.
- A session that never used a worktree gets the same entry as today.

Out of scope: a change to an entry that is already in the note.

## Capabilities

### New Capabilities
- `session-park`: what a parked-session entry holds, so that its commands
  return the user to the session and its working directory.

### Modified Capabilities

None.

## Impact

- `plugins/session-park/skills/session-park/scripts/session-park.sh`
- `plugins/session-park/skills/session-park/SKILL.md`
- `tests/session-park_test.sh`
- the session-park section of `README.md`
- No new dependency: `jq` is already used, and `git` is optional.
