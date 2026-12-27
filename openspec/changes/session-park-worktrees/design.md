# Design

## Context

See proposal.md for the motivation. The transcript holds records
`{"type":"worktree-state","worktreeSession":{...}}` with the current state:
`originalCwd`, `worktreePath`, `worktreeName` and `worktreeBranch`, or
`worktreeSession: null` when no worktree is bound. The state is written again
many times, so runs of equal records, also of null, are normal. A null record
does not prove that the session left: an exit writes one too, and a plain
resume from inside the worktree then works there with no new record. These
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
| `--resume ID` from inside an external worktree, with a live record | works |

The live record of the external case was written by hand into a scratch
transcript: entry into an external worktree needs an interactive
confirmation.

`--worktree N --resume ID` from inside the worktree records the worktree itself as
`originalCwd`. A start in a subdirectory records that subdirectory.

## Goals / Non-Goals

**Goals:** an entry whose commands work as pasted, also after Claude removed
a clean worktree on exit.

**Non-Goals:**
- An update of an entry that is already in the note.
- A finished session parked through `--session-id`. Exit writes a null
  record, so such a session is treated as one that left its worktree.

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
4. **Warn about the branch reset in a comment.** A shell guard would stop the
   data loss, but would also stop the common, harmless case, where Claude
   removed a clean worktree with its branch. The fixed text
   holds no shell syntax, and values go through `shell_quote`: interactive zsh
   runs `#` lines by default.
5. **Read the branch with `git`, else from the record.** The record keeps the
   branch at entry and goes stale after `git switch`.
   `git` is asked only when its top level is the worktree path itself: in a
   leftover plain directory it would answer for the checkout.
6. **Filter lines before `jq` parses them**, and parse line by line, so that
   a large transcript stays fast and a torn last line does no harm. Control characters are
   rejected inside `jq`, because command substitution drops trailing
   newlines.

## Risks / Trade-offs

- [Claude Code changes the record format] → A transcript without usable
  records gives today's entry.
- [The user removes a worktree, keeps its branch, and runs the entry] → The
  comment names the branch at risk. The commits stay in the reflog.
