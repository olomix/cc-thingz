# Proposal

## Why

The spec review of opsx-flow (step 3) runs the revmux `expert` profile: two
reviewers at `xhigh`, each with eight lenses written for code. On the last
change, `council-readonly-dirs`, that took five rounds of 23–34 minutes and
about 32M tokens, the rounds after the first found only minors (many of them
in text an earlier fix wrote), and no finding in any round asked whether the
design was right. The stock `architecture` lens forbids that question, and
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
- Before the first round the driver checks that revmux resolves the profile
  with its whole roster and both stages, and stops with a question if not.
- Step 1 asks the proposer for an architecture decision in `design.md`:
  proceed, refactor first, or simplify, with evidence from the code. A run
  that starts at step 3 adds a missing decision before the first round.
- The driver runs `openspec validate <change> --type change --strict
  --no-interactive` before the first review round and after every batch of
  artifact edits, in every step that edits artifacts.
- Fixes to the artifacts in step 4 go through `openspec-update-change`, so a
  fix reaches every artifact it affects.
- The spec review loop is capped. A round whose accepted fixes were minor
  and changed no requirement or scenario ends the loop. Otherwise one
  recheck round runs on the fix. A major or critical finding of the recheck
  becomes a question for the council or the user; apply never starts with
  such a finding open.
- Triage merges findings that name the same failure and the same remedy at
  different places.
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

- `plugins/opsx-flow/skills/opsx-flow/SKILL.md`: steps 1, 3, 4 and 5, the
  triage rules, the step that runs after a council decision, and "Keep
  going".
- New files under `plugins/opsx-flow/skills/opsx-flow/revmux/`: the profile
  and the two lenses.
- `tests/opsx-flow_test.sh`: checks of the shipped tree and of the skill
  text; a resolution check that is skipped when `revmux` is not installed.
- New `tests/fixtures/opsx-spec-bench/` and `tests/opsx-spec-bench.sh`.
- `README.md`: the opsx-flow section. `plugin.json`: version 0.4.0.
- Dependencies: a revmux with `--config-dir` and a `stages:` block in a
  profile (checked with v0.6.0), the `openspec-update-change` skill, and
  the `codex` and `claude` CLIs with the models the profile names.
