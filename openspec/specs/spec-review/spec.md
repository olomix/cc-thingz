# spec-review Specification

## Purpose

Defines how opsx-flow reviews the planning artifacts of an OpenSpec change
before any code exists: the revmux profile and lenses it ships, the checks
it makes before a round, the architecture decision the review reads, how
fixes reach the artifacts, and when the review loop ends.

## Requirements

### Requirement: The plugin ships a revmux profile for a plan
The plugin SHALL ship, in its own folder beside its scripts, a revmux prompt tree with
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

### Requirement: The reviewers are told to change nothing
The body of the profile `opsx-spec` SHALL tell a reviewer that the review is
read-only: not to modify, delete, move, stage or commit anything, not to
write a file through a shell redirect, and not to run tests, builds or
linters.

#### Scenario: The read-only rule is in the body
- **WHEN** the profile body is read
- **THEN** it forbids changes to files and to the repository's state, forbids writing a file through a shell redirect, and forbids running tests, builds and linters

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
with the absolute path of the shipped tree, or of its Opus copy, as
`--config-dir` on every revmux command of that round. The driver SHALL NOT copy the tree into the project
or into the user's configuration directory. The review loop of the final
review SHALL keep the user's ordinary revmux configuration; only its
abstractions round uses the shipped tree or its copy.

#### Scenario: A spec review round
- **WHEN** the driver starts a round of the spec review
- **THEN** the revmux launch command carries `--profile=opsx-spec` and `--config-dir` with the absolute path of the shipped tree, or of its Opus copy when the model choice is Opus
- **AND** no file is written under the project's `.revmux/prompts` or `.revmux/lenses`, or under the user's revmux configuration directory

#### Scenario: The final review is not affected
- **WHEN** the driver starts a round of the final review's loop
- **THEN** the revmux commands of that round carry no `--config-dir` that names the shipped tree or a copy of it

#### Scenario: The abstractions round of the final review
- **WHEN** the driver starts the abstractions round of the final review
- **THEN** its revmux commands carry the shipped tree, or its Opus copy when the model choice is Opus, as `--config-dir`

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

### Requirement: Both revmux configurations are checked before the first round
Before the first round of each shipped profile in a run, `opsx-spec` and
`opsx-impl-abstractions`, the driver SHALL confirm that `revmux config`
succeeds with the folder the round uses and lists that profile, and that
`revmux config` succeeds without it. If either fails, the driver SHALL NOT start the round and SHALL ask the user,
naming the cause. If the project layer the round runs with supplies the
profile or a shipped lens's name, the driver SHALL name that file in the
report.

#### Scenario: The profile does not resolve
- **WHEN** `revmux config` with the folder the round uses fails or does not list the profile the round runs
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
- **THEN** the driver checks that the folder the round uses lists `opsx-impl-abstractions` and runs the preflight for it with that folder before that round

### Requirement: A shipped tree inside the reviewed checkout is trusted only when unchanged
When the shipped tree lies inside the repository under review, the driver
SHALL compare the tree with the base of the implementation before every
round of a shipped profile. An unchanged tree SHALL be used without a
question and named in the report. A changed tree SHALL become a question to
the user: review with the branch's tree, stop the run, or, when the base
holds the profile the round runs, review with the base's tree.

#### Scenario: The plugin is installed from the reviewed repository and the tree is unchanged
- **WHEN** the shipped tree is inside the repository and does not differ from the base of the implementation
- **THEN** the driver runs the round with it and asks nothing
- **AND** the report says that the tree came from the reviewed checkout

#### Scenario: The branch changes the shipped tree
- **WHEN** the shipped tree is inside the repository and differs from the base of the implementation
- **THEN** the driver asks the user once which tree to review with, before the first round

#### Scenario: The branch adds the shipped tree
- **WHEN** the shipped tree differs from the base of the implementation and that base does not hold the profile the round runs at that path
- **THEN** the question offers the branch's tree and stopping the run, and does not offer the base's tree

#### Scenario: The plugin is installed elsewhere
- **WHEN** the shipped tree is outside the repository under review
- **THEN** the driver makes no such comparison

#### Scenario: The answer holds for the run
- **WHEN** the user chose the branch's tree before the spec review and the tree is still changed before the abstractions round
- **THEN** the driver uses the branch's tree again and does not ask a second time

