# Design

## Context

See proposal.md for the motivation and the measurements.

What is there today:

- `plugins/opsx-flow/skills/opsx-flow/SKILL.md` is the whole driver. Step 3
  runs the `revmux:revmux` skill with `--profile=expert` and
  `--hard-timeout=45m`; step 4 triages and commits; step 5 repeats step 3
  after every commit of step 4. Step 7 of the Council section ends with
  "The next review round then judges the result".
- The plugin is a self-contained skill (the repository's CLAUDE.md, "Plugin
  layout and paths"): every file the skill uses lives in the skill
  directory and is named through `${CLAUDE_SKILL_DIR}`.
- revmux resolves prompt text per file across three layers: the project's
  `./.revmux/`, then the user layer, then the defaults in the binary.
  `--config-dir` sets the user layer (`resolveLayers` in revmux's
  `app/revmux/config.go`); its default is `~/.config/revmux`. A profile is
  `prompts/profiles/<name>.md`, a lens is `lenses/<name>.md`, and a profile
  can set `stages.synthesis` and `stages.verify`. The revmux skill accepts
  an explicit `--config-dir` and passes it to each of its calls
  (`references/invocation.md`, "Roots").
- revmux's verify prompt reads the scope and the project profile only, not
  the goal or the context directory. revmux's synthesis merges two findings
  only when they cite the same file within two lines.
- A round's `input/profile.md` replaces the project's `.revmux/profile.md`,
  so the driver must not write one to pass information.
- `tests/opsx-flow_test.sh` checks the skill text with `grep` and runs
  `council.sh` against fakes. `.gitignore` ignores `.revmux/tasks/` only.

## Architecture decision

**Proceed.** No refactor has to come first, and no simpler design reuses
existing code.

- The change adds static prompt files and edits the text of steps 1, 3, 4
  and 5 of `SKILL.md`. It changes no line of `scripts/council.sh`.
- The repository has no code that composes a revmux call: the driver does
  that by following the revmux skill. So there is no helper to extend and
  none to duplicate.
- The one new script, the benchmark, is test tooling under `tests/`, beside
  the existing `tests/*.sh` and `tests/fixtures/`.

## Goals / Non-Goals

**Goals:**

- The first spec review round takes about a third of the time of an
  `expert` round and keeps its recall of major findings.
- A spec review has at most two automatic rounds.
- The reviewers and the verify stage can find the design's decision and the
  brief.
- A project can replace the shipped profile or a lens with its own file.

**Non-Goals:**

- The final review (steps 10–12) and the abstractions lens: a later change.
- The `architecture-index` plugin: a later change.
- A review between `design.md` and `tasks.md`. It waits until measurements
  show design defects that still arrive late.
- A test that feeds false findings to the verify stage. revmux has no
  command that runs verify alone (its commands are `cleanup`, `config`,
  `init`, `new`, `stats`, `web`), and a rendered-prompt harness would test
  a copy of revmux's internals.
- A custom OpenSpec schema or rules in `openspec/config.yaml`.

## Decisions

### D1. The prompt tree lives in the skill and reaches revmux through `--config-dir`

Files:

```
skills/opsx-flow/revmux/prompts/profiles/opsx-spec.md
skills/opsx-flow/revmux/lenses/opsx-spec-architect.md
skills/opsx-flow/revmux/lenses/opsx-spec-coherence.md
```

Step 3 passes `--config-dir "${CLAUDE_SKILL_DIR}/revmux"`, resolved to an
absolute path, on every revmux command of a spec review round: the revmux
skill's preflight, `revmux config`, `revmux new`, the launch and `revmux
web`. The tree holds no `config` file, so no runtime knob changes.

Alternatives:

- *Copy the tree into the project's `.revmux/`* (as `revmux init` does). It
  writes into the user's project, and the copy does not follow plugin
  updates. Rejected.
- *Install it into `~/.config/revmux`.* It changes the user's own
  configuration and needs an uninstall. Rejected.
- *Pass the lens text in the round's context.* The stock lenses would still
  run, and the severity bar of `expert` would still suppress design
  objections. Rejected.

Cost: for these rounds `--config-dir` replaces the user layer, so prompts
and a `config` file under `~/.config/revmux` do not apply. The README says
so. The project layer still wins, which is how a project overrides a
shipped file.

All three names carry the `opsx-` prefix, so a project file with a stock
name such as `architecture` cannot replace a shipped lens by accident.

### D2. Two reviewers with the same lenses; cheaper stages

```yaml
model: claude/fable:high
agents:
  - {name: astra, lenses: [opsx-spec-architect, opsx-spec-coherence], model: codex/gpt-6.3-astra:xhigh}
  - {name: fable, lenses: [opsx-spec-architect, opsx-spec-coherence]}
stages:
  synthesis: claude/opus:high
  verify:    claude/opus:high
```

Both reviewers read everything, so agreement between them is corroboration
by two vendors. In the `expert` rounds the Claude reviewer at `xhigh` used
3.4M–6M tokens and 13–24 minutes against 4–7 minutes for Codex; at `high`
in the replay it finished 70 seconds after Codex. Both stages are set,
because a stage that is not set inherits the profile's base model.

Alternatives:

- *Keep both at `xhigh`.* It is the measured bottleneck. Rejected.
- *One agent per lens.* It doubles the cost or loses the second vendor on
  each lens. Rejected.
- *Verify on the base model.* The replay's verify on Opus rejected nothing,
  and neither did `expert`'s verify on its round 1, so there is no evidence
  yet that the costlier verifier decides differently. Kept open in D9's
  baseline.

### D3. A new profile body and two new lenses

The body of `expert` tells a reviewer not to report "a design decision that
is plainly the point of what is under review" and missing docs the
project's rules do not ask for. A plan review wants both, so the body is
written new: who the reviewer is (the architect who signs the plan), the
five context paths, a severity bar for a plan, and what not to report
(wording, order, numbering, a detail left to implementation).

- `opsx-spec-architect`: current state and its invariants, premises about
  existing code and external tools, the planned state laid over the current
  structure, the simplest alternative that reuses what exists, refactor
  first or not and what gets worse if it waits, fit with the brief, and
  whether `design.md` records its decision with reasons that hold.
- `opsx-spec-coherence`: brief to requirement, requirement to scenario,
  scenario to task (an existing check counts when the artifact cites it),
  task order, contradictions between artifacts, a documentation task for
  every user-visible change, and checks that cannot observe what they
  claim.

The stock `grounding` lens is not used: it asks about duplicate tickets and
features that already ship, which is triage of a filed item. Its useful
part, "is the premise true", is in the architect lens.

The starting text is the draft that the replay measured.

### D4. Check the resolved roster with `revmux config`

Before the first round of a run, the driver runs
`revmux config --config-dir <tree>` and reads the entry of `opsx-spec`: two
roster entries, both stage runners. A revmux too old for `--config-dir` or
for `stages:` fails this check, and so does a damaged install. The revmux
skill's own preflight, given the same `--config-dir` and profile, then
checks that the `codex` and `claude` CLIs exist. A failure is a question to
the user, as "revmux is not installed" is today.

When `./.revmux/prompts/profiles/opsx-spec.md` or a `./.revmux/lenses/`
file with a shipped name exists, the driver names it in the report. It is
an override, not an error.

### D5. The decision is asked for in step 1, not enforced by a schema

Step 1 adds to the argument of `openspec-propose`: write `design.md` for
this change, also when the schema calls it optional, and give it a section
"Architecture decision" with one of proceed / refactor first / simplify and
the repository paths that support it.

- Refactor first, inside the scope: the refactor is the first task group.
- Refactor first, beyond what the prompt asked for: one question to the
  user before step 2 commits, because it changes the scope.
- A run that starts at step 3: if `design.md` is missing or has no such
  section, the driver adds it through `openspec-update-change`, commits,
  and then reviews.

Alternatives:

- *Rules in `openspec/config.yaml`.* They only add text to the artifact
  instructions, exactly as step 1 does, but the driver would have to edit a
  project file to be portable. Rejected.
- *A forked schema with a decision artifact.* `openspec status` checks only
  that the file exists, so it enforces nothing more, and the fork has to be
  maintained. Rejected.

### D6. Strict validation is a gate before every round and before apply

`openspec validate <change> --type change --strict --no-interactive` runs
before round 1 and after each batch of artifact edits: in step 4, after a
council or user decision, and in steps 8 and 11 when a fix edits an
artifact. What it reports is fixed like an obvious finding. It checks the
delta format, not traceability, so it does not replace the coherence lens.

### D7. Step 4 edits artifacts through `openspec-update-change`

Round 2 of `council-readonly-dirs` found "proposal.md was left out of the
fixes". The skill exists for that and `SKILL.md` already names it for steps
8 and 11. If the skill is not installed, the driver edits the artifacts
directly and keeps today's rule: sweep the same shape across every
artifact.

### D8. The loop: one round, at most one automatic recheck

Step 5 changes from "if step 4 committed, go to step 3" to:

1. After the triage of round 1, a **recheck is needed** when a fixed
   finding was major or critical after the triage, or when any fix or
   decision changed a requirement, a scenario or the architecture decision.
   The second test does not look at the severity label: the replay's verify
   stage lowered one known major to minor.
2. Not needed: go to step 6.
3. Needed: one round with the same profile. Its scope is the fix commits
   (`git diff <reviewed commit>..HEAD`) and names the scenarios, tasks and
   documentation tasks those commits touch.
4. After the recheck: minors are fixed and the run goes to step 6. A major
   or critical finding that is not rejected is always a question for the
   council or the user, also when one fix is visible, with "review again"
   as one option. Step 6 starts only after the decision is applied. Another
   round runs only when the decision asks for it.

A degraded round is run again and does not count (unchanged, "Keep going").
The sentence in the Council section becomes: the next review round judges
the result when the step's loop rule starts one.

Alternatives:

- *Loop until a round changes nothing* (today). Five rounds on the last
  change, four of them without a major. Rejected.
- *revmux's loop mode for the spec review.* It stops on zero gating
  findings and caps at five rounds, and its profile switch between `final`
  and `comprehensive` is written for code. Rejected for this step.
- *Never recheck.* A fix of a major rewrites requirements nobody has
  reviewed. Rejected.

### D9. Same-failure findings are merged in the triage

Synthesis left the replay's "load nothing" defect as two findings, one at
`tasks.md` and one at `design.md`, because it merges by place. The triage
merges by failure and remedy and keeps both places. Shipping a synthesis
prompt of our own would fork a revmux file that changes between releases.

### D10. The scope carries the pointers

The scope file of each round names `context/brief.md` of that round and the
"Architecture decision" section of `design.md`, after the exclusions that
`SKILL.md` already requires. The driver writes no `input/profile.md`.

### D11. The benchmark is manual, with a setup that ordinary tests run

```
tests/fixtures/opsx-spec-bench/repo/      a small project and one OpenSpec change
tests/fixtures/opsx-spec-bench/key.md     the planted items and how to score
tests/fixtures/opsx-spec-bench/RESULTS.md the recorded baseline
tests/opsx-spec-bench.sh                  setup | run
```

- The fixture change has three planted items: a false statement about the
  existing code that the design builds on, a feature added to a function
  that must be split first, and a control: an unusual choice that the
  design justifies correctly.
- `setup <dir>` builds a Git repository in `<dir>` with two commits, the
  project and then the change, and never copies `key.md` into it.
- `run` needs `revmux`: it calls `setup` in a temp folder, creates a task
  in a temp `--tasks-dir`, writes the scope and goal, launches one round
  with the shipped tree, and prints the time and tokens of each stage and
  each finding with its sources, severity and verdict.
- Scoring is by a reader with `key.md`: for each planted item, raised or
  not, and the final severity; for the control, reported as major or not.
- `tests/opsx-flow_test.sh` runs `setup` (it needs only `git`) and, when
  `revmux` is installed, the resolution check of D4. Without `revmux` that
  check is skipped with a message.

A model run costs minutes and tokens and its result varies, so `run` is not
part of the test suite.

## Risks / Trade-offs

- [The profile names models that will be replaced] → revmux's own profiles
  have the same property. D4 reports a profile that no longer resolves, and
  a project can override the file. The README names the models.
- [The measurement is one replay on one change] → D11 gives a repeatable
  check; the baseline is recorded with the revmux version and the date.
- [The cap lets a defect through that a third round would catch] → the
  verify step and the final review still run on the implementation, and a
  blocker after the recheck always reaches a decider.
- [`--config-dir` hides the user's `~/.config/revmux`] → documented; knobs
  the flow needs are flags already (`--hard-timeout=45m`).
- [A project override of `opsx-spec` changes the roster silently] → the
  report names every override (D4).
- [The reviewers find no design objection because the lens does not push,
  not because the design is right] → the benchmark's prerequisite-refactor
  item measures exactly this.

## Migration Plan

The plugin loads in place from the marketplace directory, so the new text
applies at the next session start. Rollback is a revert of the commits. A
run of an older change that resumes at step 3 gets the new profile and the
decision check of D5.
