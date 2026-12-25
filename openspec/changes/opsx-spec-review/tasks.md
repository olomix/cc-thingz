# Tasks

Paths below are relative to `plugins/opsx-flow/skills/opsx-flow/` unless
they start with `tests/`, `README.md` or `plugins/`. Run the suite with
`tests/opsx-flow_test.sh`.

## 1. The shipped revmux prompt tree

- [ ] 1.1 Add `revmux/prompts/profiles/opsx-spec.md` with the front matter of design D2 and the body of D3 (reviewer's role, the five context paths, the severity bar for a plan, reporting rules, the exclusion of wording, section order and task numbering). Verify: `revmux config --config-dir "$PWD/plugins/opsx-flow/skills/opsx-flow/revmux"` lists `opsx-spec` with two roster entries and both stage runners.
- [ ] 1.2 Add `revmux/lenses/opsx-spec-architect.md` and `revmux/lenses/opsx-spec-coherence.md` with the content of D3; the coherence lens accepts an existing check that the artifact cites. Verify: the same `revmux config` output lists both lenses.
- [ ] 1.3 Add `test_spec_review_tree` to `tests/opsx-flow_test.sh`: the three files exist; the profile's front matter has two `agents` entries with the same lens list, one `codex/` and one `claude/` runner, and both `stages.synthesis` and `stages.verify`; every lens the profile names has a file in `revmux/lenses/`; the architect lens asks for the premises and for a refactor first; the coherence lens asks for a documentation task; the profile body excludes wording, section order and task numbering. Verify: the suite passes, and it fails when one lens file is renamed.
- [ ] 1.4 Add `test_spec_review_resolves` to the suite: in a temp Git repository with no `.revmux/`, `revmux config --config-dir <tree>` lists `opsx-spec` with both roster entries, both stage runners and both lenses; skip with a clear message when `revmux` is not on `PATH`. Verify: the suite prints `ok` for it here and `skip` with `PATH` reduced to exclude `revmux`.
- [ ] 1.5 In `README.md`, opsx-flow section, describe the shipped profile and lenses, the models the profile names, that `--config-dir` replaces `~/.config/revmux` for spec review rounds, and how a project overrides a file through its own `.revmux/`. Verify: the section names each of the three files and the override path, and the suite's "no home directory paths in the plugin" check still passes.

## 2. The benchmark fixture and its setup

- [ ] 2.1 Add `tests/fixtures/opsx-spec-bench/repo/`: a small shell project (a script with a config reader and one function that handles a single hard-coded case, a README, a test) and `openspec/changes/<name>/` with proposal, design, tasks and one delta spec that plant the three items of D11: a false statement about the existing code, a feature added to the function that must be split first, and a justified unusual choice as the control. Verify: `openspec validate <name> --type change --strict --no-interactive` passes inside a copy of the fixture, and the fixture holds no personal data.
- [ ] 2.2 Add `tests/fixtures/opsx-spec-bench/key.md`: each planted item with its place, why it is a defect or a control, and the scoring rule (raised or not, final severity, control reported as major or not). Verify: the file names three items and no file under `repo/` mentions them as planted.
- [ ] 2.3 Add `tests/opsx-spec-bench.sh` with `setup <dir>`: build a Git repository in `<dir>` with two commits (the project, then the change), never copy `key.md`, print the two commit ids. Make it executable and pass `shellcheck`. Verify: `shellcheck tests/opsx-spec-bench.sh` is clean and `setup` in a temp folder gives a repository with two commits and no `key.md`.
- [ ] 2.4 Add `test_bench_setup` to the suite: run `setup` in a temp folder and check the two commits, the change directory in the second commit, and the absence of `key.md`. Verify: the suite passes without `revmux` installed.
- [ ] 2.5 Add `run` to `tests/opsx-spec-bench.sh`: exit with a clear message when `revmux` is missing; otherwise call `setup` in a temp folder, create a task in a temp `--tasks-dir`, write the scope and goal for the fixture change, launch one round with `--profile=opsx-spec`, the shipped tree as `--config-dir` and `--no-tui`, then print time and tokens per stage and each finding with sources, severity and verdict. Verify: `shellcheck` is clean, and with `PATH` reduced to exclude `revmux` the command exits non-zero with the message.
- [ ] 2.6 Document the benchmark in `README.md`: what it measures, how to run it, how to score with `key.md`, and that it is not part of the suite. Verify: the documented commands run as written.

## 3. The architecture decision (step 1)

- [ ] 3.1 In `SKILL.md` step 1, add the instruction passed to `openspec-propose`: always write `design.md`, with a section "Architecture decision" that states proceed, refactor first or simplify and cites repository paths; a refactor in scope becomes the first task group; a refactor beyond the prompt is one question to the user before step 2. Verify: a suite check finds the three outcomes and the section name in `SKILL.md`.
- [ ] 3.2 In `SKILL.md` step 3, add the entry check for a run that starts there: when `design.md` is missing or has no such section, add it through `openspec-update-change` and commit before the first round. Verify: a suite check finds the rule in the text of step 3.
- [ ] 3.3 Update the README's description of the propose step with the decision. Verify: the README names the three outcomes.

## 4. The spec review round (step 3)

- [ ] 4.1 In `SKILL.md` step 3, replace `--profile=expert` with `--profile=opsx-spec` and `--config-dir` set to the absolute path of `${CLAUDE_SKILL_DIR}/revmux` on every revmux command of the round; state that nothing is copied into the project or the user's configuration, and that step 10 keeps its own configuration. Keep `--hard-timeout=45m`. Verify: suite checks find `--profile=opsx-spec` and `${CLAUDE_SKILL_DIR}/revmux` in `SKILL.md`, find no `--profile=expert`, and the existing `--hard-timeout=45m` check still passes.
- [ ] 4.2 Add the roster check of D4 before the first round: `revmux config --config-dir <tree>`, two roster entries and both stage runners, the revmux skill's preflight with the same directory, a question to the user when it fails, and the naming of a project override in the report. Add the failure to the "Keep going" table. Verify: a suite check finds the check and the table row in `SKILL.md`.
- [ ] 4.3 Add strict validation (D6): the exact command before round 1 and after each batch of artifact edits in steps 4, 8 and 11 and after a decision is applied; what it reports is fixed before a round or apply starts. Verify: a suite check finds `openspec validate` with `--type change --strict --no-interactive` in `SKILL.md`.
- [ ] 4.4 Change the scope rule (D10): every spec review scope names `context/brief.md` of the round and the "Architecture decision" section of `design.md`; the driver writes no `input/profile.md`. Verify: a suite check finds both in the text.

## 5. Triage and the loop (steps 4 and 5)

- [ ] 5.1 In `SKILL.md` step 4 and the Triage section, state that artifact fixes of the spec review go through `openspec-update-change`, with the direct-edit fallback of D7, and that findings with the same failure and remedy are one finding that keeps every place and counts once in the report. Verify: suite checks find both rules.
- [ ] 5.2 Rewrite step 5 as the rule of D8: when a recheck is needed, its scope, what follows a recheck with minors only, and that a major or critical finding of the recheck is always a question with "review again" as an option and blocks step 6 until the decision is applied. Verify: a suite check finds the recheck trigger and the blocking rule, and finds no "If step 4 committed, go to step 3".
- [ ] 5.3 Reconcile the rest of `SKILL.md` with the cap: the sentence that ends step 7 of the Council section, the loop diagram's note for the spec review, the "Keep going" row for a degraded round (it does not count), and the Report table's `rounds` column. Verify: reading the file from top to bottom, no sentence starts a spec review round outside the rule of step 5; a suite check finds the new Council sentence.
- [ ] 5.4 Update the README's description of the spec review loop: one round, at most one automatic recheck, a blocker goes to the council or the user. Verify: the README no longer describes the spec review as repeating until nothing changes.

## 6. Integration

- [ ] 6.1 Set `version` to `0.4.0` in `plugins/opsx-flow/.claude-plugin/plugin.json`. Verify: `test_manifests` passes.
- [ ] 6.2 Run `tests/opsx-flow_test.sh` and `shellcheck` on every changed `.sh` file. Verify: both are clean.
- [ ] 6.3 Run `tests/opsx-spec-bench.sh run` once, score it with `key.md`, and write `tests/fixtures/opsx-spec-bench/RESULTS.md`: the date, the revmux version, time and tokens per stage, each planted item as raised or not with its final severity, and the control's result. If a planted defect is not raised, change the lens text and run again, and record both runs. Verify: `RESULTS.md` holds one row per planted item and names no personal data.
- [ ] 6.4 Read `SKILL.md` once as a driver that starts at step 1 and once as one that starts at step 3, and check each requirement of `specs/spec-review/spec.md` against the text. Verify: every requirement maps to a sentence of `SKILL.md` or a shipped file, listed in the commit message body or the change notes.
