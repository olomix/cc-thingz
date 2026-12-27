# Tasks

## 1. Resume target

- [ ] 1.1 Read the last worktree record in `session-park.sh` and choose the
  directory and worktree name for each case of the spec; verify with `info`
  tests for: no record, active, moved, resumed from inside, slash in the
  name, external, nested path, and,
  each with one and with several null records, ended, continued inside and
  left (also with a null record at the very end, and with an original directory
  inside the left worktree and in a different one), `--dir`, and a torn last line
- [ ] 1.2 Write the guarded `--worktree` command and its three comments in
  `add`, and the `cd ... &&` form for an external worktree;
  verify with `add` tests for the full entry text, a changed branch, a
  detached HEAD and a branch `topic$(date)` in a real git worktree, a plain
  directory at the worktree path, a missing worktree, a missing checkout, a
  path with a space, the characters of the fixed comment text, and a name
  with a newline, a path with a tab and a first `cwd` that ends with a newline,
  each with exit status 1 and an unchanged note; also for an ended session in
  a Claude worktree and in an external one, and for a record without a branch
- [ ] 1.3 Run the generated block with a stub `claude` in a real git
  repository; verify whether the stub starts for: failed `cd`, worktree in
  place, worktree with another branch, worktree gone with and without the
  branch, plain directory at the path, no git repository, and
  the name `team/feature` with the worktree `team+feature` gone and the branch
  `worktree-team+feature` kept, where the stub must not start
- [ ] 1.4 Update the script header, the entry format, the fallback text search
  (`--resume`, which matches both command forms) and the script reference in
  `SKILL.md`, and the session-park section of `README.md`; verify that they
  describe the `--worktree` entry and the `worktree=` line of `info`

## 2. Integration check

- [ ] 2.1 Run `tests/session-park_test.sh` and `shellcheck` on the script and
  the test; verify that both exit 0
- [ ] 2.2 Run `session-park.sh info` for a live session in a worktree under
  `.claude/worktrees/`; verify
  that it prints the checkout and the worktree name
