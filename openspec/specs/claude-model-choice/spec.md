# claude-model-choice Specification

## Purpose

Defines how opsx-flow chooses the model of the Claude members it starts, the
reviewer of a shipped profile and the chair of the council, so that a used-up
Fable limit does not stop a run.

## Requirements

### Requirement: A nearly used Fable limit selects Opus
opsx-flow SHALL read the share of the weekly Fable limit that is used, as
Claude Code reports it, and SHALL choose Opus at effort `xhigh` when that
share is at or above the threshold, and Fable at effort `high` below it. The
threshold SHALL be 90 percent unless the user sets another one.

#### Scenario: The limit is nearly used
- **WHEN** Claude Code reports 99% of the Fable limit as used
- **THEN** the choice is Opus at effort `xhigh`

#### Scenario: The limit is at the threshold
- **WHEN** Claude Code reports 90% of the Fable limit as used and the user set no threshold
- **THEN** the choice is Opus at effort `xhigh`

#### Scenario: The limit has room
- **WHEN** Claude Code reports 89% of the Fable limit as used and the user set no threshold
- **THEN** the choice is Fable at effort `high`

#### Scenario: Only the shared limit is high
- **WHEN** Claude Code reports 95% of the limit for all models and 40% of the Fable limit as used
- **THEN** the choice is Fable at effort `high`

#### Scenario: The user's threshold
- **WHEN** the user set the threshold to 50 and Claude Code reports 60% of the Fable limit as used
- **THEN** the choice is Opus at effort `xhigh`

#### Scenario: A threshold that is not a percentage
- **WHEN** the user set the threshold to a value that is not a whole number from 0 to 100
- **THEN** the choice uses 90 and prints a warning that names the value

### Requirement: An unknown limit keeps Fable
When the used share of the Fable limit cannot be read, opsx-flow SHALL choose
Fable at effort `high` and SHALL print why the limit is unknown. Each call to
Claude Code in the check SHALL end within 30 seconds, and the check SHALL NOT
stop a round or a council.

#### Scenario: The report has no Fable limit
- **WHEN** Claude Code answers and neither the known text nor Haiku gives a share for Fable
- **THEN** the choice is Fable at effort `high`, and a message says that the limit is unknown

#### Scenario: The command fails
- **WHEN** the usage command exits with an error or prints no valid answer
- **THEN** the choice is Fable at effort `high`, and a message says that the limit is unknown

#### Scenario: The command hangs
- **WHEN** the usage command gives no answer within 30 seconds
- **THEN** the command is stopped, and the choice is Fable at effort `high`

### Requirement: Haiku reads a report whose text is not known
opsx-flow SHALL read the shares from the known text of the usage report. Only
when a share it needs is not there in a known form SHALL it ask Haiku for the
shares, with the report as the input and "not stated" as a valid answer. An
answer that is no number from 0 to 100 SHALL count as not stated.

#### Scenario: The text is known
- **WHEN** the report has the known line for Fable and the check needs only that share
- **THEN** no model is asked

#### Scenario: The wording changed
- **WHEN** the report states the Fable share in other words and Haiku answers 99
- **THEN** the share is 99, and the message says that Haiku read it

#### Scenario: Haiku finds no share
- **WHEN** the known line is missing and Haiku answers that the share is not stated, or fails
- **THEN** the share is unknown

#### Scenario: There is no report
- **WHEN** the usage command fails or prints nothing
- **THEN** Haiku is not asked, and the share is unknown

### Requirement: The check leaves nothing behind
The check SHALL send no prompt to a model except the reading by Haiku, SHALL
save no session, and SHALL read the limit of the Claude Code profile that the
member will run with.

#### Scenario: A run of the check
- **WHEN** the check runs
- **THEN** no session of it can be resumed

#### Scenario: Another profile
- **WHEN** the driver runs with its own Claude Code configuration directory
- **THEN** the check reads the limit of that configuration

#### Scenario: An API key in the environment
- **WHEN** an Anthropic API key is set in the environment
- **THEN** the check still reads the limit of the subscription

### Requirement: The user can force the model
The user SHALL be able to name Fable or Opus for a run, and opsx-flow SHALL
then use that model at its effort without reading the limit first. A forced
Fable SHALL hold until its limit runs out during the run.

#### Scenario: Opus is forced
- **WHEN** the user forces Opus
- **THEN** the choice is Opus at effort `xhigh`, and the usage command does not run

#### Scenario: Fable is forced
- **WHEN** the user forces Fable and 99% of its limit is used
- **THEN** the choice is Fable at effort `high`

#### Scenario: The limit of a forced Fable runs out
- **WHEN** the user forced Fable and its limit runs out during a round or a council
- **THEN** the driver goes on with Opus for the rest of the run and asks nothing, also while the user's setting still names Fable
- **AND** the report says that Fable was out of limits and that Opus was used

#### Scenario: An unknown name
- **WHEN** the user forces a name that is neither Fable nor Opus
- **THEN** the choice fails with an error that names the two valid names

