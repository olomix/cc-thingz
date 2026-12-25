# Proposal

## Why

No review step of opsx-flow asks whether a change uses the abstractions the
codebase already has. The stock revmux `architecture` lens only enforces
existing patterns, and the architect lens of the spec review asks about
reuse as one question among seven: the measured rounds gave no such
finding. A change that caches through Redis directly beside a cache
abstraction with metrics passes every round. The same gap exists the other
way: a change that removes the last use of a part of an abstraction leaves
that part, its tests and its docs behind.

Two more things are in the way. Reviewers find the abstractions again by
search in every round and can miss one, because no project document lists
them. And steps 10 and 11 of the skill give two different answers to what
the next final-review round reviews and when the loop stops.

## What Changes

In the opsx-flow plugin:

- A new revmux lens `opsx-abstractions`. It lists what the change needs,
  finds the existing abstraction for each need, and reports each bypass in
  one of four classes: use it, extend it, narrow it, go around it. It also
  reports code that the change leaves without a caller, code that only
  tests call included. It looks only at what the change touches.
- The spec review profile `opsx-spec` gets that lens as a third lens on
  both reviewers. The reuse questions leave the architect lens.
- The final review starts with one extra revmux round, before the stock
  loop: profile `opsx-impl-abstractions`, two reviewers, only that lens,
  its own revmux task. It runs again only when a later fix changes a shared
  contract, or a use or a bypass of one.
- Triage rules for these findings: a fix is made without a decision only
  when the existing abstraction gives equivalent behavior, or when the
  removed part became unused by this change, is private, and no test
  protects a supported contract. Every other case is decided by the
  council or the user. A refactor that only this change needs becomes
  tasks; an independent refactor stops the run before apply.
- The propose step asks `design.md` for the abstractions the change touches,
  each with its class, and `tasks.md` for a task that updates the
  architecture index when the change adds, extends, narrows or removes a
  shared abstraction and the project has an index.
- Review scopes name `docs/architecture.md` and the entries the change
  touches when the project has an index (the file has a `## Index`
  section). Without one the lens works by search and the
  final report says so once. A mismatch between index and code that the
  change did not cause is reported and not fixed.
- **BREAKING** for the final review loop: steps 10 to 12 follow the revmux
  skill's loop mode. Every round reviews the whole diff from the base of
  the implementation (the run's start commit stays the undo point only),
  only critical and major findings start another round, and the
  loop ends at five rounds. The sentence of step 11 that repeats the review
  after every commit, on the fix commit only, is removed.
- The preparation of the shipped prompt tree (the in-checkout check, the
  archive root, the two configuration checks) moves out of step 3 into a
  section of its own, because step 10 now needs it too.
- The benchmark script covers a second fixture: an implemented change with
  a duplicate of an existing mechanism and a justified bypass as a control.
  The script is renamed, since it no longer serves the spec profile only.

A new plugin `architecture-index`, with one skill of that name:

- The first run writes `docs/architecture.md`: an index of the shared
  abstractions and patterns of the whole repository. Each entry has a name,
  a location and a rule of one or two lines. A header says how to use the
  file, when to change it and what belongs in it.
- It adds a short pointer, with the trigger, to `CLAUDE.md` and `AGENTS.md`
  where those files exist and have none, and one line to the `context` of
  `openspec/config.yaml` when the project uses OpenSpec.
- A later run compares the index with the code and reports the
  differences.
- An existing hand-written `docs/architecture.md` keeps its content.
  Symbolic links are followed, a file that two names share gets one
  pointer, and a second run adds nothing.

opsx-flow never creates the index.

## Capabilities

### New Capabilities

- `abstractions-review`: how opsx-flow checks that a change uses, extends or
  narrows the abstractions the codebase has: the lens, where it runs in the
  spec review and the final review, how its findings are triaged, what the
  design must record, and how the architecture index reaches a round.
- `final-review`: how opsx-flow reviews the implementation: the order of
  the abstractions round and the loop, what a round of the loop reviews,
  and when the loop ends.
- `architecture-index`: the `docs/architecture.md` index of shared
  abstractions: its format, how the skill creates it, where it puts the
  pointers, and what a later run reports.

### Modified Capabilities

- `spec-review`: the shipped profile gives each reviewer three lenses, not
  two, and the architect lens no longer carries the reuse question. The
  rules for the shipped tree (its `--config-dir`, the archive root, the
  two configuration checks, the tree inside the checkout, the idle timeout,
  a model that is gone) hold for every round of a shipped profile, so also
  for the abstractions round of the final review.

## Impact

- `plugins/opsx-flow/skills/opsx-flow/SKILL.md`: step 1, step 3 (the
  preparation moves out), steps 10 to 12, Triage, The brief, Report, Review
  timeout, Keep going; a new section for the prompt tree.
- `plugins/opsx-flow/skills/opsx-flow/revmux/`: new lens
  `lenses/opsx-abstractions.md`, new profile
  `prompts/profiles/opsx-impl-abstractions.md`, edits to
  `prompts/profiles/opsx-spec.md` and `lenses/opsx-spec-architect.md`.
- New `plugins/architecture-index/` with a skill, one script and a header
  template; a new entry in `.claude-plugin/marketplace.json`.
- `tests/opsx-spec-bench.sh` becomes `tests/opsx-bench.sh`; new fixture
  `tests/fixtures/opsx-abstractions-bench/`; `tests/opsx-flow_test.sh`
  extended; new `tests/architecture-index_test.sh`.
- `README.md`: the opsx-flow section, a new architecture-index section, the
  Development commands. `plugins/opsx-flow/.claude-plugin/plugin.json`:
  version 0.5.0.
- Main spec `openspec/specs/spec-review/spec.md`: eight requirements
  change.
- Dependencies: unchanged for opsx-flow. The new plugin's script is plain
  Bash 3.2 with no tool beyond the POSIX ones.
