# Proposal

## Why

A Claude Code background job runs under a daemon and inherits the
environment of the terminal that first started the daemon, not of the one
that shows the session. The user looks at the run in agterm, but
`council.sh check` says "not inside an agterm session", so every question
goes to the user, and `watch-review.sh` opens the review in the daemon's old
Rex pane. With a daemon that started in agterm the check passes with a stale
session instead.

## What Changes

- In a background job the plugin's scripts ignore the inherited `AGTERM_*`,
  `REX_*` and `TERM_PROGRAM` variables.
- `council.sh check` passes in a background job when a running agterm answers
  and has an open window of this machine. Otherwise it exits 5 with a message
  that names the background job.
- The skill sends a question to the council when that check passes, and no
  longer when the run is "inside agterm".
- The council of a background job opens in an agterm workspace of its own,
  named `opsx-flow: <change> (<job id>)`, without taking the focus.
- Each review round of a background job opens as a session in the same
  workspace. revmux is the main program of that session, not an overlay over
  an empty terminal, and the session closes when revmux ends.
- The skill gives the user the link of each session it opens there, and
  removes the workspace at the end of the run if it is empty.
- When agterm cannot show a review round of a background job, the round runs
  without a window at once, and the user is told.
- `council.sh` gets the subcommands `tell` and `panes`, so that the skill no
  longer calls `agtermctl` with the variables of the driver's terminal.
- Nothing changes for a session that is not a background job.

## Capabilities

### New Capabilities

- `background-job-terminal`: where the windows of an opsx-flow run open when
  the run is a Claude Code background job, and what happens when no terminal
  can be reached.

### Modified Capabilities

None. The existing specs do not say where the council or a review opens.

## Impact

- `plugins/opsx-flow/scripts/council.sh`, `watch-review.sh` and a new sourced
  file beside them.
- The description, the Overview and the sections Validation, Triage, Council,
  Asking the user, Watch mode, Keep going, Report and step 13 of
  `plugins/opsx-flow/skills/opsx-flow/SKILL.md`.
- `tests/opsx-flow_test.sh` and `tests/fixtures/fake-agtermctl.sh`.
- The opsx-flow section of `README.md`, and the plugin version.
- No new dependency: `agtermctl` and `jq` are used already.