### Requirement: The council chair runs on the chosen model
Each start of a council SHALL make the choice again and SHALL start the chair
with that model and effort. The result of the start SHALL name the model. A
later batch that goes to a running session SHALL keep its model.

#### Scenario: A council starts with a used limit
- **WHEN** a council starts and the choice is Opus
- **THEN** the chair starts with the model Opus at effort `xhigh`
- **AND** the result of the start names Opus as the chair's model

#### Scenario: A council starts with room in the limit
- **WHEN** a council starts and the choice is Fable
- **THEN** the chair starts with the model Fable at effort `high`

#### Scenario: The limit runs out during a council
- **WHEN** the chair ran on Fable and stopped because a usage limit was reached, the refusal names no shared limit, and the usage report shows that it was the Fable limit
- **THEN** the driver starts the second attempt with Opus forced and asks nothing

#### Scenario: Another limit stops a council
- **WHEN** the chair stopped because a usage limit was reached, and it ran on Opus, or the refusal names a shared limit, or the usage report does not show that it was the Fable limit
- **THEN** the driver asks the user before the second attempt and names the limit and the shares it read

#### Scenario: Opus is forced while a council on Fable is open
- **WHEN** a review round forced Opus for the rest of the run and the open council's chair runs on Fable
- **THEN** the driver closes that session before the next batch and starts a new council on Opus with the same folders

### Requirement: The usage report tells which limit ran out
After a Claude member was refused because of a usage limit, opsx-flow SHALL
read the usage report again and SHALL name the limit: shared, when a limit
other than Fable's shows 100% or more; else Fable, when its share is at or
above the threshold, the share for all models is there, and every other limit
in the report has a readable share; else unknown. A forced model SHALL NOT
change the answer.

#### Scenario: Only Fable is used up
- **WHEN** the report shows 99% for Fable and 66% for all models
- **THEN** the answer is Fable

#### Scenario: A shared limit is used up
- **WHEN** the report shows 100% for all models or for the session, and 99% for Fable
- **THEN** the answer is shared

#### Scenario: The Fable share is below the threshold
- **WHEN** the report shows 60% for Fable and 50% for all models
- **THEN** the answer is unknown

#### Scenario: The report cannot be read
- **WHEN** the report is missing, or gives no share for Fable or for all models, or the share of any limit in it is no number, and Haiku does not give the missing share
- **THEN** the answer is unknown

#### Scenario: No session line
- **WHEN** the report has no line for the session and shows 99% for Fable and 66% for all models
- **THEN** the answer is Fable

### Requirement: Review rounds run on the chosen model
Before every round of a shipped profile the driver SHALL make the choice.
When it is Opus, the round SHALL run from a copy of the shipped tree in which
each reviewer on Fable runs on Opus at effort `xhigh` and is named after it.
Nothing else in the copy SHALL differ. The copy SHALL lie outside the
repository and outside the user's revmux configuration.

#### Scenario: Opus takes the place of Fable
- **WHEN** a round of a shipped profile starts and the choice is Opus
- **THEN** revmux resolves the Claude reviewer of that profile as Opus at effort `xhigh`
- **AND** the Codex reviewer, both stages, the lenses and the profile body are those of the shipped tree

#### Scenario: Fable has room
- **WHEN** a round of a shipped profile starts and the choice is Fable
- **THEN** the round runs from the shipped tree itself and no copy is made

#### Scenario: The checks before a round
- **WHEN** the round runs from a copy
- **THEN** the configuration check and the preflight run against the copy
- **AND** the comparison with the base of the implementation, where it applies, is made on the tree the copy was made from

#### Scenario: The project replaces the profile
- **WHEN** the project's `.revmux/` holds its own profile with a shipped name
- **THEN** the round runs that profile with the models it names
- **AND** the report names the model that revmux resolved, not the one that was chosen

### Requirement: The model record survives a resume
The driver SHALL write into the brief, when it happens, the model of each
review round and each council with the reason, an unknown limit with its
reason, and whether Opus is forced for the rest of the run and by whom. A
resumed run SHALL go on with that record, which wins over the user's setting.

#### Scenario: A resume after the limit ran out
- **WHEN** a run that forced Opus after a used-up Fable limit is resumed
- **THEN** its next review round and its next council start on Opus, also when the usage report cannot be read

### Requirement: The report names each change of model
The final report SHALL name every review round and every council that ran on
Opus in place of Fable, with the reason, and SHALL say once when the limit
could not be read.

#### Scenario: A round on Opus
- **WHEN** a review round ran on Opus because 99% of the Fable limit was used
- **THEN** the report names the round, the model and that share

#### Scenario: The limit ran out during the run
- **WHEN** a round or a council was repeated on Opus after the Fable limit ran out
- **THEN** the report says that Fable was out of limits and that Opus was used

#### Scenario: An unknown limit
- **WHEN** the limit could not be read in a run
- **THEN** the report says so once, with the reason
