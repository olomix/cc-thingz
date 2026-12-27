# Design

## Context

See proposal.md for the motivation. The two places that trust the
environment today:

- `plugins/opsx-flow/scripts/council.sh`: `check` tests three `AGTERM_*`
  variables, `win` comes from `AGTERM_WINDOW_ID`, and `start` places the
  session after `AGTERM_SESSION_ID`.
- `plugins/opsx-flow/scripts/watch-review.sh`: `REX_BLOCK` without
  `TERM_PROGRAM` counts as Rex.

Checked on 2026-12-27 with Claude Code 2.1.358, agterm 0.48.0 and revmux
0.6.2:

- A background job has `CLAUDE_JOB_DIR=<config>/jobs/<job id>` in its shell.
- agterm's source: an open window that mirrors a server or another Mac has
  `remote` in `window list`, and `session new` there runs on that host.
  `window list` is answered from a cache even when the app hangs; `tree` is
  not. A session moves between the workspaces of one window only.
- agterm's reference: while the display sleeps `session new` answers with an
  ID, but its command does not run.
- `agtermctl` with no `AGTERM_*` variable reaches the running app at its
  default socket and lists its windows and the frontmost window's tree.
- The clients of a job connect to the daemon only. No record was found that
  says which terminal shows a job now.
- agterm's reference: `session new --workspace-name N --create-workspace`
  reuses or creates the workspace; `--no-select` leaves selection and focus;
  a `--command` session closes when the command exits. The line runs under
  bash or under the user's shell, depending on a setting, with a `PATH` that
  can lack Homebrew.
- agterm's reference: `msg send` with neither `AGTERM_SESSION_ID` nor
  `AGTERM_PANE_ID` is anonymous and is delivered. One without the other, an
  empty one, or a stale one is an error.
- The council answers through the decision file, so it needs no address of
  the driver.

## Architecture decision

**Proceed.** The existing parts fit. `plugins/opsx-flow/scripts/council.sh`
already does all agterm work through `$ctl`, `$win` and `node`, and
`plugins/opsx-flow/scripts/watch-review.sh` is already the one place through
which every review round starts. The rule for a background job becomes one
sourced file beside them. `tests/fixtures/fake-agtermctl.sh` lets the tests
cover it without the app.

## Abstractions this change touches

- `node` in `plugins/opsx-flow/scripts/council.sh`: use it, unchanged.
- `win` in the same file, the window that `node` and the other calls read:
  extend it. In a background job, and only there, it is set by a lookup of the
  session's window.
- `AGTERMCTL` in `council.sh`, which the tests replace: use it, in the new
  file too.
- `plugins/opsx-flow/scripts/watch-review.sh`, the start of every round:
  extend it.
- revmux's `launch-revmux.sh`, an external script: go around it, only in a
  background job. Its agterm mode always opens an overlay and has no option
  for a session of its own.
- `tests/fixtures/fake-agtermctl.sh`: extend it. It has no windows,
  workspaces or session commands.
- The `perl -e 'alarm shift; exec @ARGV'` limit of `ask_claude` in
  `plugins/opsx-flow/scripts/claude-model.sh`: go around it. It is one line
  inside a function that is about Claude Code's arguments; the new file has
  the line once, for `agtermctl`.
- `flat`, `step_text` and `section_text` in `tests/opsx-flow_test.sh`: use
  them for the text tests.
- `watch_env` in `tests/opsx-flow_test.sh`: extend it. It must also start the
  wrapper with `--change`.
- `make_sandbox` in `tests/opsx-flow_test.sh`: extend it. It must unset
  `CLAUDE_JOB_DIR`, or the suite fails inside a background job.

## Goals / Non-Goals

**Goals:**
- A background job never acts on a stale terminal.
- The rule for a background job exists once.

**Non-Goals:**
- Finding the terminal that shows the job.
- A workspace for Rex or another terminal.
- Any change for a session that is not a background job.

## Decisions

### A workspace instead of a search for the user's terminal

Alternatives:
- The `parkedJobId` in Claude Code's session records: undocumented, and it
  names the client that sent the job to the background, not one that attached
  later.
