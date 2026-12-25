# final-review Specification

## Purpose

Defines how opsx-flow reviews the implementation of a change: the order of
the abstractions round and the review loop, what a round of the loop
reviews, which findings start another round, and when the loop ends.

## Requirements

### Requirement: The final review is an abstractions round and then a loop
When an abstractions round is due at the entry into the final review, the
driver SHALL run it first and triage and fix its findings. It SHALL then
run the review loop by the loop mode of the revmux skill, with the user's
ordinary revmux configuration and the profiles the revmux skill chooses,
and SHALL run no abstractions round between the rounds of the loop.

#### Scenario: The order
- **WHEN** the driver starts the final review for the first time in a run
- **THEN** the abstractions round and the triage of its findings come before the first round of the loop

#### Scenario: No round between the rounds of the loop
- **WHEN** a fix of a gating finding of the loop's second round adds a bypass
- **THEN** the third round of the loop runs next, and the abstractions round waits until the loop ends

#### Scenario: The loop keeps its own configuration
- **WHEN** the driver starts a round of the loop
- **THEN** the revmux commands of that round carry no `--config-dir` that names the shipped tree

### Requirement: Every round of the loop reviews the whole implementation
Every round of the loop SHALL review the diff from the base of the
implementation to the current commit, and SHALL repeat every exclusion the
earlier rounds carried. The base is the parent of the change's first
commit, moved forward only to a commit of a long-lived branch that was
merged into the branch after it. The brief records it. It takes the place
of loop mode's starting commit, which stays the undo point only.

#### Scenario: The round after a fix
- **WHEN** the driver opens the round that follows a fix commit
- **THEN** the round's scope is the diff from the base of the implementation to the new commit
- **AND** the scope repeats the exclusions of the brief

#### Scenario: A run that starts at the final review without a brief
- **WHEN** the run starts at the final review and no brief records a base
- **THEN** the driver derives the base from git, and the first round reviews the diff from that base, not from the head commit at the start of the run

#### Scenario: Work on a long-lived branch
- **WHEN** the change was committed on a long-lived branch
- **THEN** the base is the parent of the commit that added the change's `proposal.md`

#### Scenario: A branch stacked on, or staying on, a feature branch
- **WHEN** the change's first commit follows earlier commits of a feature branch
- **THEN** the base is the parent of the change's first commit, the earlier commits are not in the review, and the driver asks nothing

#### Scenario: A long-lived branch merged in after the proposal
- **WHEN** a long-lived branch was merged into the branch after the change's first commit, and that first commit is on the first-parent line of the branch
- **THEN** the base is the merged-in commit, so that the work of others is not in the review, and the driver asks nothing

#### Scenario: A long-lived branch holds the change's first commit
- **WHEN** a long-lived branch that does not hold the head holds the change's first commit
- **THEN** the driver asks the user which commit is the base, with the size of the diff from each

#### Scenario: The first commit is off the first-parent line
- **WHEN** the change's first commit reached the branch through a merge
- **THEN** the driver does not move the base forward by itself and asks the user

#### Scenario: No first commit, or no parent
- **WHEN** git prints no commit that added the change's `proposal.md`, or that commit has no parent in this checkout
- **THEN** the driver derives no base and asks the user for it, naming the command

#### Scenario: A git test fails
- **WHEN** an ancestry test exits with a status other than 0 or 1
- **THEN** the driver derives no base from it and asks the user, naming the command

### Requirement: Only critical and major findings start another round
A finding gates when it is critical or major, the triage does not reject
it, and no exclusion of the round's scope covers it. After a round of the
loop the driver SHALL start another round only when it fixed a gating
finding of that round. A round with no gating finding SHALL end the loop;
only a gating fix of the abstractions round after it can resume it. The driver SHALL fix
the accepted minor findings of that round and SHALL start no round for
them.

#### Scenario: A major finding
- **WHEN** a round returns a major finding and the driver fixes it
- **THEN** the driver runs one more round

#### Scenario: Minors only
- **WHEN** a round returns only minor findings
- **THEN** the driver fixes the accepted ones, commits, and starts no further round

#### Scenario: The only major is rejected
- **WHEN** a round returns one major finding and the triage rejects it, or the scope excludes it
- **THEN** the round counts as a round with no gating finding, and the loop ends

#### Scenario: A commit alone starts no round
- **WHEN** the triage of a round commits fixes for minor findings only
- **THEN** that commit does not start a round of the loop

### Requirement: The loop ends at a clean round, a repeated finding or five rounds
The loop SHALL end at the first of these: a round with no gating finding; a
round whose count of gating findings in executable code is not lower than
the round before and that repeats one of them; the fifth round; fixes that
have grown the implementation well past its size at the first round. In the
last three cases the driver SHALL fix nothing more for that round's gating
findings, SHALL report what is open and SHALL ask the user.

#### Scenario: A finding that comes back
- **WHEN** a round repeats a major finding of the round before, in the same place, and the count did not fall
- **THEN** the driver starts no further round, names the finding and asks the user

#### Scenario: Five rounds
- **WHEN** the fifth round still returns a major finding
- **THEN** the driver starts no sixth round, reports what is open and asks the user

#### Scenario: The end comes before the fix
- **WHEN** a round repeats a major finding and the count did not fall
- **THEN** the driver does not try another fix for it, although a first return elsewhere gets one

#### Scenario: Fixes that grow the change
- **WHEN** the fixes of the loop have grown the implementation well past its size at the first round
- **THEN** the driver starts no further round and asks the user, with the two sizes

#### Scenario: Findings in executed text
- **WHEN** every gating finding of a round is in the skill text or in a prompt file, and the round is not the fifth
- **THEN** the driver fixes them in one batch and runs one confirming round that reports nothing below major, and the loop ends with that round

#### Scenario: The confirming round returns a gating finding
- **WHEN** that confirming round returns a gating finding
- **THEN** the driver starts no further round, reports it and asks the user

#### Scenario: Executed-text findings in the fifth round
- **WHEN** the fifth round returns only gating findings in executed text
- **THEN** the driver runs no confirming round and asks the user

### Requirement: The triage of the flow decides how a finding is fixed
Inside the loop the driver SHALL sort every finding by the triage of the
flow: a finding with one obvious fix is fixed, and a finding without one
goes to the council or the user before the next round. A degraded round
SHALL be run again and SHALL NOT count as a round of the loop; this takes
the place of loop mode's own rule to stop at a degraded round.

#### Scenario: A finding with several fixes
- **WHEN** a round returns a major finding with two valid fixes
- **THEN** the driver gets a decision, applies it, and then runs the next round

#### Scenario: A degraded round
- **WHEN** a round of the loop ends degraded
- **THEN** the driver runs that round again and does not count it

### Requirement: Fixes of the final review go back through verification
When the final review committed a fix, in its loop or in any abstractions
round, the driver SHALL run the verification step again. If any pass of
that verification committed, the final review SHALL run again, with a new
count for its loop. If none did, the run SHALL end.

#### Scenario: The loop committed
- **WHEN** the abstractions round or a round of the loop led to a commit
- **THEN** the driver runs the verification step after the final review ends

#### Scenario: A clean verification after the final review
- **WHEN** that verification commits nothing
- **THEN** the run ends, and no round of the final review runs on the unchanged commit

#### Scenario: The verification commits a fix
- **WHEN** that verification commits a fix
- **THEN** the driver runs the final review again

#### Scenario: A fix in the first pass of the verification, a clean second pass
- **WHEN** the first pass of that verification commits a fix and its second pass commits nothing
- **THEN** the driver still runs the final review again, because a pass of the cycle committed
