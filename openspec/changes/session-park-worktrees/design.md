# Design

## Context

See proposal.md for the motivation. The transcript holds records
`{"type":"worktree-state","worktreeSession":{...}}`: one for each entry into
a worktree (`originalCwd`, `worktreePath`, `worktreeName`,
`worktreeBranch`), and one with `worktreeSession: null` when the session
leaves it. These records are not a documented interface.

Behaviour measured with Claude Code 2.1.358 in scratch repositories:

| Command | Result |
|---|---|
| `--worktree N --resume ID` from the checkout, worktree exists | returns to it, commits kept, also with another branch checked out |
| the same, worktree deleted | makes the worktree again, resumes the session |
| the same, worktree deleted, branch with commits kept | as above, and `worktree-N` is reset: its commits leave the branch |
| `--resume ID` from the checkout, after a resume from inside the worktree | refused, exit 1 |
| `--resume ID` from inside a worktree | works |

A resume from inside the worktree records the worktree itself as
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

None. The script is self-contained, as `CLAUDE.md` ("Plugin layout and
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
   removed a clean worktree with its branch. The comments hold no quotes,
   parentheses or semicolons: interactive zsh runs `#` lines by default.
5. **Read the branch with `git`, else from the record.** The record keeps the
   branch at entry and goes stale after `git switch`.
6. **Filter lines before `jq` parses them**, and parse line by line, so that
   a large transcript stays fast and a torn last line does no harm.

## Risks / Trade-offs

- [Claude Code changes the record format] → A transcript without usable
  records gives today's entry.
- [The user removes a worktree, keeps its branch, and runs the entry] → The
  comment names the branch at risk. The commits stay in the reflog.
