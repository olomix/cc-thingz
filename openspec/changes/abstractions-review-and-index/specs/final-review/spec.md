# Spec Delta

## Purpose

Defines how opsx-flow reviews the implementation of a change: the order of
the abstractions round and the review loop, what a round of the loop
reviews, which findings start another round, and when the loop ends.

## ADDED Requirements

### Requirement: The final review is an abstractions round and then a loop
The final review SHALL run the abstractions round first, triage and fix its
findings, and then run the review loop by the loop mode of the revmux
skill. The loop SHALL run with the user's ordinary revmux configuration and
the profiles the revmux skill chooses.

#### Scenario: The order
- **WHEN** the driver starts the final review
- **THEN** the abstractions round and the triage of its findings come before the first round of the loop

#### Scenario: The loop keeps its own configuration
- **WHEN** the driver starts a round of the loop
- **THEN** the revmux commands of that round carry no `--config-dir` that names the shipped tree

### Requirement: Every round of the loop reviews the whole implementation
Every round of the loop SHALL review the cumulative diff from the base of
the implementation to the current commit, and SHALL repeat every exclusion
the earlier rounds carried. The driver SHALL NOT narrow a later round to
the fix commit.

#### Scenario: The round after a fix
- **WHEN** the driver opens the round that follows a fix commit
- **THEN** the round's scope is the diff from the base of the implementation to the new commit
- **AND** the scope repeats the exclusions of the brief

### Requirement: Only critical and major findings start another round
After a round of the loop the driver SHALL start another round only when
the round returned a critical or major finding and the driver fixed it. A
round that returns no such finding SHALL end the loop. The driver SHALL fix
the accepted minor findings of that round and SHALL start no round for
them.

#### Scenario: A major finding
- **WHEN** a round returns a major finding and the driver fixes it
- **THEN** the driver runs one more round

#### Scenario: Minors only
- **WHEN** a round returns only minor findings
- **THEN** the driver fixes the accepted ones, commits, and starts no further round

#### Scenario: A commit alone starts no round
- **WHEN** the triage of a round commits fixes for minor findings only
- **THEN** that commit does not start a round of the loop

### Requirement: The loop ends at a clean round, a repeated finding or five rounds
The loop SHALL end at the first of these: a round with no critical or major
finding; a round whose count of such findings in executable code is not
lower than the round before and that repeats one of them; the fifth round.
In the last two cases the driver SHALL report what is open and SHALL ask
the user.

#### Scenario: A finding that comes back
- **WHEN** a round repeats a major finding of the round before, in the same place, and the count did not fall
- **THEN** the driver starts no further round, names the finding and asks the user

#### Scenario: Five rounds
- **WHEN** the fifth round still returns a major finding
- **THEN** the driver starts no sixth round, reports what is open and asks the user

#### Scenario: Findings in executed text
- **WHEN** every critical or major finding of a round is in the skill text or in a prompt file
- **THEN** the driver fixes them in one batch and runs one confirming round that reports nothing below major, and the loop ends with that round

### Requirement: The triage of the flow decides how a finding is fixed
Inside the loop the driver SHALL sort every finding by the triage of the
flow: a finding with one obvious fix is fixed, and a finding without one
goes to the council or the user before the next round. A degraded round
SHALL be run again and SHALL NOT count as a round of the loop.

#### Scenario: A finding with several fixes
- **WHEN** a round returns a major finding with two valid fixes
- **THEN** the driver gets a decision, applies it, and then runs the next round

#### Scenario: A degraded round
- **WHEN** a round of the loop ends degraded
- **THEN** the driver runs that round again and does not count it

### Requirement: Fixes of the final review go back through verification
When the final review committed a fix, the driver SHALL run the
verification step again. The driver SHALL NOT run the final review again
only because that verification passed with no commit.

#### Scenario: The loop committed
- **WHEN** the abstractions round or a round of the loop led to a commit
- **THEN** the driver runs the verification step after the final review ends

#### Scenario: A clean verification after the final review
- **WHEN** that verification commits nothing
- **THEN** the run ends, and no round of the final review runs on the unchanged commit

#### Scenario: The verification commits a fix
- **WHEN** that verification commits a fix
- **THEN** the driver runs the final review again
