# Design

## Context

See proposal.md for the motivation. The transcript holds records
`{"type":"worktree-state","worktreeSession":{...}}` with the current state:
`originalCwd`, `worktreePath`, `worktreeName` and `worktreeBranch`, or
`worktreeSession: null` when no worktree is bound. The state is written again
many times, so runs of equal records, also of null, are normal. A null record
does not prove that the session left: an exit writes one too, with no working
directory after it, and a plain resume from inside the worktree then works there with no new record. These
records are not a documented interface.

Behaviour measured with Claude Code 2.1.358 in scratch repositories:

| Command | Result |
|---|---|
| `--worktree N --resume ID` from the checkout, worktree exists | returns to it, commits kept, also with another branch checked out |
| the same, worktree deleted | makes the worktree again, resumes the session |
| the same, worktree deleted, branch with commits kept | as above, and `worktree-N` is reset: its commits leave the branch |
| `--resume ID` from the checkout, after a resume from inside the worktree | refused, exit 1 |
| `--resume ID` from inside a worktree under `.claude/worktrees/` | works |
| `--worktree N --resume ID` from the checkout, record names the worktree as `originalCwd` | works |
| `--worktree N --resume ID` after `git worktree remove` and `git worktree add .claude/worktrees/N <branch>`, for `worktree-N` and for another branch | works, commits kept |
| `--resume ID` from inside an external worktree, with a live or a null record | works |

The records of the external case were written by hand into a scratch
transcript: entry into an external worktree needs an interactive
confirmation.

`--worktree N --resume ID` from inside the worktree records the worktree itself as
`originalCwd`. A start in a subdirectory records that subdirectory.

## Goals / Non-Goals

**Goals:** an entry whose commands work as pasted, also after Claude removed
a clean worktree on exit.

**Non-Goals:**
- An update of an entry that is already in the note.
- Worktrees made by a `WorktreeCreate` hook at a place that is not under the
  project, such as `$HOME/.claude/worktrees/`.

## Architecture decision

**Proceed.** `plugins/session-park/skills/session-park/scripts/session-park.sh`
already isolates the transcript lookup (`transcript_start_dir`), the
directory choice (`resolve_session_dir`) and the entry text (`cmd_add`). The
worktree lookup fits between them. The transcript search inside
`transcript_start_dir` moves to a helper that both lookups call; that is part
of the same edit and needs no refactor first.

## Abstractions this change touches

No abstraction shared between components. Inside the script,
`resolve_session_dir` serves `info` and `add`: **extend it**, so that both
commands use one resolved target. The script is self-contained, as `CLAUDE.md` ("Plugin layout and
paths") requires, and shares no code with other plugins. The change keeps
that layout.

## Decisions

1. **Use the last record, not `cwd`.** The first `cwd` is wrong after a move,
   and the last `cwd` follows every `cd`.
2. **`--worktree` form for `.claude/worktrees/`.** `cd <worktree>` plus plain
   resume fails when the worktree is gone. The documented form works in every
   measured case.
3. **Take the checkout from the worktree path**, by removing
   `/.claude/worktrees/<directory>`. `originalCwd` can be the worktree itself.
   For a session that left, `originalCwd` stays in use unless it is inside
   the worktree that was left: it can be a different worktree.
4. **Stop before a branch reset.** The entry for a worktree `foo` whose
   branch is `other` is:

   ```bash
   # CLAUDE_CONFIG_DIR=/path/to/.claude
   # worktree branch: other
   # stops when the worktree is gone and this branch exists, because --worktree resets it: worktree-foo
   # to go on, restore the worktree on the branch you want, for example: git worktree add .claude/worktrees/foo other
   cd /work/project &&
   { [ -e .claude/worktrees/foo/.git ] || ! env git show-ref --verify --quiet refs/heads/worktree-foo; } &&
   claude --worktree foo --resume ID
   ```

   - The guard is always written and runs at paste time. It stops only when
     the worktree is gone and the branch exists. When Claude removes a clean
     worktree it removes the branch too, so that case passes.
   - It tests `.git`, not the directory: `git worktree add` with a forced
     branch moves the branch before it checks the path, so a leftover plain
     directory gives no protection.
   - `env git` passes over functions, aliases and stale shell hashes. With a
     stale hash plain `git` exits 127, and `!` would turn that into a pass.
   - A git error lets `claude` run: without a usable repository there is no
     branch to reset.
   - Every derived word is quoted as a whole with `shell_quote`. The fixed
     comment text holds no shell syntax: interactive zsh runs `#` lines by
     default. The comments stand above `cd`, because a `#` line inside the
     `&&` chain breaks it there.
   - Rejected: a comment alone, because it cannot interrupt a paste; a printed
     message, because it needs an `if` or also prints when `claude` fails.
5. **Read the branch with `git`, else from the record.** The record keeps the
   branch at entry and goes stale after `git switch`.
   `git` is asked only when its top level is the worktree path itself: in a
   leftover plain directory it would answer for the checkout.
6. **Filter lines before `jq` parses them**, and parse line by line, so that
   a large transcript stays fast and a torn last line does no harm. Control characters are
   rejected inside `jq`, because command substitution drops trailing
   newlines.
7. **Decide "left" by the first null record.** After the last worktree record,
   take the first null and then the last `cwd` recorded after it. None, or one
   inside the worktree, means the session is or ended in it. The last null is
   the wrong point: nulls repeat, also at the end of a session that left.

## Risks / Trade-offs

- [Claude Code changes the record format] → A transcript without usable
  records gives today's entry.
- [The user removes a worktree and keeps its branch] → The entry stops. The
  user restores the worktree or deletes the branch.
- [The user chose "remove" at exit] → It looks the same as a clean worktree
  that Claude removed: the entry makes a new worktree.
- [The worktree directory and its `.git` file exist but the git metadata was
  pruned] → The guard passes. Not examined.
- [A `WorktreeCreate` hook puts worktrees under `$HOME/.claude/worktrees/`] →
  The entry names `$HOME` as the checkout. Park with `--dir`, or run the
  resume command from the project.
