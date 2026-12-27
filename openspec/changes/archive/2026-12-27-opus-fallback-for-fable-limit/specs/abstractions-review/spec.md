# Spec Delta

## MODIFIED Requirements

### Requirement: The final review starts with an abstractions round
The plugin SHALL ship a profile `opsx-impl-abstractions` with two reviewers
on two model vendors, each with the lens `opsx-abstractions` only, with
both stages set, and with a severity bar of its own. At the first entry
into the final review of a run the driver SHALL run one revmux round with
that profile over the whole implementation, before the review loop, in a
revmux task of its own that the loop never uses.

#### Scenario: The profile
- **WHEN** the shipped prompt tree is read
- **THEN** it holds the profile `opsx-impl-abstractions` with two roster entries, one on a `codex/` runner and one on a `claude/` runner, each naming only `opsx-abstractions`, and with `stages.synthesis` and `stages.verify`
- **AND** its body tells the reviewer to change nothing and to run no tests, builds or linters

#### Scenario: The severity bar
- **WHEN** the body of the profile is read
- **THEN** it rates as major a second mechanism that loses something the existing abstraction guarantees, and as minor a bypass that loses nothing and a part the change left without a caller

#### Scenario: The round runs first
- **WHEN** the driver starts the final review
- **THEN** it runs the round with `--profile=opsx-impl-abstractions` and the shipped tree, or its Opus copy when the model choice is Opus, as `--config-dir` before the first round of the loop
- **AND** the round's revmux task is not the task of the loop

#### Scenario: A run that starts at the final review
- **WHEN** the run starts at the final review and no revmux task of the change exists yet
- **THEN** the abstractions round and the loop still run in two different tasks, each named by the driver