#### Scenario: The run itself changed the tree
- **WHEN** the tree was equal to the base at the spec review, and the apply step of the same run changed a shipped lens
- **THEN** the driver asks the user before the abstractions round of the final review

#### Scenario: The base's tree was chosen and lacks the later profile
- **WHEN** the user chose the base's tree for the spec review and that tree has no profile `opsx-impl-abstractions`
- **THEN** the driver asks again before the abstractions round, with the branch's tree and stopping the run as the options

#### Scenario: The worktree of the base
- **WHEN** the base's tree is in use
- **THEN** its temporary worktree stays until the last round of a shipped profile in the run, and is removed on every exit

#### Scenario: Work on a long-lived branch
- **WHEN** the change was committed on a long-lived branch, where the merge base of the branch is the head itself
- **THEN** the comparison still uses the base of the implementation, and a tree the change edited is seen as changed

### Requirement: The design records an architecture decision
The driver SHALL ask the proposer to write `design.md` for every change,
with one architecture decision: proceed, refactor first, or simplify, and
the evidence for it as paths in the repository. A refactor inside the
change's scope SHALL be the first tasks. A refactor outside it SHALL become
a question to the user before the artifacts are committed.

#### Scenario: A new proposal
- **WHEN** the driver runs the propose step
- **THEN** `design.md` exists and states one of proceed, refactor first or simplify, with at least one repository path as evidence

#### Scenario: A prerequisite refactor in scope
- **WHEN** the decision is "refactor first" and the refactor serves only what the change needs
- **THEN** the first task group of `tasks.md` is that refactor

#### Scenario: A refactor outside the scope
- **WHEN** the decision is "refactor first" and the refactor goes beyond what the original prompt asked for
- **THEN** the driver asks the user before it commits the artifacts

### Requirement: A run that starts at the spec review gets the same decision
A run that starts at the spec review SHALL check that `design.md` states one
of the three outcomes with at least one repository path, and SHALL add what
is missing before the first round, under the same rules for a refactor as a
new proposal. A missing `design.md` SHALL be created from the schema's
design instructions; an existing one SHALL be revised.

#### Scenario: design.md is missing
- **WHEN** the run starts at the spec review and the change has no `design.md`
- **THEN** the driver creates it from the schema's design instructions, with the decision, and commits it before the first round

#### Scenario: A heading without a decision
- **WHEN** `design.md` has an "Architecture decision" section that names none of the three outcomes, or cites no repository path
- **THEN** the driver completes the section and commits it before the first round
- **AND** the driver asks the user for no confirmation of that write

#### Scenario: The decision is under another heading
- **WHEN** an existing `design.md` states one of the three outcomes with a repository path in a section that is not named "Architecture decision"
- **THEN** the driver changes nothing in it
- **AND** the scope of every round names that section by its own name

#### Scenario: The added decision is a refactor outside the scope
- **WHEN** the decision the driver adds is "refactor first" beyond what the original prompt asked for
- **THEN** the driver asks the user before it commits the decision

### Requirement: The artifacts pass strict validation before they are reviewed or applied
The driver SHALL run `openspec validate <change> --type change --strict
--no-interactive` before the first spec review round, before the apply step
whatever step the run started at, and before every commit that edits a
planning artifact, the commits of the final review's loop included. A
commit that only marks tasks done is exempt. The driver SHALL NOT start a
round or the apply step while the command fails.

#### Scenario: Validation fails before a round
- **WHEN** strict validation exits non-zero before a review round
- **THEN** the driver repairs the artifacts and validates again before it starts the round

#### Scenario: A run that starts at apply
- **WHEN** the run starts at the apply step
- **THEN** the driver runs strict validation before the apply step starts

#### Scenario: Artifacts edited in the final review's loop
- **WHEN** a fix inside the final review's loop edits a delta spec
- **THEN** the driver runs strict validation before it commits that fix

#### Scenario: A repair with more than one valid form
- **WHEN** strict validation reports a problem that two different repairs would settle, or whose repair changes the scope
- **THEN** the driver asks the user, also inside agterm, because the failing edits are not committed and a council needs a clean tree
- **AND** the driver repairs, validates again and commits after the answer

