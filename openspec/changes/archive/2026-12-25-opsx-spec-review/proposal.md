# Proposal

## Why

The spec review of opsx-flow (step 3) runs the revmux `expert` profile: two
reviewers at `xhigh`, each with eight lenses written for code. On the last
change, `council-readonly-dirs`, that took eight rounds of 20–34 minutes,
202 minutes and about 47M tokens in all. The rounds after the first found
only minors (many of them in text an earlier fix wrote), and no finding in
any round asked whether the design was right. The stock `architecture` lens forbids that question, and
`bugs`, `comments` and `quality` look for code that does not exist yet.

A replay of round 1 on the same proposal with a draft profile written for a
plan took 9.4 minutes and 1.8M tokens against 27 minutes and 5.5M, and found
all three known majors. This change ships that profile and shortens the loop.

## What Changes

- The plugin ships its own revmux prompt tree inside the skill directory: a
  profile `opsx-spec` and two lenses, `opsx-spec-architect` and
  `opsx-spec-coherence`. Step 3 passes the tree with `--config-dir` and
  `--profile=opsx-spec`. **BREAKING** for a user who relied on prompts under
  `~/.config/revmux` in the spec review: `--config-dir` replaces that layer
  for these rounds. A project's own `.revmux/` still wins.
- Before the first round the driver checks that revmux resolves its
  configuration both with the shipped tree and without it, and stops with a
  question if not. It passes the user's task archive root to the spec
  rounds, so one change keeps one archive. When the plugin is installed
  from the repository under review, the tree is used without a question
  only if the branch did not change it.
- Step 1 asks the proposer for an architecture decision in `design.md`:
  proceed, refactor first, or simplify, with evidence from the code. A run
  that starts at step 3 adds a missing decision before the first round, and
  creates `design.md` when the change has none.
- The driver runs `openspec validate <change> --type change --strict
  --no-interactive` before the first review round, before apply, and
  before every commit that edits an artifact.
- Fixes to the artifacts in step 4 go through `openspec-update-change`, so a
  fix reaches every artifact it affects. An accepted finding or decision
  stands in for the confirmation that skill asks of a user.
- The spec review loop is capped. A round whose accepted fixes were minor
  and changed no requirement, scenario or architecture decision ends the
  loop. Otherwise one recheck round runs on the fix. A major or critical
  finding of the recheck that the triage does not reject is never fixed on
  the spot: it becomes a question for the council or the user whose options
  are fixes, each followed by apply or by one last review. Apply never
  starts with such a finding open. A degraded round caused by a model that
  is gone is a question to the user at once.
- Spec review rounds pass `--idle-timeout=7m` as a flag, and a round that
  degrades because a reviewer stalled runs again with `--idle-timeout=10m`.
  On this change's own review the Codex reviewer was stopped twice after 2
  minutes of silence and the round lost it, and a later round showed two
  silences of 300 seconds after which Codex went on by itself. The final
  review is unchanged.
- Triage merges findings that name the same failure and the same remedy at
  different places, with the highest severity among them.
- The "Keep going" row for the launcher's exit 3 recovers an archived
  report before any rerun (an older defect in a table this change edits).
- The scope of every spec review round names the brief and the design's
  decision section, because revmux's verify stage reads the scope and not
  the goal or the context.
- A manual benchmark: fixture sources under `tests/fixtures/`, a script that
  builds a temporary repository with a planted false premise, a missing
  prerequisite refactor and a control, and a recorded baseline.

Out of scope: the abstractions lens and the final review (steps 10–12), and
the `architecture-index` plugin. They are separate later changes.

## Capabilities

### New Capabilities

- `spec-review`: how opsx-flow reviews the planning artifacts of an OpenSpec
  change before any code exists — the shipped revmux profile and lenses, the
  checks before a round, the architecture decision the review reads, how
  fixes are applied, and when the review loop ends.

### Modified Capabilities

None.

## Impact

- `plugins/opsx-flow/skills/opsx-flow/SKILL.md`: the authorization
  paragraph, steps 1, 3, 4, 5 and 6, the validation gate in steps 8, 10 and
  11, the triage and recurrence rules, the step that runs after a council
  decision, "Review timeout" and "Keep going". One line of
  `council-rules.md`: the sequel of a `CUSTOM` outcome.
- New files under `plugins/opsx-flow/skills/opsx-flow/revmux/`: the profile
  and the two lenses.
- `tests/opsx-flow_test.sh`: checks of the shipped tree and of the skill
  text; a resolution check that is skipped when `revmux` is not installed.
- New `tests/fixtures/opsx-spec-bench/` and `tests/opsx-spec-bench.sh`.
- `README.md`: the opsx-flow section. `plugin.json`: version 0.4.0.
- `openspec/changes/opsx-spec-review/drafts/`: the profile and lens text
  that the replay measured, the starting point of the shipped files.
- Dependencies: a revmux with `--config-dir` and a `stages:` block in a
  profile (checked with v0.6.0), and the `codex` and `claude` CLIs with the
  models the profile names. The `openspec-update-change` skill is used
  when installed.
