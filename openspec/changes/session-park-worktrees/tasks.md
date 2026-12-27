# Tasks

## 1. Resume target

- [ ] 1.1 Read the last worktree record in `session-park.sh` and choose the
  directory and worktree name for each case of the spec; verify with `info`
  tests for: no record, active, moved, resumed from inside, slash in the
  name, external, left, `--dir`, and a torn last line
- [ ] 1.2 Write the `--worktree` command and its two comments in `add`;
  verify with `add` tests for the full entry text, a branch changed in a real
  git worktree, a missing worktree, a path with a space, and a name with a
  newline that leaves the note unchanged
- [ ] 1.3 Update the script header, the entry format and script reference in
  `SKILL.md`, and the session-park section of `README.md`; verify that they
  describe the `--worktree` entry and the `worktree=` line of `info`

## 2. Integration check

- [ ] 2.1 Run `tests/session-park_test.sh` and `shellcheck` on the script and
  the test; verify that both exit 0
- [ ] 2.2 Run `session-park.sh info` for a live session in a worktree; verify
  that it prints the checkout and the worktree name
