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

- The change adds static prompt files and edits text of `SKILL.md` (the
  authorization paragraph, steps 1, 3, 4, 5, 6, 8, 10 and 11, the triage and
  recurrence rules, "Review timeout" and "Keep going") and one line of
  `council-rules.md`. It changes no line of `scripts/council.sh`.
- The repository has no code that composes a revmux call: the driver does
  that by following the revmux skill. So there is no helper to extend and
  none to duplicate.
- The one new script, the benchmark, is test tooling under `tests/`, beside
  the existing `tests/*.sh` and `tests/fixtures/`.

## Goals / Non-Goals

**Goals:**

- The first spec review round takes about a third of the time of an
  `expert` round and keeps its recall of major findings.
- A spec review has at most two automatic rounds, and at most one more
  that a decision asks for.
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
skill's `preflight.sh` and `task-state.sh`, `revmux config`, `revmux new`,
the launch and `revmux web`. The tree holds no `config` file. The profile
is named on the launch (`--profile=opsx-spec`) and, as a first argument
with no option name, on `preflight.sh`; `task-state.sh` takes no profile.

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
and the `config` file under `~/.config/revmux` do not apply. The README
says so. The project layer still wins, which is how a project overrides a
shipped file.

**The task archive.** `tasks-dir` is a knob of that `config` file, so
without care a user who keeps the archive outside the repository would get
spec rounds under `./.revmux/tasks` and final rounds in their own root: two
histories for one task, and untracked files in a project that does not
ignore that folder. Before round 1 the driver reads `paths.tasks_dir` from a
plain `revmux config` (no `--config-dir`), run in the checkout under
review, and passes it as an absolute
`--tasks-dir` on every spec review command that accepts it: `revmux config`,
`revmux new`, the launch, `revmux web` and `task-state.sh`. `preflight.sh`
takes `--config-dir` and the profile only and rejects any other option, as
the revmux skill's own rule 6 says. Step 10 is unchanged and resolves the
same root by itself.

One exception: when the branch changes `.revmux/`, the revmux skill runs
the round from a temporary checkout of the merge base. `paths.tasks_dir`
read there points into that checkout, which is deleted after the round. In
that case the root comes from that skill's own isolation rule: the
`tasks-dir` knob's value read in the base checkout, joined to the reviewed
checkout's top level when it is relative. The task keeps that root for all
its rounds.

**A tree inside the reviewed checkout.** In a repository that hosts the
plugin (this one), `${CLAUDE_SKILL_DIR}/revmux` is inside the checkout under
review. The revmux skill's rules check stops and asks for such a
`--config-dir`, because a branch could then review itself under prompts it
edits. The driver answers that check itself: when
`git rev-parse --show-toplevel` contains the tree, it runs
`git diff --quiet <merge-base> -- <tree>`. Unchanged: use the tree, and say
in the report that it came from the reviewed checkout. Changed: one question
to the user per run. Its options are the branch's tree and stopping the
run, and also the merge base's tree (a temporary `git worktree` of the
merge base, kept for every round and rerun of the spec review and removed
when the spec review ends) when the merge base holds the profile at that
path. A branch that adds the tree for the first time, as this
change does, has no such base. The check runs before D4's.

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
because a stage that is not set takes the runner of a stage prompt file, if
a project has one with a model, and the profile's base model otherwise.

Alternatives:

- *Keep both at `xhigh`.* It is the measured bottleneck. Rejected.
- *One agent per lens.* It doubles the cost or loses the second vendor on
  each lens. Rejected.
- *Verify on the base model.* The replay's verify on Opus rejected nothing,
  and neither did `expert`'s verify on its round 1, so there is no evidence
  yet that the costlier verifier decides differently. D11's benchmark
  records the verdicts, so a later change can compare verifiers on it.

### D3. A new profile body and two new lenses