- A match by directory in agterm's tree: several sessions share a repository.
- A question to the user in each run: the workspace needs none.

### `CLAUDE_JOB_DIR` marks a background job

It gives the job ID too, as its last path component. A search for
`claude daemon run` among the parent processes would need more code and
gives no ID.

### One sourced file, `scripts/background-job.sh`

Both scripts source it, found relative to themselves. It is a library, not a
command, because it must change the caller's variables. When it is sourced in
a background job it **unsets** every `AGTERM_*` and `REX_*` variable and
`TERM_PROGRAM`; an empty value is an error for `agtermctl msg send`. It
offers functions that:

- say whether this is a background job;
- print the reason why agterm cannot be used, or nothing. It asks
  `window list --json` for an open window without `remote`, and that window's
  `tree`, because an app that hangs still answers the first;
- print the window and the ID of the change's workspace, by its exact name,
  from the trees of the open windows without `remote`;
- open a session in that workspace. An existing workspace is addressed by its
  ID and window; otherwise `--workspace-name` with `--create-workspace` in
  the frontmost window without `remote`, or another open one, by its ID;
- print the window that holds a session;
- remove the workspace when its tree node holds no session.

Every `agtermctl` call of this file runs under one function with a 10 second
limit. A call that times out or fails means "agterm does not answer", never
"there is no such workspace".

The name is `opsx-flow: <change> (<job id>)`, and `opsx-flow (<job id>)`
without a change. The lookup compares the whole name, so a second change of
the same job gets its own workspace.

### council.sh

- `check` asks the shared function in a background job, and tests the
  variables otherwise. The tool checks stay for both. `start` creates the
  real session, and its failure is the proof that agterm cannot open one. A
  trial session in `check` was rejected: it would appear and disappear in the
  user's sidebar.
- `start` gets `--change NAME`, used only for the workspace. In a background
  job it does not look for the driver's own session.
- The shared function that opens a session prints the window ID and the
  session ID on one line and nothing else on stdout. In a background job
  `start` assigns that output, checks the status, and then reads `win` and
  `council_sid` in its own shell, before the split and before
  `abandon_start` can need them. Outside one `start` does not change.
- In a background job `send`, `wait`, `close`, `tell` and `panes` set `win`
  to the window of their session after the arguments are read, in the calling
  shell. Outside one `win` stays `AGTERM_WINDOW_ID`. One lookup for each
  command is enough: agterm cannot move a session to another window. A lookup
  that finds nothing or fails does not end `wait`: a finished decision and a
  changed worktree still win over a closed session, as today.
- `abandon_start` also removes the empty workspace.
- `tell --session SID --pane PANE TEXT` mails one member, and
  `panes --session SID` prints the text of both panes. `SKILL.md` uses them
  in place of raw `agtermctl` calls, whose window and sender would come from
  the wrong variables. They work the same outside a background job.
- `cleanup --change NAME` removes the empty workspace of that change and does
  nothing outside a background job. In one it prints whether the workspace is
  gone or how many sessions it still holds, because the report must say so.
  The skill runs it after the last `close`.

### watch-review.sh

`--change NAME` can stand before the launcher's path. Outside a background
job it is dropped and the launcher runs as before.

In a background job the script does not call the launcher:

1. Without `revmux`: exit 127. With a reason from the shared function: print
   it and exit 3. `--no-tui` is refused, as the launcher does.
2. Make a private folder with `mktemp -d` and write `run` into it. That
   script first claims its PID file: it creates the file with noclobber on
   and writes its PID. When the file exists it exits at once and writes
   nothing, so a replay by agterm cannot run the review again. Then it
   exports the variables, changes to the caller's directory, runs revmux as
   an ordinary child, without `exec` and without job control, with stdout and
   stderr in files, waits for it, and writes the status with a rename. Values are quoted with `printf %q`, and the file is
   run with `/bin/bash`.
3. Open the session with the command `/bin/bash <folder>/run`, two plain
   words that every shell reads the same way. The folder's path is checked
   for characters that need quotes, and `/tmp` is used when it has any.
