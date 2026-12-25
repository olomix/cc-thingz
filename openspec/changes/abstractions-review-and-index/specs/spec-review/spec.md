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

### Requirement: Both revmux configurations are checked before the first round
Before the first round of each shipped profile in a run, `opsx-spec` and
`opsx-impl-abstractions`, the driver SHALL confirm that `revmux config`
succeeds with the shipped tree and lists that profile, and that
`revmux config` succeeds without the shipped tree. If
either fails, the driver SHALL NOT start the round and SHALL ask the user,
naming the cause. If the project layer the round runs with supplies the
profile or a shipped lens's name, the driver SHALL name that file in the
report.

#### Scenario: The profile does not resolve
- **WHEN** `revmux config` with the shipped tree fails or does not list the profile the round runs
- **THEN** the driver starts no review round
- **AND** the driver asks the user and names the cause

#### Scenario: A project override breaks the ordinary configuration
- **WHEN** the project's `.revmux/` holds a copy of the profile `opsx-spec` without the lenses it names, so that `revmux config` without the shipped tree fails
- **THEN** the driver starts no review round and asks the user, naming the profile and the missing lenses

#### Scenario: The project overrides a shipped file
- **WHEN** the project's `.revmux/` holds a profile `opsx-spec` or a lens with a shipped lens's name, the branch does not change `.revmux/`, and both configurations resolve
- **THEN** the round runs with the project's file
- **AND** the final report names the overridden file

#### Scenario: The branch adds an override
- **WHEN** the branch under review adds or changes such a file under `.revmux/`, so that the round runs from the merge base's project layer
- **THEN** the report says that the branch's file was not used

#### Scenario: The second profile of a run
- **WHEN** a run that reviewed the plan with `opsx-spec` reaches the abstractions round of the final review
- **THEN** the driver checks that the shipped tree lists `opsx-impl-abstractions` and runs the preflight for it before that round

### Requirement: A shipped tree inside the reviewed checkout is trusted only when unchanged
When the shipped tree lies inside the repository under review, the driver
SHALL compare the tree with the base of the implementation before every
round of a shipped profile. An unchanged tree SHALL be used without a
question and named in the report. A changed tree SHALL become a question to
the user: review with the branch's tree, stop the run, or, when the merge
base holds the profile the round runs, review with the merge base's tree.

#### Scenario: The plugin is installed from the reviewed repository and the tree is unchanged
- **WHEN** the shipped tree is inside the repository and does not differ from the base of the implementation
- **THEN** the driver runs the round with it and asks nothing
- **AND** the report says that the tree came from the reviewed checkout

#### Scenario: The branch changes the shipped tree
- **WHEN** the shipped tree is inside the repository and differs from the merge base
- **THEN** the driver asks the user once which tree to review with, before the first round

#### Scenario: The branch adds the shipped tree
- **WHEN** the shipped tree differs from the merge base and the merge base does not hold the profile the round runs at that path
- **THEN** the question offers the branch's tree and stopping the run, and does not offer the merge base's tree

#### Scenario: The plugin is installed elsewhere
- **WHEN** the shipped tree is outside the repository under review
- **THEN** the driver makes no such comparison

#### Scenario: The answer holds for the run
- **WHEN** the user chose the branch's tree before the spec review and the tree is still changed before the abstractions round
- **THEN** the driver uses the branch's tree again and does not ask a second time

#### Scenario: The run itself changed the tree
- **WHEN** the tree was equal to the merge base at the spec review, and the apply step of the same run changed a shipped lens
- **THEN** the driver asks the user before the abstractions round of the final review

#### Scenario: The merge base's tree was chosen and lacks the later profile
- **WHEN** the user chose the merge base's tree for the spec review and that tree has no profile `opsx-impl-abstractions`
- **THEN** the driver asks again before the abstractions round, with the branch's tree and stopping the run as the options

#### Scenario: The worktree of the merge base
- **WHEN** the merge base's tree is in use
- **THEN** its temporary worktree stays until the last round of a shipped profile in the run, and is removed on every exit

#### Scenario: Work on a long-lived branch
- **WHEN** the change was committed on a long-lived branch, where the merge base is the head itself
- **THEN** the comparison still uses the base of the implementation, and a tree the change edited is seen as changed

### Requirement: A reviewer whose model is gone is the user's question
Before it runs a degraded round of a shipped profile again, in the spec
review or in the final review, the driver SHALL look
for a model error in the degrade reason and, for a Claude reviewer, in that
reviewer's raw log of the round. When it finds one, it SHALL ask the user at
once, and SHALL run the round again only after the answer.

#### Scenario: A retired model of the Codex reviewer
- **WHEN** the Codex reviewer degrades and its reason says that the model the profile names does not exist or is not available
- **THEN** the driver asks the user before any rerun and names the model and the profile file

#### Scenario: A retired model of the Claude reviewer
- **WHEN** the Claude reviewer degrades with a reason that names no model, and its raw log in the round's `agents/` folder holds a message that the selected model does not exist or is not available
- **THEN** the driver asks the user before any rerun and names the model and the profile file

### Requirement: Spec review rounds keep the user's task archive
The driver SHALL read the task archive root that revmux resolves without the
shipped tree, and SHALL pass it as an absolute `--tasks-dir` on every
command of a round of a shipped profile that accepts that option, in the
spec review and in the abstractions round of the final review, so that all
rounds of one change share one archive. The revmux
skill's preflight accepts no such option and SHALL get the configuration
directory and the profile only.

#### Scenario: The user keeps the archive outside the repository
- **WHEN** the user's revmux configuration sets a task archive root
- **THEN** `revmux config`, `revmux new`, the launch and the task inventory of a spec review round carry that root as `--tasks-dir`
- **AND** the spec review creates no task directory under the repository's `.revmux/`

#### Scenario: The preflight
- **WHEN** the driver runs the revmux skill's preflight for a spec review round
- **THEN** the command carries the profile and `--config-dir` and no `--tasks-dir`

#### Scenario: The round runs from a checkout of the merge base
- **WHEN** the branch changes `.revmux/`, so that the revmux skill runs the round from a temporary checkout
- **THEN** the archive root is not inside that checkout, and it is the same root for every round of the task

#### Scenario: No archive root is configured
- **WHEN** no configuration sets a task archive root
- **THEN** the spec review rounds and the final review rounds use the same default root

#### Scenario: The abstractions round of the final review
- **WHEN** the driver runs the abstractions round of the final review
- **THEN** its commands carry the same root as `--tasks-dir`, except the preflight
