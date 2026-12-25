# Spec Delta

## Purpose

Defines how opsx-flow reviews the planning artifacts of an OpenSpec change
before any code exists: the revmux profile and lenses it ships, the checks
it makes before a round, the architecture decision the review reads, how
fixes reach the artifacts, and when the review loop ends.

## ADDED Requirements

### Requirement: The plugin ships a revmux profile for a plan
The plugin SHALL ship, inside the skill directory, a revmux prompt tree with
a profile `opsx-spec` and the lenses that profile names. The profile SHALL
name two reviewers on two different model vendors, give both the same
lenses, and set the synthesis and the verify stage explicitly. The profile
SHALL name no lens that the tree does not ship.

#### Scenario: The tree is complete
- **WHEN** the shipped prompt tree is read
- **THEN** it holds the profile `opsx-spec` and one lens file for every lens the profile names
- **AND** the profile's roster has two entries with the same lens list, one on a `codex/` runner and one on a `claude/` runner
- **AND** the profile sets both `stages.synthesis` and `stages.verify`

#### Scenario: revmux resolves the tree
- **WHEN** `revmux config` runs with `--config-dir` set to the shipped tree in a repository that has no `.revmux/prompts` of its own
- **THEN** its output lists the profile `opsx-spec` with both roster entries and both stage runners, and both shipped lenses

### Requirement: The lenses judge the plan, not its prose
The lens `opsx-spec-architect` SHALL direct a reviewer to judge the design
against the existing code. The lens `opsx-spec-coherence` SHALL direct a
reviewer to judge whether the artifacts form one plan that delivers the
brief. The profile SHALL exclude wording, section order and task numbering
from the findings.

#### Scenario: The architect lens allows a design objection
- **WHEN** the lens `opsx-spec-architect` is read
- **THEN** it asks for the premises about existing code to be checked against the code
- **AND** it asks whether a preparatory refactor or a simpler design that reuses existing code would serve the change better, with evidence from the repository

#### Scenario: The coherence lens covers documentation
- **WHEN** the lens `opsx-spec-coherence` is read
- **THEN** it asks for a task behind every scenario and for a documentation task behind every user-visible change

#### Scenario: Prose defects are excluded
- **WHEN** the profile body is read
- **THEN** it tells the reviewer not to report wording, section order or task numbering

### Requirement: The spec review runs the shipped profile
Every revmux round of the spec review SHALL run the profile `opsx-spec`
from the shipped tree, with the tree's absolute path as `--config-dir` on
every revmux command of that round. The driver SHALL NOT copy the tree into
the project or into the user's configuration directory. The final review
SHALL keep the revmux configuration it had before this capability.

#### Scenario: A spec review round
- **WHEN** the driver starts a round of the spec review
- **THEN** the revmux launch command carries `--profile=opsx-spec` and `--config-dir` with the shipped tree's absolute path
- **AND** no file is written under the project's `.revmux/prompts` or `.revmux/lenses`, or under the user's revmux configuration directory

#### Scenario: The final review is not affected
- **WHEN** the driver starts a round of the final review
- **THEN** the revmux commands of that round carry no `--config-dir` that names the shipped tree

### Requirement: The roster is checked before the first round
Before the first spec review round of a run the driver SHALL confirm with
`revmux config` and the shipped tree that the profile `opsx-spec` resolves
with two roster entries and both stage runners. If it does not, the driver
SHALL NOT start the round and SHALL ask the user, naming what is missing.
If the project's own `.revmux/` supplies the profile or a lens, the driver
SHALL name that override in the report.

#### Scenario: The profile does not resolve
- **WHEN** `revmux config` with the shipped tree does not list `opsx-spec`, or lists it without both roster entries or both stage runners
- **THEN** the driver starts no review round
- **AND** the driver asks the user and names the missing part

#### Scenario: The project overrides a shipped file
- **WHEN** the project's `.revmux/` holds a profile `opsx-spec` or a lens with a shipped lens's name
- **THEN** the round runs with the project's file
- **AND** the final report names the overridden file

### Requirement: The design records an architecture decision
The driver SHALL ask the proposer to write `design.md` for every change,
with one architecture decision: proceed, refactor first, or simplify, and
the evidence for it as paths in the repository. A refactor inside the
change's scope SHALL be the first tasks. A refactor outside it SHALL become
a question to the user before the artifacts are committed. A run that
starts at the spec review SHALL add a missing decision before the first
round.

#### Scenario: A new proposal
- **WHEN** the driver runs the propose step
- **THEN** `design.md` exists and states one of proceed, refactor first or simplify, with at least one repository path as evidence