4. Print the link on stderr. Wait for the status file, or for the end of the
   PID; 30 seconds without a PID count as a failed start. An empty PID file
   means "no PID yet".
5. Print the report and exit with the status. Without a report, print what
   revmux wrote to stderr, and change 0 and 1 into 3.

The script keeps the ID of the session it opened, and closes it only after a
failed start. Before the close, and before any other cleanup, it claims the PID
file itself, in the same way as the runner. When the claim fails, a runner was
first and the script waits for it. When it succeeds, a program that starts
later runs nothing. Then it removes the empty workspace and the folder, the
folder also when the close fails, so that a program that starts late finds no
runner. Once a PID is published it never closes the session: a `--command`
session closes by itself, and what is still open under its ID can be a pane or
a companion of the user. The close is a step of the failed start and never of
an EXIT or ERR trap. A trap gives 3 to every failure before revmux's
status is known, as the launcher's own trap does: a plain `set -e` exit with 1
would read as "the review found something".

A failed start of any kind, from no answer to no PID, prints a line that
begins with `watch-review: background job without a window:` and the reason.
It is never printed once a PID was published, because the skill would start a
second review beside the running one. A
session that ended early prints another message, because the user may have
closed it on purpose.

The file, and not an `env NAME=value` command line, carries the environment:
a command line is visible in `ps`, and the line can be long. The variables are
the ones that the launcher forwards, without `ANTHROPIC_API_KEY`. `--auto-exit`
gets the launcher's default, `REVMUX_AUTO_EXIT` or 30s, when the caller gives
none.

When INT, TERM or HUP stops `watch-review.sh`, it closes no session, removes
no workspace and keeps the folder, also before a PID was published, and exits
with 128 plus the signal's number. The review goes on, and the skill already
reads `findings.json` from the archive in that case. The folder also stays on
any other end while the runner's PID is alive. Otherwise it is removed.

Alternatives:
- The launcher with a fake `agtermctl` that turns `overlay open` into
  `session new`: less code, but it depends on the launcher's internals.
- An overlay over an empty session: an overlay over nothing has no use.
- One permanent review session: it is an empty terminal between two rounds.
- `agtermctl session restore --none` against a second run after a restart: a
  further call that races with a revmux that ends fast, and in the "Re-run
  commands" mode it restores a shell that stays in the workspace.

### The skill

The rule who gets a question stands in several places: the description, the
Overview, Validation, Triage, Council and Asking the user. Each says "inside
agterm" today, and each changes to "when `council.sh check` passes". The
check runs once in a run, before the first hand-over, as now.

A round whose wrapper prints the line of a failed start goes headless at once:
a second attempt has the same result, for example while the display sleeps.
The other steps of Watch mode, with the retry and `REVMUX_AGTERM_PERCENT`,
stay for the rest, a session that ended early included.

The link reaches the user from the output of the running command: the driver
reads it until the link or an error is there, for at most 60 seconds, and then
waits for the end as before.

## Risks / Trade-offs

- [`CLAUDE_JOB_DIR` is not documented and can change] → Without it the
  scripts behave as today. Nothing opens in a wrong place that does not today.
- [The job is shown in Rex while agterm runs] → The windows open in agterm.
  The link and the message tell the user.
- [The daemon was started from an agterm with another socket] → The default
  socket is used. An app that listens elsewhere counts as "does not answer".
- [agterm is restarted during a review] → The review does not run a second
  time: the runner's folder is gone, or its PID file refuses. agterm can
  restore a plain shell in the session. The workspace then stays, and the
  user closes it.
- [The user drags a session into the workspace between the check and the
  removal] → agterm has no "delete only if empty". The two calls follow each
  other at once.
- [revmux's launcher forwards a new variable later] → The list in
  `watch-review.sh` must follow. A test compares it with the installed
  launcher and skips without one.
- [The user renames the workspace] → The next session creates a new one. The
  renamed one stays.

## Migration Plan

The plugin loads from this checkout, so the change applies at the next session
start. To undo it, revert the commits.
