# session-park Specification

## Purpose

Defines the commands that a parked Claude Code session leaves in the user's
note, so that the user can return to the session in the right directory or
worktree.

## Requirements

### Requirement: Entry for a session without a worktree
When the session transcript holds no worktree record, the entry SHALL change
to the first working directory in the transcript and resume with
`claude --resume <id>`, with no worktree comment.

#### Scenario: Ordinary session
- **WHEN** a session that started in `/work/project` and never used a
  worktree is parked
- **THEN** the entry holds `cd /work/project` and `claude --resume <id>`
- **AND** the entry holds no `--worktree` option and no worktree comment

### Requirement: Entry for a session in a Claude worktree
When the last worktree record of the transcript names a worktree directly
under `<checkout>/.claude/worktrees/`, the entry SHALL change to
`<checkout>` and resume with `claude --worktree <name> --resume <id>`, where
`<name>` is the recorded worktree name. `claude` SHALL run only when the
change of directory succeeds.

#### Scenario: Session started in a worktree
- **WHEN** a session in the worktree `feature-a` of `/work/project` is parked
- **THEN** the entry holds `cd /work/project`
- **AND** the entry holds `claude --worktree feature-a --resume <id>`

#### Scenario: Checkout is gone
- **WHEN** the entry is run and `/work/project` does not exist
- **THEN** `claude` is not started

#### Scenario: Session moved between worktrees
- **WHEN** the session started in the worktree `feature-a`, moved to
  `feature-b`, and is parked there
- **THEN** the entry names `feature-b` and does not name `feature-a`

#### Scenario: Session was resumed from inside its worktree
- **WHEN** the last record gives the worktree itself as the original directory
- **THEN** the entry changes to the main checkout, not to the worktree

#### Scenario: Worktree name with a slash
- **WHEN** the recorded name is `team/feature` and the worktree directory is
  `team+feature`
- **THEN** the entry holds `claude --worktree team/feature --resume <id>`

### Requirement: Guard against a branch reset
An entry with `--worktree` SHALL start `claude` only when, at the time the
entry is run, the worktree directory holds a `.git` entry or the branch
`worktree-<directory name>` does not exist. The check SHALL use the directory
name of the worktree, not the recorded worktree name.

#### Scenario: Worktree gone, branch kept
- **WHEN** the entry is run, the worktree `feature-a` is gone and the branch
  `worktree-feature-a` exists
- **THEN** `claude` is not started and the branch is unchanged

#### Scenario: Worktree and branch gone
- **WHEN** the entry is run and neither the worktree nor the branch exists
- **THEN** `claude` is started

#### Scenario: Plain directory in place of the worktree
- **WHEN** the entry is run, the worktree path is a directory without `.git`
  and the branch exists
- **THEN** `claude` is not started

#### Scenario: Another branch checked out
- **WHEN** the entry is run and the worktree is in place with the branch
  `other` checked out
- **THEN** `claude` is started

#### Scenario: Guard for a name with a slash
- **WHEN** the recorded name is `team/feature` and the directory is
  `team+feature`
- **THEN** the guard checks `.claude/worktrees/team+feature/.git` and the
  branch `worktree-team+feature`

#### Scenario: No git repository
- **WHEN** the entry is run in a checkout where git finds no repository
- **THEN** `claude` is started

### Requirement: Worktree comments
An entry with `--worktree` SHALL hold a comment with the branch checked out
in the worktree, or the recorded branch when the directory is not a readable
worktree or has no branch checked out. Two more comments SHALL say when the
entry stops, with the branch at risk, and how to restore the worktree. All
comments SHALL come before the first command.

#### Scenario: Branch changed inside the worktree
- **WHEN** the record names the branch `worktree-feature-a` and the worktree
  now has `other` checked out
- **THEN** the branch comment names `other`

#### Scenario: Worktree cannot be read
- **WHEN** the worktree directory does not exist
- **THEN** the branch comment names the recorded branch

#### Scenario: Detached HEAD
- **WHEN** the worktree has a commit checked out and no branch
- **THEN** the branch comment names the recorded branch

#### Scenario: No branch known
- **WHEN** no branch can be read and the record holds none
- **THEN** the entry holds no branch comment and no restore comment

#### Scenario: Plain directory at the worktree path
- **WHEN** the worktree path is an ordinary directory inside the checkout
- **THEN** the branch comment names the recorded branch, not the branch of the
  checkout

#### Scenario: Stop and restore comments
- **WHEN** a session in the worktree `feature-a` with the branch `other` is
  parked
- **THEN** one comment names `worktree-feature-a` as the branch that makes the
  entry stop when the worktree is gone
- **AND** one comment holds
  `git worktree add .claude/worktrees/feature-a other`

### Requirement: Comments are safe to paste
Interactive shells can run a `#` line. The fixed text of every comment SHALL
hold only letters, digits, spaces and the characters `#`, `:`, `,`, `.`, `-`,
`_`, `=` and `/`. Every recorded or read value in a comment SHALL be one
quoted shell word.