The body of `expert` tells a reviewer not to report "a design decision that
is plainly the point of what is under review" and missing docs the
project's rules do not ask for. A plan review wants both, so the body is
written new: who the reviewer is (the architect who signs the plan), the
read-only rule, the five context paths, a severity bar for a plan, and what
not to report (wording, order, numbering, a detail left to implementation).

The read-only rule is kept from `expert` word for word in substance: do not
modify, delete, move, stage or commit anything, do not write a file through
a shell redirect, do not run tests, builds or linters. revmux composes only
the selected body and its lenses, and its Claude reviewer has a shell, so
the body is the only place that says it.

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

The starting text is the draft that the replay measured. It is in this
change as `drafts/opsx-spec.md`, `drafts/opsx-spec-architect.md` and
`drafts/opsx-spec-coherence.md`; the tasks copy these files and then make
the edits the tasks name.

### D4. Check both configurations before the first round

Before the first round of a run the driver runs two commands:

1. `revmux config --config-dir <tree> --tasks-dir <root>`: it must succeed
   and list `opsx-spec`. A revmux too old for `--config-dir` or for
   `stages:` fails here, and so does a damaged install.
2. `revmux config` with no `--config-dir`: it must succeed. This is the
   configuration of step 10. revmux validates every profile it loads, so a
   project that copied `opsx-spec.md` into `.revmux/prompts/profiles/` to
   change a model, without the two lens files, makes every later plain
   revmux call fail with "unknown lens", the final review included.

Then the revmux skill's own preflight, given the same `--config-dir` and
profile, checks that the CLIs the resolved roster needs exist. A failure of
any of the three is a question to the user that names the cause.

The run-time check does not test the shape of the roster: a project
override may change it on purpose. The exact roster and stage runners of
the *shipped* file are checked in the test suite, against D2.

When the project layer that the round runs with holds
`prompts/profiles/opsx-spec.md` or a `lenses/` file with a shipped name, and
both configurations resolve, the driver names it in the report. It is an
override, not an error. The project layer is the checkout's `.revmux/`,
except when the branch changes `.revmux/`: the revmux skill then runs the
round from a checkout of the merge base, the branch's file is not used, and
the report says that instead.

The README states the rule behind command 2: every lens that an overriding
profile names must resolve in both configurations. A copy that keeps the
shipped roster therefore needs both shipped lens files in `.revmux/lenses/`;
a profile that names only stock lenses needs none.

A model the profile names that no longer exists is not visible to
`revmux config`; it shows as a failed or degraded reviewer, and the driver
then asks the user at once, not after three tries. Where the model error
is found depends on the reviewer. For a Codex reviewer revmux copies the
CLI's diagnostic into the degrade reason. For a Claude reviewer the reason
is only "exited 1" or "returned no structured output", and the model error
is an assistant message in that reviewer's raw log in the round's `agents/`
folder. So before any rerun of a degraded round the driver reads the reason
and, for a Claude reviewer, that raw log and the retry log beside it.

### D5. The decision is asked for in step 1, not enforced by a schema

Step 1 adds to the argument of `openspec-propose`: write `design.md` for
this change, also when the schema calls it optional, and give it a section
"Architecture decision" with one of proceed / refactor first / simplify and
the repository paths that support it.

- Refactor first, inside the scope: the refactor is the first task group.
- Refactor first, beyond what the prompt asked for: one question to the
  user before the commit, because it changes the scope.

A run that starts at step 3 checks the same content, not the heading: one
of the three outcomes and at least one repository path. What is missing is
added before the first round, under the same two refactor rules:

- `design.md` exists: revise it (D7's path). The requirement of this check
  is the confirmation for that revision and for the tasks an in-scope
  refactor adds; only the out-of-scope refactor is a question.
- `design.md` is missing: `openspec-update-change` only revises existing
  files, so the driver creates the file from
  `openspec instructions design --change <name> --json` and its template,
  then commits.

The driver keeps the name of the section that holds the decision, which in
an older design need not be "Architecture decision", for D10.

Alternatives:

- *Rules in `openspec/config.yaml`.* They only add text to the artifact
  instructions, exactly as step 1 does, but the driver would have to edit a
  project file to be portable. Rejected.
- *A forked schema with a decision artifact.* `openspec status` checks only
  that the file exists, so it enforces nothing more, and the fork has to be
  maintained. Rejected.

### D6. Strict validation is a gate before every round, before apply, and before every artifact commit

`openspec validate <change> --type change --strict --no-interactive` runs:

- before round 1 of the spec review;
- on entry to step 6, also when the run starts there;
- before every commit that edits a planning artifact: the entry check of
  step 3, step 4, after a council or user decision, step 8, each iteration
  of step 10's loop (which commits inside the revmux skill's loop mode),
  and step 11. This list is also the list of D7.

A commit of `openspec-apply-change` that only marks tasks done is exempt.

The gate is the exit status. A zero exit with informational lines is valid.
A failure with one repair is fixed like an obvious finding. A failure with
two valid repairs, or one whose repair changes the scope (a `skip_specs`
marker beside spec files: delete the files or remove the marker), is one
question to the user, not to the council: the failing edits are not
committed yet, and a council hand-over needs a clean tree. After the answer
the driver repairs, validates again and commits. The command checks the
delta format, not traceability, so it does not replace the coherence lens.

### D7. Step 4 edits artifacts through `openspec-update-change`, with the run's authority

Round 2 of `council-readonly-dirs` found "proposal.md was left out of the
fixes". The skill exists for that and `SKILL.md` already names it for steps
8 and 11.

The skill says "Write only after the user confirms" and lets each revision
be rejected. `SKILL.md` today overrides only the planning boundary of
`openspec-propose` by name. It gets a second override: an accepted finding
or an applied decision is the confirmation for the revisions that carry it
out, so the driver asks nothing. If the skill proposes a revision the fix
does not call for, the driver does not write it and queues it as a
non-obvious question; the fix commit still holds every artifact the fix
itself affects. The override covers the steps of D6's list: the entry check
of step 3 and steps 4, 8, 10 and 11.

The skill never creates an artifact that has no file yet. When an accepted
fix needs one (the first delta spec of a change that skipped specs), the
driver settles the skip marker first, creates the file from
`openspec instructions <artifact> --change <name> --json` as in D5, and
uses the skill for the existing artifacts.

One policy when the skill is not installed: the driver edits the artifacts
directly and revises every artifact the fix affects in the same commit.
The spec states both paths.

### D8. The loop: one round, at most one automatic recheck, at most one more by decision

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

The rule for a blocker belongs to step 4 and the Triage section, because
step 4 fixes obvious findings and commits before step 5 is read:

4. In the triage of the recheck, invalid findings are rejected first. Every
   major or critical finding that remains is non-obvious by rule: nothing
   is edited for it, also when one fix is visible, and also when it is a
   first return under "Recurring findings". Minors are triaged as usual.
5. If no blocker remains, go to step 6.
6. Each option of a blocker's question is a concrete fix with its sequel:
   "fix A, then apply" or "fix A, then review the fix". There is no option
   that only reviews again: it would choose no fix, leave an empty range to
   review, and return the same question. Rejecting the finding stays
   possible, as for every question. A fix that is not one of the options (a
   council's `CUSTOM` outcome, a user's own text) states its sequel in the
   same words; when it states none, the sequel is "then review the fix".
   `council-rules.md` gets one line that asks for the sequel in a `CUSTOM`
   outcome.
7. The driver applies every decision of the recheck's triage first, later
   batches included. If any applied decision ends with "then review the
   fix", one round runs over all fix commits since the recheck; otherwise
   the run goes to step 6. That round is the last spec review round. Its
   triage follows item 4 too: nothing is edited for a blocker. A blocker
   it returns goes to the user, not the council, with fixes and "stop the
   run" as options.

So a spec review has at most three rounds: the first, the recheck, and one
that a decision asked for. A degraded round is run again and does not count
(unchanged, "Keep going"). The sentence in the Council section becomes: the
next review round judges the result when the step's loop rule starts one.

