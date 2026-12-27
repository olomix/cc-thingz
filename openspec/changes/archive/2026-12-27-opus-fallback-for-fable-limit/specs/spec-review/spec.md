# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
