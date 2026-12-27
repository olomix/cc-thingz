# Tasks

## 1. The shared rule for a background job

- [ ] 1.1 Extend `tests/fixtures/fake-agtermctl.sh` with `window list`, a tree of workspaces in the app's shape, `session new` with `--workspace`, `--workspace-name`, `--create-workspace` and `--command`, `workspace delete`, and a variable that makes the app not answer; unset `CLAUDE_JOB_DIR` in `make_sandbox`; verify that `tests/opsx-flow_test.sh` passes, also with `CLAUDE_JOB_DIR` exported by the parent shell
- [ ] 1.2 Add `plugins/opsx-flow/scripts/background-job.sh` with the functions of design.md; verify with tests that sourcing it in a background job unsets the `AGTERM_*` and `REX_*` variables and `TERM_PROGRAM` and leaves them alone elsewhere, that no answer, a hang and no open window each give their reason, that an existing workspace is found in a window that is not in front, that two job IDs give two workspaces, that a second session reuses the workspace, that a missing change name gives `opsx-flow (<job id>)`, and that only an empty workspace is removed; run `shellcheck` on it and the fixture

## 2. The council

- [ ] 2.1 Use the shared rule in `check` and `start` of `council.sh`, with `--change`; verify with tests of a background job without variables, with stale agterm variables and without an answering app, that `check` opens nothing, that the session opens unselected in the workspace, that a failed start removes the session and the empty workspace, and that the tests of an ordinary session pass unchanged
- [ ] 2.2 Find the council's window in `send`, `wait` and `close`, and look again when the session moved; verify with tests in which another window is in front and in which the session moves during `wait`, and that `send` runs `agtermctl` with neither `AGTERM_SESSION_ID` nor `AGTERM_PANE_ID` in its environment
- [ ] 2.3 Add `tell`, `panes` and `cleanup` to `council.sh` and its usage text; verify with tests in and outside a background job, with `cleanup` leaving a workspace that holds a session, and with `shellcheck`
- [ ] 2.4 In `SKILL.md`, pass `--change` to `start`, use `tell` and `panes` in place of the raw `agtermctl` calls, describe the council of a background job and its exit 5, pass the link on to the user, and run `cleanup` at step 13 and when the user stops the run; verify with text tests, one of which finds no raw `agtermctl` call in the Council section
- [ ] 2.5 Describe the workspace in the council part of the opsx-flow section of `README.md`; verify by reading it against `council.sh`

## 3. The review rounds

- [ ] 3.1 Add `--change` and the session of a background job to `watch-review.sh`; verify with a fake revmux that the fixture really runs: the report and the statuses 0, 1 and 2, an empty report with status 0, a session that closes early, a session that never starts, a missing revmux, `--no-tui`, arguments and a directory with spaces and quotes, the caller's `PATH` and configuration variables, no value and no `ANTHROPIC_API_KEY` in the recorded command line, the link on stderr, `--auto-exit` given and not given, no call of the launcher and no overlay, and the folder removed after a normal end and kept after a signal; run `shellcheck`
- [ ] 3.2 Test that the variables which `watch-review.sh` forwards equal those of the installed revmux launcher; verify that the test skips with a message when no launcher is installed
- [ ] 3.3 In Watch mode of `SKILL.md`, pass `--change`, read the link once after the start and give it to the user, and go headless at once when the wrapper names the background job; adjust the first row of the launcher trouble in Keep going and the Report; verify with text tests
- [ ] 3.4 Describe the session of a review round, and the case without agterm, in the spec review part of `README.md`; verify by reading it against `watch-review.sh`

## 4. Integration

- [ ] 4.1 Set the version in `plugins/opsx-flow/.claude-plugin/plugin.json` to 0.8.0; verify that `tests/opsx-flow_test.sh` and `tests/architecture-index_test.sh` pass
- [ ] 4.2 With the user's agreement, open one session with a harmless command in the real agterm through the shared file with a made-up job ID, then remove it and the workspace; verify that the selection did not change and that nothing is left
- [ ] 4.3 Run `openspec validate background-job-workspace --type change --strict --no-interactive`; verify that it passes