Alternatives:

- *Loop until a round changes nothing* (today). Eight rounds on the last
  change, seven of them without a major. Rejected.
- *revmux's loop mode for the spec review.* It stops on zero gating
  findings and caps at five rounds, and its profile switch between `final`
  and `comprehensive` is written for code. Rejected for this step.
- *Never recheck.* A fix of a major rewrites requirements nobody has
  reviewed. Rejected.
- *"Review again" as an option of its own.* See item 6. Rejected.

### D9. Same-failure findings are merged in the triage

Synthesis left the replay's "load nothing" defect as two findings, one at
`tasks.md` and one at `design.md`, because it merges by place. The triage
merges by failure and remedy, keeps both places, and gives the merged
finding the highest severity among them, as revmux's synthesis does for
what it merges; the loop rules of D8 read that severity. Shipping a
synthesis prompt of our own would fork a revmux file that changes between
releases.

### D10. The scope carries the pointers

The scope file of each round names `context/brief.md` of that round and the
section of `design.md` that holds the decision, by the name it has in that
file (D5), after the exclusions that `SKILL.md` already requires. The driver writes no `input/profile.md`.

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
  each finding with its sources, severity and verdict. revmux's exits 0 and
  1 are both a completed review. `run` reads `sources` from the report: a
  run where a reviewer is degraded or did not report is printed as
  incomplete and exits non-zero, and is neither scored nor used to change a
  lens; it is run again with the same files. A run where the verify stage
  failed for a group (an `agent_degraded` event in the verify stage, or a
  finding with the verdict `unverified`) is printed as "verify incomplete":
  its final severities are not scored.
- `run` prints two lists: what each reviewer raised, from
  `stages/1-found.json` of the round, and the final findings. revmux's
  synthesis can leave out a finding a reviewer raised, so "raised or not"
  is scored from the first list, and the item's fate in synthesis and
  verify from the second. A lens is changed only for an item that no
  reviewer raised.
- Scoring is by a reader with `key.md`: for each planted item, raised or
  not, and the final severity; for the control, reported as major or not.
- `tests/opsx-flow_test.sh` runs `setup` (it needs only `git`) and, when
  `revmux` is installed, the resolution check of D4. Without `revmux` that
  check is skipped with a message.

A model run costs minutes and tokens and its result varies, so `run` is not
part of the test suite. The script and the suite's resolution check take
the binary from `REVMUX_BIN`, as `council.sh` takes its tools from
`CODEX_BIN` and `CLAUDE_BIN`.

`RESULTS.md` is a regression baseline for the shipped files on this
fixture. It does not compare the two profiles: the "third of the time"
figure rests on the one historical replay in proposal.md.

### D12. Exits 3 and 2 recover an archived report first

"Keep going" today says to run the launcher again after exit 3. The revmux
skill requires a look at the round's archive first: when the overlay closed
after revmux wrote `findings.json`, the report is there and the round must
not run again. The row for exit 2 has the same gap: revmux archives a
finished review before it writes the report to stdout, so an exit 2 whose
stderr names a failed write of the report also has a complete archive. Both
rows are corrected while the table is edited for D4. These defects are
older than this change.

### D13. Spec rounds get a 7 minute idle timeout, and 10 minutes after a stall

revmux stops a reviewer that gives no output for its idle timeout, 2
minutes by default, tries it once more, and then marks it degraded. "Review
timeout" in `SKILL.md` says to leave that value at its default.

Observed on this change's own review, in the Codex session files:

- Round `01-spec` (`expert`, default limit): the Codex reviewer at `xhigh`
  worked normally, then gave no output for 2 minutes, in both attempts, and
  was degraded after 5m42s. The round went on with one reviewer.
- Round `02-spec-rerun` (`--idle-timeout=10m`): it completed on the first
  attempt in 8m40s. Its longest silence was 103 seconds.