#### Scenario: Fixed comment text
- **WHEN** a session in a worktree is parked
- **THEN** the fixed text of its comments holds no quote, parenthesis,
  semicolon, `$`, backtick, `&`, `|`, `<`, `>`, `*`, `?` or `!`

#### Scenario: Branch with shell syntax
- **WHEN** the worktree has the branch `topic$(date)` checked out
- **THEN** the comment holds `'topic$(date)'` in single quotes

### Requirement: Entry for a session in another git worktree
When the last worktree record names a worktree that is not directly under
`<checkout>/.claude/worktrees/`,
the entry SHALL change to that worktree and resume with
`claude --resume <id>`, because `--worktree` cannot name it. `claude` SHALL
run only when the change of directory succeeds.

#### Scenario: External worktree
- **WHEN** a session of `/work/project` that entered `/work/project-fix` is
  parked
- **THEN** the entry holds `cd /work/project-fix` and `claude --resume <id>`

#### Scenario: Nested worktree path
- **WHEN** the worktree is `/work/project/.claude/worktrees/team/feature`
- **THEN** the entry changes to that path and holds no `--worktree` option

### Requirement: Entry for a session that left its worktree
When the last worktree record says that no worktree is active, and the last
working directory recorded after the first such record that follows the last
worktree is outside that worktree, the entry SHALL change to the original
directory of that worktree and resume with `claude --resume <id>`. When that
directory is that worktree or inside it, and the worktree is directly under
`<checkout>/.claude/worktrees/`, the entry SHALL use `<checkout>`.

#### Scenario: Worktree left before parking
- **WHEN** a session started in a worktree of `/work/project`, left it, and
  is parked
- **THEN** the entry holds `cd /work/project` and `claude --resume <id>`
- **AND** the entry holds no `--worktree` option

#### Scenario: Original directory inside the worktree that was left
- **WHEN** a session left `/work/project/.claude/worktrees/feature-a` and the
  record gives that worktree as the original directory
- **THEN** the entry holds `cd /work/project`

#### Scenario: Original directory in a different worktree
- **WHEN** a session that started with plain `claude` in the worktree
  `feature-a` entered `feature-b`, left it, and is parked
- **THEN** the entry changes to the worktree `feature-a`

#### Scenario: Many records after the worktree was left
- **WHEN** the transcript ends with several records without a worktree
- **THEN** the entry uses the last record that names a worktree

#### Scenario: Record without a worktree at the very end
- **WHEN** a session left `feature-a`, worked in `/work/project`, and the
  transcript ends with one more record without a worktree
- **THEN** the entry holds `cd /work/project` and no `--worktree` option

### Requirement: Session that ended or goes on in its worktree
When no worktree is active, the first record without a worktree after the
last worktree SHALL be the reference point. When no working directory is
recorded after it, or the last one is the worktree or a directory in it, the
session SHALL be treated as in that worktree.

#### Scenario: Ended session parked from another session
- **WHEN** a session exited in the worktree `feature-a`, no working directory
  is recorded after that, and it is parked with `--session-id`
- **THEN** the entry holds `claude --worktree feature-a --resume <id>`

#### Scenario: Resumed from inside the worktree after an exit
- **WHEN** a session exited the worktree `feature-a`, was resumed with
  `claude --resume <id>` from inside it, and is parked
- **THEN** the entry holds `claude --worktree feature-a --resume <id>`

### Requirement: Explicit directory
A directory given with `--dir` SHALL take precedence over the worktree
records: the entry changes to that directory and resumes with
`claude --resume <id>`.

#### Scenario: Directory override in a worktree session
- **WHEN** a session in a worktree is parked with `--dir /elsewhere`
- **THEN** the entry holds `cd /elsewhere` and no `--worktree` option

### Requirement: Safe entry values
Every recorded value in the entry SHALL be one shell word on one line. A
recorded path, branch or worktree name with a control character SHALL be rejected
with exit status 1 and an unchanged note. An incomplete last transcript line
SHALL be ignored.

#### Scenario: Checkout path with a space
- **WHEN** the checkout is `/work/my project`
- **THEN** the entry holds `cd '/work/my project'`

#### Scenario: Name with a newline
- **WHEN** the recorded worktree name holds a newline
- **THEN** the command exits with status 1 and the note is unchanged

#### Scenario: Path with a tab or a trailing newline
- **WHEN** the first working directory of an ordinary session holds a tab or
  ends with a newline
- **THEN** the command exits with status 1 and the note is unchanged

#### Scenario: Transcript is still being written
- **WHEN** the last transcript line is incomplete
- **THEN** the entry uses the last complete worktree record

### Requirement: Session information
The `info` command SHALL print the directory that an entry would use, and a
`worktree=<name>` line only when an entry would use `--worktree`.

#### Scenario: Information in a worktree
- **WHEN** `info` runs for a session in the worktree `feature-a` of
  `/work/project`
- **THEN** it prints `dir=/work/project` and `worktree=feature-a`

#### Scenario: Information without a worktree
- **WHEN** `info` runs for a session without a worktree
- **THEN** it prints only the `id`, `dir` and `config_dir` lines