#### Scenario: A prerequisite refactor in scope
- **WHEN** the decision is "refactor first" and the refactor serves only what the change needs
- **THEN** the first task group of `tasks.md` is that refactor

#### Scenario: A refactor outside the scope
- **WHEN** the decision is "refactor first" and the refactor goes beyond what the original prompt asked for
- **THEN** the driver asks the user before it commits the artifacts

#### Scenario: A run that starts at the spec review
- **WHEN** the run starts at the spec review and `design.md` is missing or states no such decision
- **THEN** the driver adds the decision before the first review round and commits it

### Requirement: The artifacts pass strict validation before they are reviewed
The driver SHALL run `openspec validate <change> --type change --strict
--no-interactive` before the first spec review round and after every batch
of edits to the artifacts, in every step that edits them. It SHALL fix what
the command reports before it starts a review round or the apply step.

#### Scenario: Validation fails before a round
- **WHEN** strict validation reports an error or a warning before a review round
- **THEN** the driver fixes the artifacts and validates again before it starts the round

#### Scenario: Artifacts edited after the implementation
- **WHEN** a fix in the verify step or the final review edits an artifact
- **THEN** the driver runs strict validation before it commits that fix

### Requirement: Artifact fixes of the spec review keep the artifacts coherent
The driver SHALL apply every accepted fix of the spec review to the
artifacts through the `openspec-update-change` skill, so that each artifact
the fix affects is revised in the same commit.

#### Scenario: A fix that touches several artifacts
- **WHEN** an accepted finding changes a requirement that the proposal, the design and a task also state
- **THEN** the fix commit revises every one of those artifacts

### Requirement: Findings with one failure are triaged once
The driver SHALL treat findings that name the same failure and the same
remedy as one finding, whatever places they cite, and SHALL keep every
cited place on it.

#### Scenario: Two places, one failure
- **WHEN** a round returns two findings that describe the same failure and the same remedy at two different places
- **THEN** the triage handles them as one finding with both places
- **AND** the report counts them as one

### Requirement: The scope of a round names the brief and the decision
The scope file of every spec review round SHALL name the path of the brief
as copied into the round's context and the section of `design.md` that
holds the architecture decision, beside the exclusions that the brief's
decisions and rejected findings give.

#### Scenario: The verify stage can reach the decisions
- **WHEN** the driver writes the scope file of a spec review round
- **THEN** the file names the brief's path in the round's context directory and the decision section of `design.md`

### Requirement: The spec review loop is capped
After the triage of the first round the driver SHALL start one recheck
round only if a fixed finding was major or critical, or a fix changed a
requirement, a scenario or the architecture decision. Otherwise it SHALL go
on to apply. The recheck SHALL review the fix commits, with the scenarios,
tasks and documentation tasks they affect. The driver SHALL start no
further spec review round unless a decision asks for one. A degraded round
SHALL be run again and SHALL NOT count.

#### Scenario: Only minor editorial fixes
- **WHEN** every fixed finding of the first round was minor and no fix changed a requirement, a scenario or the architecture decision
- **THEN** the driver starts no further spec review round and goes on to apply

#### Scenario: A major finding was fixed
- **WHEN** a fixed finding of the first round was major or critical
- **THEN** the driver runs one recheck round whose scope is the fix commits

#### Scenario: A minor fix that changes behavior
- **WHEN** every fixed finding was minor and one fix changed a scenario
- **THEN** the driver runs one recheck round

#### Scenario: The recheck is clean or has minors only
- **WHEN** the recheck returns no major or critical finding
- **THEN** the driver fixes the accepted minors, starts no further round and goes on to apply

#### Scenario: A degraded round
- **WHEN** a spec review round ends degraded
- **THEN** the driver runs that round again
- **AND** the degraded run does not count as the first round or as the recheck

### Requirement: Apply never starts with a blocker open
A major or critical finding that the recheck returns and the triage does
not reject SHALL become a question for the council, or for the user where
no council can run, with "review again" among the options. The driver SHALL
NOT start the apply step until the decision is applied, and SHALL run a
further spec review round only if the decision asks for one.

#### Scenario: The recheck returns a major finding
- **WHEN** the recheck returns a major finding that the triage does not reject
- **THEN** the driver puts it to the council or the user as a question, also when it sees one fix
- **AND** the apply step does not start before the decision is applied

#### Scenario: The decision asks for another round
- **WHEN** the decision on such a finding is to review again
- **THEN** the driver runs one more spec review round on the fix commits and treats its result by the same rule

#### Scenario: A council decision in the first triage
- **WHEN** a council decision of the first round's triage changes a requirement
- **THEN** the change counts toward the one recheck, and the driver starts no round only because a council decided