- Round `03-after-fix` (`--idle-timeout=10m`): two silences of 300.0 and
  300.2 seconds. After each one the session went on, and the reviewer
  completed with 18 findings.

The two 300 second silences match a Codex stream that died and that Codex
dropped and opened again by itself after its own stream idle timeout. The
length of that timeout is read from the two measurements, not from Codex's
documentation. revmux resets its idle timer when the session file grows,
so a limit of 5 minutes would expire at the moment Codex recovers, and stop
a reviewer that was about to continue.

Not proven: that a dead stream is also what silenced round `01-spec`. A
dead stream is silent for more than 2 minutes, so it would explain it.

The decision rests on the cost of each error. Two false stops degrade a
reviewer, a degraded round does not count (D8), and the whole round runs
again: 10 to 30 minutes. A real hang under a longer limit costs only the
difference: 10 more minutes for two attempts at 7 minutes.
`opsx-spec` uses the same Codex reviewer at `xhigh`.

- Every spec review launch carries `--idle-timeout=7m` beside
  `--hard-timeout=45m`: clearly above the 300 seconds after which a Codex
  stream recovers.
- A round that degrades because a reviewer stalled is run again with
  `--idle-timeout=10m`. The slow detection of a real hang (20 minutes for
  two attempts) is paid only then.
- A flag, never a config file under `.revmux/`: the same reason as for
  `--hard-timeout`.
- Step 10 keeps the default. Its profiles and reviewers are different, and
  it belongs to a later change. The sentence "Leave `--idle-timeout` at its
  default" is narrowed to the final review.
- "Review timeout" also gets the diagnosis note: a Codex reviewer's log in
  the round's `agents/` folder stays empty until the reviewer finishes, so
  an empty log is not a hang; the live activity is in the newest session
  file under the Codex home.

Alternatives:

- *Keep the default and decide after the benchmark* (the earlier text of
  this plan). The stall is already observed with the reviewer the profile
  uses. Rejected.
- *5 minutes*, the value revmux gives agents that are silent while they
  think. It is equal to the measured recovery time of a Codex stream.
  Rejected.
- *10 minutes for every round.* A real hang then always costs 20 minutes
  before the round degrades. Rejected.
- *7 minutes also for the rerun.* If 7 is too short the rerun fails the
  same way, and "Keep going" asks the user only after three failures.
  Rejected.

## Risks / Trade-offs

- [The profile names models that will be replaced] → revmux's own profiles
  have the same property. `revmux config` cannot see a retired model; the
  round fails or degrades, and when the degrade reason or the reviewer's
  raw log shows a model error the driver asks the user at once (D4). A project can override the
  file. The README names the models.
- [The measurement is one replay on one change] → D11 gives a repeatable
  check; the baseline is recorded with the revmux version and the date.
- [The cap lets a defect through that a third round would catch] → the
  verify step and the final review still run on the implementation, and a
  blocker after the recheck always reaches a decider.
- [`--config-dir` hides the user's `~/.config/revmux`] → documented. The
  archive root is read from the ordinary configuration and passed as
  `--tasks-dir` (D1); the timeout is a flag already (`--hard-timeout=45m`).
  Other knobs of the user's `config` file do not apply to spec rounds.
- [A reviewer stalls at revmux's default idle timeout] → D13. The values
  rest on three rounds of one change; task 6.2 records the longest silence
  of each reviewer, so they can be corrected.
- [A longer idle timeout hides a real hang for longer] → at most 14 minutes
  for two attempts in the normal case, 20 in a rerun after a stall (D13).
- [A project override of `opsx-spec` changes the roster silently, or
  breaks plain revmux calls] → the report names every override, and D4's
  second command catches the broken case before a round starts.
- [The reviewers find no design objection because the lens does not push,
  not because the design is right] → the benchmark's prerequisite-refactor
  item measures exactly this.

## Migration Plan

The plugin loads in place from the marketplace directory, so the new text
applies at the next session start. Rollback is a revert of the commits. A
run of an older change that resumes at step 3 gets the new profile and the
decision check of D5.