#### Scenario: Artifacts edited in step 11
- **WHEN** a fix in the triage that follows the final review edits an artifact
- **THEN** the driver runs strict validation before it commits that fix

#### Scenario: Advisory output
- **WHEN** strict validation exits zero and prints informational lines
- **THEN** the driver treats the artifacts as valid

### Requirement: Artifact fixes of the spec review keep the artifacts coherent
The driver SHALL revise every artifact that an accepted fix of the spec
review affects in the same commit: through the `openspec-update-change`
skill when it is installed, and by direct edits otherwise. The accepted
finding or the applied decision SHALL stand in for the confirmation that
skill asks of a user. A revision the skill proposes beyond the accepted fix
SHALL NOT be written without a decision.

#### Scenario: A fix that touches several artifacts
- **WHEN** an accepted finding changes a requirement that the proposal, the design and a task also state
- **THEN** the fix commit revises every one of those artifacts
- **AND** the driver asks the user for no confirmation of those writes

#### Scenario: The skill proposes more than the fix
- **WHEN** the update skill proposes a revision that the accepted finding or decision does not call for
- **THEN** the driver does not write that revision and queues it as a non-obvious question

#### Scenario: A fix needs an artifact that has no file
- **WHEN** an accepted fix needs an artifact of the change that has no file yet
- **THEN** the driver creates that file from the schema's instructions for the artifact, after any skip marker is settled, and revises the existing artifacts in the same commit

#### Scenario: The update skill is not installed
- **WHEN** the `openspec-update-change` skill is not available
- **THEN** the driver edits the artifacts directly and revises every artifact the fix affects in the same commit

### Requirement: Findings with one failure are triaged once
The driver SHALL treat findings that name the same failure and the same
remedy as one finding, whatever places they cite. The merged finding SHALL
keep every cited place and the highest severity among them.

#### Scenario: Two places, one failure
- **WHEN** a round returns two findings that describe the same failure and the same remedy at two different places
- **THEN** the triage handles them as one finding with both places
- **AND** the report counts them as one

#### Scenario: Mixed severities
- **WHEN** one of the merged findings is major and the other is minor
- **THEN** the merged finding is major for every rule of the loop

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
round only if a fixed finding was major or critical, or a fix or decision
changed a requirement, a scenario or the architecture decision. Otherwise
it SHALL go on to apply. The recheck SHALL review the fix commits, with the
scenarios, tasks and documentation tasks they affect. A degraded round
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

#### Scenario: A decision changes the architecture decision
- **WHEN** a council or user decision of the first round's triage changes the architecture decision and no requirement
- **THEN** the driver runs one recheck round

#### Scenario: The recheck is clean or has minors only
- **WHEN** the recheck returns no major or critical finding
- **THEN** the driver fixes the accepted minors, starts no further round and goes on to apply

#### Scenario: A degraded round
- **WHEN** a spec review round ends degraded
- **THEN** the driver runs that round again
- **AND** the degraded run does not count as the first round or as the recheck

### Requirement: A reviewer whose model is gone is the user's question
Before it runs a degraded round of a shipped profile again, in the spec
review or in the final review, the driver SHALL look
for a model error in the degrade reason and, for a Claude reviewer, in that
reviewer's raw log of the round. When it finds one, it SHALL ask the user at
once, and SHALL run the round again only after the answer. Only a used-up
Fable limit can be repeated without a question.

#### Scenario: A retired model of the Codex reviewer
- **WHEN** the Codex reviewer degrades and its reason says that the model the profile names does not exist or is not available
- **THEN** the driver asks the user before any rerun and names the model and the profile file

#### Scenario: A retired model of the Claude reviewer
- **WHEN** the Claude reviewer degrades with a reason that names no model, and its raw log in the round's `agents/` folder holds a message that the selected model does not exist or is not available
- **THEN** the driver asks the user before any rerun and names the model and the profile file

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

### Requirement: A blocker of the recheck is decided, never fixed on the spot
In the triage of the recheck the driver SHALL first reject invalid
findings. Every major or critical finding that remains SHALL be a question
for the council, or for the user where no council can run, also when one
fix is visible and also when the finding recurs. Each option of that
question SHALL be a concrete fix that says whether a review follows it; a
fix outside the options that says nothing SHALL be followed by a review. The
apply step SHALL NOT start before every such decision is applied.

