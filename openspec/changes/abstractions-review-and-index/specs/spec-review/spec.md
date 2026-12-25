# Spec Delta

## MODIFIED Requirements

### Requirement: The plugin ships a revmux profile for a plan
The plugin SHALL ship, inside the skill directory, a revmux prompt tree with
a profile `opsx-spec` and the lenses that profile names. The profile SHALL
name two reviewers on two different model vendors, give each of them
exactly the three lenses `opsx-spec-architect`, `opsx-spec-coherence` and
`opsx-abstractions`, and set the synthesis and the verify stage explicitly.

#### Scenario: The tree is complete
- **WHEN** the shipped prompt tree is read
- **THEN** it holds the profile `opsx-spec` and the lens files `opsx-spec-architect`, `opsx-spec-coherence` and `opsx-abstractions`
- **AND** the profile's roster has two entries, one on a `codex/` runner and one on a `claude/` runner, and each entry names exactly those three lenses
- **AND** the profile sets both `stages.synthesis` and `stages.verify`

#### Scenario: revmux resolves the tree
- **WHEN** `revmux config` runs with `--config-dir` set to the shipped tree in a repository that has no `.revmux/prompts` of its own
- **THEN** its output lists the profile `opsx-spec` with the runners of both roster entries and of both stages as the shipped file states them, and the three lenses

### Requirement: The lenses judge the plan, not its prose
The lens `opsx-spec-architect` SHALL direct a reviewer to judge the design
against the existing code, and SHALL leave the reuse of existing
abstractions to the lens `opsx-abstractions`. The lens `opsx-spec-coherence` SHALL direct a
reviewer to judge whether the artifacts form one plan that delivers the
brief. The profile SHALL exclude wording, section order and task numbering
from the findings.

#### Scenario: The architect lens allows a design objection
- **WHEN** the lens `opsx-spec-architect` is read
- **THEN** it asks for the premises about existing code to be checked against the code
- **AND** it asks whether a preparatory refactor or a simpler design would serve the change better, with evidence from the repository

#### Scenario: Reuse belongs to the abstractions lens
- **WHEN** the lens `opsx-spec-architect` is read
- **THEN** it does not ask the reviewer to search for an existing mechanism to reuse, and names the lens that does

#### Scenario: The coherence lens covers documentation
- **WHEN** the lens `opsx-spec-coherence` is read
- **THEN** it asks for a task behind every scenario and for a documentation task behind every user-visible change

#### Scenario: Prose defects are excluded
- **WHEN** the profile body is read
- **THEN** it tells the reviewer not to report wording, section order or task numbering

### Requirement: The spec review runs the shipped profile
Every revmux round of the spec review SHALL run the profile `opsx-spec`
with the shipped tree's absolute path as `--config-dir` on every revmux
command of that round. The driver SHALL NOT copy the tree into the project
or into the user's configuration directory. The review loop of the final
review SHALL keep the user's ordinary revmux configuration; only its
abstractions round uses the shipped tree.

#### Scenario: A spec review round
- **WHEN** the driver starts a round of the spec review
- **THEN** the revmux launch command carries `--profile=opsx-spec` and `--config-dir` with the shipped tree's absolute path
- **AND** no file is written under the project's `.revmux/prompts` or `.revmux/lenses`, or under the user's revmux configuration directory

#### Scenario: The final review is not affected
- **WHEN** the driver starts a round of the final review's loop
- **THEN** the revmux commands of that round carry no `--config-dir` that names the shipped tree

#### Scenario: The abstractions round of the final review
- **WHEN** the driver starts the abstractions round of the final review
- **THEN** its revmux commands carry the shipped tree as `--config-dir`

### Requirement: A silent reviewer gets more time before it is stopped
Every revmux round that runs a profile of the shipped tree, in the spec
review and in the final review, SHALL pass `--idle-timeout=7m` on the
launch command, as a flag and never through a configuration file. Such a
round that ends degraded because a reviewer was stopped for silence SHALL
be run again with `--idle-timeout=10m`. The review loop of the final review
SHALL keep revmux's own idle timeout.

#### Scenario: A spec review round
- **WHEN** the driver starts a round of the spec review
- **THEN** the launch command carries `--idle-timeout=7m` beside `--hard-timeout=45m`
- **AND** the driver writes no revmux configuration file

#### Scenario: A reviewer is stopped for silence
- **WHEN** a spec review round ends degraded and the reason says that a reviewer stalled
- **THEN** the driver runs the round again with `--idle-timeout=10m`

#### Scenario: The final review
- **WHEN** the driver starts a round of the final review's loop
- **THEN** the launch command carries no `--idle-timeout`

#### Scenario: The abstractions round of the final review
- **WHEN** the driver starts the abstractions round of the final review
- **THEN** the launch command carries `--idle-timeout=7m` beside `--hard-timeout=45m`
