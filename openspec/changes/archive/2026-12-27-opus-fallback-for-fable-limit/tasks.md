# Tasks

## 1. The model choice

- [x] 1.1 Extend `tests/fixtures/fake-council-tool.sh` with an answer to the usage command that variables set (the shares of Fable, all models and the session, a missing line, a changed wording, invalid output, an error, a hang), an answer to the Haiku question and a record of its calls, and unset the new variables in `make_sandbox`; verify with an assertion that they are unset after `make_sandbox` when the parent shell exports them, and that `tests/opsx-flow_test.sh` passes
- [x] 1.2 Add `plugins/opsx-flow/scripts/claude-model.sh` with `choose`, `OPSX_FLOW_FABLE_MAX` and `OPSX_FLOW_CLAUDE_MODEL`; verify with tests for 99, 90 and 89 percent, a high shared limit, another threshold, an invalid threshold, each forced name, a wrong name, the reading by Haiku (a known text asks no model, a changed wording, null, a value out of range, a failure, no report), and each case of an unknown limit, the hang with a shortened timeout, a child that holds stdout open, and a check of the elapsed time
- [x] 1.3 Add `claude-model.sh used-limit` with the same reader and threshold; verify with tests for Fable 99 with all models 66, Fable 90 and 89, all models at 100, the session at 100, no session line, no line for all models, no Fable line, a session line whose share is no number beside two good lines, a changed wording that Haiku reads, an unreadable report, and a forced model that changes nothing
- [x] 1.4 Test that the usage command and the Haiku command carry `--safe-mode` and `--no-session-persistence`, run without `ANTHROPIC_API_KEY`, keep `CLAUDE_CONFIG_DIR`, and do not run when the model is forced
- [x] 1.5 Run `shellcheck` on the new script and the fixture, and run `claude-model.sh choose` once against the real Claude Code; verify that its share equals the one `/usage` shows, and that Haiku gives the same share for that report with a changed Fable line
- [x] 1.6 Describe the choice, the threshold, both variables, and what happens when a limit runs out during a run in the opsx-flow section of `README.md`; verify that each name matches the script

## 2. The council

- [x] 2.1 Let `council.sh start` take the chair's model and effort from `claude-model.sh choose` and add `claudeModel` to its JSON; verify with tests of the launch line and the JSON for Fable, for Opus and for an unknown limit, with a run of the suite under an exported `OPSX_FLOW_CLAUDE_MODEL=opus`, and with `shellcheck`
- [x] 2.2 In the Council section of `SKILL.md`, record the chair's model in the brief, and add to the trouble table the order of design.md "When the limit runs out in the middle": the second attempt sets `OPSX_FLOW_CLAUDE_MODEL=opus` without a question when `used-limit` prints `fable`, also when the user forced Fable, and asks otherwise, a chair on Opus and a refusal that names a shared limit included, with the options of design.md; close an open council on Fable when Opus becomes forced; with `--window "$AGTERM_WINDOW_ID"` on both pane reads of that row; verify with text tests in `tests/opsx-flow_test.sh`
- [x] 2.3 Name the chair's model in the council part of `README.md`; verify by reading it against `council.sh`

## 3. The review rounds

- [x] 3.1 Add `claude-model.sh tree <tree>` with the copy, the replacement in the front matter, the check that no Fable is left and the removal of copies older than a week as design.md describes it; verify with tests that Fable returns the given path and makes no copy, that an old copy with files in it goes, that a new copy of a source with an old date survives a second call, that an old folder with a longer suffix, an old file `revmux-tree.abcdef` and a `council-settings.*` file survive, and that the Opus copy differs from the tree only in the model and entry name lines
- [x] 3.2 Extend `test_spec_review_resolves`: revmux resolves both profiles of the Opus copy with the Claude reviewer as `opus xhigh` and the other runners unchanged, and a complete project copy of `opsx-spec` still resolves to Fable; verify that the test passes with revmux installed and skips without it
- [x] 3.3 In "The prompt tree" of `SKILL.md`, get the folder of each round from `claude-model.sh tree` after the comparison with the base, and use it for `--config-dir` in the configuration check, the preflight and every command of the round, and repeat both checks when the folder is not that of the round before; verify with text tests
- [x] 3.4 In "Keep going" of `SKILL.md`, follow the same order: a used Fable limit by `used-limit` (repeat with `OPSX_FLOW_CLAUDE_MODEL=opus`, also for the rest of the run, no question, also when the user forced Fable) is separate from what is asked: another model error, also in the same round; a shared or unknown limit; a limit reached on Opus; a project profile that keeps the reviewer on Fable; each with the options of design.md; verify with text tests
- [x] 3.5 Add the item "Models" to The brief in `SKILL.md`: what it records, that the model of a round comes from `revmux config --config-dir <folder>` for its profile, that each command takes the forced model from it, and that a resume goes on with it; verify with text tests
- [x] 3.6 In the Report section of `SKILL.md`, name each round and council that ran on Opus with the reason, and beside a project file that replaced a shipped profile the model that revmux resolved, Fable included, say that Fable was out of limits and Opus was used when that happened during the run, and name an unknown limit once; verify with text tests
- [x] 3.7 Update the spec review and final review parts of `README.md`, the line about `claude/fable:high` included; verify by reading them against `SKILL.md`

## 4. Integration

- [x] 4.1 Set the version in `plugins/opsx-flow/.claude-plugin/plugin.json` to 0.7.0; verify that `tests/opsx-flow_test.sh` and `tests/architecture-index_test.sh` pass
- [x] 4.2 With the real tools and `OPSX_FLOW_CLAUDE_MODEL=opus`, run `revmux config` and the revmux skill's `preflight.sh opsx-spec` with the folder from `claude-model.sh tree`; verify that both succeed
- [x] 4.3 Run `openspec validate opus-fallback-for-fable-limit --type change --strict --no-interactive`; verify that it passes