#### Scenario: A major with one visible fix
- **WHEN** the recheck returns a major finding that the triage does not reject and that has one visible fix
- **THEN** the driver edits nothing for it and puts it to the council or the user
- **AND** every option names a fix and either "then apply" or "then review the fix"

#### Scenario: Every blocker is rejected
- **WHEN** the triage rejects every major and critical finding of the recheck
- **THEN** the driver asks nothing about them and goes on as after a recheck with minors only

#### Scenario: Every decision is a fix followed by apply
- **WHEN** every decision of the recheck's triage ends with "then apply"
- **THEN** the driver applies the fixes, commits them, and goes on to apply

#### Scenario: A custom fix without a sequel
- **WHEN** the council returns a fix of its own, or the user types one, and it does not say what follows
- **THEN** the driver treats it as "then review the fix"

### Requirement: A decision can ask for one last review round
The driver SHALL apply every decision of the recheck's triage before it
chooses the next step. If any of them is a fix followed by a review, it
SHALL run one more round over all fix commits since the recheck. That round
SHALL be the last of the spec review: a major or critical finding it
returns and the triage does not reject SHALL go to the user, with fixes and
"stop the run" as the options and no further review.

#### Scenario: The decision asks for a review
- **WHEN** the one decision of the triage ends with "then review the fix"
- **THEN** the driver applies that fix, commits it, and runs one round whose scope is that commit

#### Scenario: Two blockers with different sequels
- **WHEN** one decision ends with "then apply" and another ends with "then review the fix"
- **THEN** the driver applies both fixes and runs one round whose scope is every fix commit since the recheck

#### Scenario: The last round returns a major finding
- **WHEN** the round a decision asked for returns a major finding that the triage does not reject
- **THEN** the driver edits nothing for it, also when one fix is visible
- **AND** the driver asks the user, offers fixes and "stop the run", and starts no further spec review round

#### Scenario: A council decision in the first triage
- **WHEN** a council decision of the first round's triage changes a requirement
- **THEN** the change counts toward the one recheck, and the driver starts no round only because a council decided

### Requirement: A round that lost the Fable limit is repeated on Opus
When a used-up Fable limit, as the usage report names it after the refusal, is
the only model error of a degraded round of a shipped profile, and the rerun resolves the Claude reviewer to Opus, the
driver SHALL run the round again on Opus and SHALL NOT ask. In every other
case the model error SHALL stay the user's question.

#### Scenario: The Fable limit ran out during the round
- **WHEN** the Claude reviewer ran on Fable and degraded, the degrade reason or its logs say that a usage limit was reached, and the usage report names the Fable limit
- **THEN** the driver runs the round again with Opus forced and asks nothing
- **AND** the later rounds of shipped profiles in the run also use Opus

#### Scenario: The user forced Fable
- **WHEN** the same happens in a run in which the user forced Fable
- **THEN** the driver does the same and asks nothing

#### Scenario: Another limit is reached on Fable
- **WHEN** the Claude reviewer ran on Fable and was refused, and the refusal or the usage report names a shared limit, or the report does not tell which limit it was
- **THEN** the driver asks the user before any rerun, names the limit and the shares it read, and does not force Opus

#### Scenario: A limit is reached on Opus
- **WHEN** the Claude reviewer ran on Opus and degraded because a usage limit was reached
- **THEN** the driver asks the user before any rerun and names the model

#### Scenario: Two model errors in one round
- **WHEN** the Claude reviewer lost the Fable limit and the Codex reviewer's model does not exist
- **THEN** the driver asks the user before any rerun and names both

#### Scenario: The project's own profile names Fable
- **WHEN** the Fable limit ran out and the project's `.revmux/` holds a profile of that name that runs its reviewer on Fable, so that Opus cannot take its place
- **THEN** the driver asks the user before any rerun and names that file

### Requirement: A folder new to the run is checked before its round
When a later round of a shipped profile uses another folder than the round
before, the driver SHALL run the configuration check and the preflight with
that folder before the round starts.

#### Scenario: A later round uses a new copy
- **WHEN** the first round ran from the shipped tree and the recheck runs from an Opus copy
- **THEN** the driver runs `revmux config` and the preflight with that copy before the recheck
