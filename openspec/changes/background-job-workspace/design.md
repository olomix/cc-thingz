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

- `node` and `win` in `plugins/opsx-flow/scripts/council.sh`: extend them.
  In a background job the window of a session is looked up.
- `AGTERMCTL` in `council.sh`, which the tests replace: use it, in the new
  file too.
- `plugins/opsx-flow/scripts/watch-review.sh`, the start of every round:
  extend it.
- revmux's `launch-revmux.sh`, an external script: go around it, only in a
  background job. Its agterm mode always opens an overlay and has no option
  for a session of its own.
- `tests/fixtures/fake-agtermctl.sh`: extend it. It has no windows,
  workspaces or session commands.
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
- print the reason why agterm cannot be used, or nothing. This asks
  `window list --json` for an open window, under a 10 second alarm, so an app
  that hangs does not block the run;
- print the window and the ID of the job's workspace. It looks through the
  tree of every open window for a name that starts with `opsx-flow` and ends
  with `(<job id>)`, so the change's name is not needed to find it;
- open a session in that workspace. An existing workspace is addressed by its
  ID and window; otherwise `--workspace-name` with `--create-workspace` in
  the frontmost window, by its ID;
- print the window that holds a session;
- remove the workspace when its tree node holds no session.

Without a change name the workspace is called `opsx-flow (<job id>)`.

### council.sh

- `check` asks the shared function in a background job, and tests the
  variables otherwise. The tool checks stay for both. `start` creates the
  real session, and its failure is the proof that agterm cannot open one. A
  trial session in `check` was rejected: it would appear and disappear in the
  user's sidebar.
- `start` gets `--change NAME`, used only for the workspace. In a background
  job it does not look for the driver's own session.
- After the arguments are read, `win` is set to the window of the session
  that the command is about. `node` looks again when it does not find the
  session there, because the user can move a session during a long `wait`.
- `abandon_start` also removes the empty workspace.
- `tell --session SID --pane PANE TEXT` mails one member, and
  `panes --session SID` prints the text of both panes. `SKILL.md` uses them
  in place of raw `agtermctl` calls, whose window and sender would come from
  the wrong variables. They work the same outside a background job.
- `cleanup` removes the job's empty workspace and does nothing elsewhere. The
  skill runs it after the last `close`.

### watch-review.sh

`--change NAME` can stand before the launcher's path. Outside a background
job it is dropped and the launcher runs as before.

In a background job the script does not call the launcher:

1. Without `revmux`: exit 127. With a reason from the shared function: print
   it and exit 3. `--no-tui` is refused, as the launcher does.
2. Make a private folder with `mktemp -d` and write `run` into it. That
   script writes its PID, exports the variables, changes to the caller's
   directory, runs revmux with stdout and stderr in files, and writes the
   status with a rename. Values are quoted with `printf %q`, and the file is
   run with `/bin/bash`.
3. Open the session with the command `/bin/bash <folder>/run`, two plain
   words that every shell reads the same way. The folder's path is checked
   for characters that need quotes, and `/tmp` is used when it has any.
4. Print the link on stderr. Wait for the status file, or for the end of the
   PID; 30 seconds without a PID count as a failed start.
5. Print the report and exit with the status. An empty report changes 0 and 1
   into 3.

The file, and not an `env NAME=value` command line, carries the environment:
a command line is visible in `ps`, and the line can be long. The variables are
the ones that the launcher forwards, without `ANTHROPIC_API_KEY`. `--auto-exit`
gets the launcher's default, `REVMUX_AUTO_EXIT` or 30s, when the caller gives
none.

When a signal stops `watch-review.sh`, the review goes on in its session, and
the folder stays because revmux still writes into it. The skill already reads
`findings.json` from the archive in that case. On every other exit the folder
is removed; after a restart of agterm a restored session command then finds
no file and ends.

Alternatives:
- The launcher with a fake `agtermctl` that turns `overlay open` into
  `session new`: less code, but it depends on the launcher's internals.
- An overlay over an empty session: an overlay over nothing has no use.
- One permanent review session: it is an empty terminal between two rounds.

### The skill

A round whose wrapper names the background job in its error goes headless at
once: a second attempt cannot succeed. The other steps of Watch mode, with the
retry and `REVMUX_AGTERM_PERCENT`, stay for the rest. The link reaches the
user when the driver reads the output of the running command once, after the
start.

## Risks / Trade-offs

- [`CLAUDE_JOB_DIR` is not documented and can change] → Without it the
  scripts behave as today. Nothing opens in a wrong place that does not today.
- [The job is shown in Rex while agterm runs] → The windows open in agterm.
  The link and the message tell the user.
- [The daemon was started from an agterm with another socket] → The default
  socket is used. An app that listens elsewhere counts as "does not answer".
- [The frontmost window mirrors a remote host] → The session would start on
  that host, and the script file is not there. The start then fails after 30
  seconds and the round runs without a window.
- [revmux's launcher forwards a new variable later] → The list in
  `watch-review.sh` must follow. A test compares it with the installed
  launcher and skips without one.
- [The user renames the workspace] → The next session creates a new one. The
  renamed one stays.

## Migration Plan

The plugin loads from this checkout, so the change applies at the next session
start. To undo it, revert the commits.
