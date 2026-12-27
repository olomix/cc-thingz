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

### Requirement: A reviewer whose model is gone is the user's question
Before it runs a degraded round of a shipped profile again, in the spec
review or in the final review, the driver SHALL look
for a model error in the degrade reason and, for a Claude reviewer, in that
reviewer's raw log of the round. When it finds one, it SHALL ask the user at
once, and SHALL run the round again only after the answer. A used-up Fable
limit is the exception: the driver SHALL run the round again on Opus and
SHALL NOT ask.

#### Scenario: A retired model of the Codex reviewer
- **WHEN** the Codex reviewer degrades and its reason says that the model the profile names does not exist or is not available
- **THEN** the driver asks the user before any rerun and names the model and the profile file

#### Scenario: A retired model of the Claude reviewer
- **WHEN** the Claude reviewer degrades with a reason that names no model, and its raw log in the round's `agents/` folder holds a message that the selected model does not exist or is not available
- **THEN** the driver asks the user before any rerun and names the model and the profile file

#### Scenario: The Fable limit ran out during the round
- **WHEN** the Claude reviewer ran on Fable and degraded, and the degrade reason or its raw log says that the usage limit was reached
- **THEN** the driver runs the round again with Opus forced and asks nothing
- **AND** the later rounds of shipped profiles in the run also use Opus

#### Scenario: A limit is reached on Opus
- **WHEN** the Claude reviewer ran on Opus and degraded because a usage limit was reached
- **THEN** the driver asks the user before any rerun and names the model
