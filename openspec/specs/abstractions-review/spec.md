# abstractions-review Specification

## Purpose

Defines how opsx-flow checks that a change uses, extends or narrows the
abstractions the codebase already has: the review lens, where it runs, how
its findings are triaged, what the design records, and how the
architecture index reaches a review round.

## Requirements

### Requirement: The plugin ships an abstractions lens
The plugin SHALL ship a revmux lens `opsx-abstractions` in its prompt tree.
The lens SHALL direct a reviewer to list what the change needs, to search
the repository for an existing abstraction for each need, to cite the file
and line of what it finds, and to report each place where the change goes
around one.

#### Scenario: The lens file
- **WHEN** the shipped prompt tree is read
- **THEN** it holds the lens file `opsx-abstractions`
- **AND** the lens asks for the needs of the change, for a search of the repository for each need, and for a file and line as evidence

#### Scenario: A bypass finding without evidence
- **WHEN** the lens text is read
- **THEN** it tells the reviewer to leave out a finding about a bypass that cites no existing abstraction in the repository

### Requirement: The lens sorts each finding into one of four classes
The lens SHALL direct a reviewer to give every finding about an existing
abstraction one class: use it
(the abstraction fits as it is), extend it (it lacks something the change
needs, which the finding names), narrow it (the change removes the last use
of a part of a shared abstraction, which is to be removed with its tests
and documentation), or go around it (a direct use is right here, with the
reason).

#### Scenario: The four classes
- **WHEN** the lens text is read
- **THEN** it names the classes use, extend, narrow and go around, and says what each finding of a class must state

#### Scenario: A justified bypass
- **WHEN** the change states a reason for going around an abstraction and the reason holds against the code
- **THEN** the lens tells the reviewer not to report it as a defect

### Requirement: The lens reports code the change leaves without a caller
The lens SHALL direct a reviewer to report code that has no caller after
the change, and code that only tests call, when the change is what removed
the last caller. Such a finding needs no class and no existing abstraction:
its evidence is the definition, the call the change removed, and the search
that found no other caller. The lens SHALL limit this search, and the
search for abstractions, to what the change touches.

#### Scenario: Code only tests call
- **WHEN** the lens text is read
- **THEN** it counts a function that only tests call as code without a caller

#### Scenario: A helper of one module
- **WHEN** the change removes the last production call of a private helper that belongs to no shared abstraction
- **THEN** the lens tells the reviewer to report it, with the definition and the removed call as evidence

#### Scenario: Old dead code
- **WHEN** code was without a caller before the change and the change does not touch it
- **THEN** the lens tells the reviewer not to report it

### Requirement: The lens checks what the design records
When a plan is under review, the lens SHALL direct a reviewer to compare
its own search with the section of `design.md` that lists the abstractions
the change touches: an abstraction the plan uses or goes around that the
list leaves out, a class that the code does not support, a missing list,
and a missing index task where the project has an index.

#### Scenario: An abstraction the list leaves out
- **WHEN** the plan uses an existing shared abstraction that the design's list does not name
- **THEN** the lens tells the reviewer to report it

#### Scenario: A class the code does not support
- **WHEN** the design records "use it" for an abstraction that lacks what the plan needs
- **THEN** the lens tells the reviewer to report the wrong class

#### Scenario: A design without the list
- **WHEN** `design.md` has no such section, as in a run that starts at the spec review
- **THEN** the lens tells the reviewer to report the missing list, and the driver adds it as any accepted finding

### Requirement: The spec review carries the abstractions lens
Both reviewers of the profile `opsx-spec` SHALL carry the lens
`opsx-abstractions` beside the two lenses they have.

#### Scenario: The roster
- **WHEN** the profile `opsx-spec` is read
- **THEN** each of its two roster entries names the lenses `opsx-spec-architect`, `opsx-spec-coherence` and `opsx-abstractions`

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

### Requirement: A no-caller finding is triaged whatever list revmux puts it in
The driver SHALL triage a no-caller finding, a mismatch between an index
entry and the code, and a finding about the design's list of abstractions,
that this change caused also when revmux moved it to the list of immaterial
or pre-existing findings. This SHALL hold for
every round that carries the lens, in the spec review and in the final
review.

#### Scenario: The verify stage calls it immaterial
- **WHEN** an abstractions round lists, as immaterial, a helper that lost its last caller in this change
- **THEN** the driver triages it by the rules for a no-caller finding

#### Scenario: A plan that leaves a helper without a caller
- **WHEN** a spec review round lists, as immaterial, a helper that the plan leaves without a caller
- **THEN** the driver triages it

#### Scenario: An index mismatch the change caused, in the pre-existing list
- **WHEN** a round lists as pre-existing an index entry that the change itself made wrong
- **THEN** the driver triages it and updates the index in the change

#### Scenario: A design without the list, called immaterial
- **WHEN** a spec review round lists, as immaterial, that `design.md` has no list of the abstractions the change touches
- **THEN** the driver triages it and adds the list

#### Scenario: Dead code the change did not cause
- **WHEN** such a list holds code that had no caller before the change
- **THEN** the driver leaves it out of the triage

### Requirement: The abstractions round runs again only for a relevant fix
After every abstractions round the driver SHALL record in the brief the
commit the round reviewed and, once every fix of its triage is committed,
the head after that triage. At
each later entry into the final review and after each end of its loop, it
SHALL run the round again, once for all commits since that head, only when
one of them changes a shared abstraction's contract, or adds, removes or
changes a use or a bypass of one, or when it cannot rule that out.

#### Scenario: A fix that touches no abstraction
- **WHEN** the later fixes of the run, in the loop and in the verification, change no shared abstraction and no use or bypass of one
- **THEN** the driver runs no second abstractions round

#### Scenario: The round's own fixes
- **WHEN** the triage of an abstractions round commits a replacement of a bypass
- **THEN** that commit is before the recorded head, and does not by itself start another abstractions round

#### Scenario: The record waits for the user's fix
- **WHEN** a gating finding of an abstractions round waits for the user's answer
- **THEN** the head after the triage is recorded only after the fix the user approved, or the edit that records the finding as open, is committed

#### Scenario: A verification fix that touches no abstraction
- **WHEN** the verification after the final review commits a fix that touches no abstraction, and the final review runs again
- **THEN** it starts with the loop and runs no abstractions round

#### Scenario: A fix adds a bypass
- **WHEN** a fix of the review loop adds a direct call beside an existing abstraction
- **THEN** after the loop ends the driver runs one abstractions round whose scope is every commit since the recorded head, and writes both records again

#### Scenario: A fix adds a use
- **WHEN** a fix adds a call to an existing shared abstraction
- **THEN** the driver runs the round

#### Scenario: A fix removes a use
- **WHEN** a fix deletes a call to an existing shared abstraction and puts nothing in its place
- **THEN** the driver runs the round, because a part of the abstraction can now be without a caller

#### Scenario: The driver cannot tell
- **WHEN** the driver cannot tell from the fix whether it touches a use or a bypass
- **THEN** it runs the round

#### Scenario: Several fixes
- **WHEN** several fix commits since the record qualify
- **THEN** the driver runs one round for all of them, not one for each

### Requirement: A gating fix of a later abstractions round goes back through the loop
When an abstractions round that ran after the loop leads to a fix of a
critical or major finding, and the loop ended below its fifth round at a
round with no gating finding that was not the confirming round of the
executed-text batch, the loop SHALL resume with its next round.
Accepted minor findings of such a round SHALL be fixed and SHALL start no
round. Step 11's triage SHALL apply to every abstractions round.

#### Scenario: A major after a clean loop
- **WHEN** the loop ended clean after its second round, which was not a confirming round, and the abstractions round after it leads to a fix of a major finding
- **THEN** the loop runs its third round over the whole implementation, and the test for an abstractions round is made again when it ends

#### Scenario: Minors only
- **WHEN** that abstractions round returns only minor findings
- **THEN** the driver fixes the accepted ones and starts no round of the loop

### Requirement: With no loop round left, the user decides a gating abstraction finding
When the loop ended at its fifth round, at a repeated finding, at fixes that
grew the change, or at the confirming round of the executed-text batch,
the abstractions round after it SHALL still run when the range qualifies.
The driver SHALL find out how the loop ended before it triages that round,
and for a critical or major finding it does not reject SHALL edit nothing
and SHALL ask the user, not the council.

#### Scenario: After the fifth round
- **WHEN** the loop ended at its fifth round and the abstractions round after it returns a major finding
- **THEN** the driver asks the user, with these options: fix it with verification as the only check, leave it and record it as open, or stop the run

#### Scenario: A clean confirming round below five
- **WHEN** the loop ended at a clean confirming round of the executed-text batch, as its second round, and the abstractions round after it returns a major finding
- **THEN** the loop does not resume, and the driver asks the user

#### Scenario: An obvious major with no loop round left
- **WHEN** no loop round is left and the abstractions round returns a major finding with one obvious fix
- **THEN** the driver does not fix it and does not send it to the council: the user decides

#### Scenario: The finding is left
- **WHEN** the user chooses to leave a bypass
- **THEN** the brief and the report list it as open, and the design's list records it as "go around it" with the reason

#### Scenario: A stop that asked the user
- **WHEN** the loop's end asked the user and the user stops the run
- **THEN** no abstractions round runs

### Requirement: An abstraction fix is automatic only when it changes nothing else
The driver SHALL make a fix for a "use it" finding without a decision only
when the existing abstraction gives the same behavior at that place,
failures, defaults and side effects included, and needs no change itself.
It SHALL make a fix for a "narrow it" or a no-caller finding without a
decision only when the part became unused by this change, is not part of a
public or documented contract, and no test protects a supported contract.

#### Scenario: An equivalent replacement
- **WHEN** a finding of the class "use it" names an abstraction that gives the same behavior at that place with no change to the abstraction
- **THEN** the driver makes the replacement and commits it

#### Scenario: The abstraction behaves differently on failure
- **WHEN** the abstraction would change what happens on a failure, a default or a side effect at that place
- **THEN** the driver edits nothing and gets a decision

#### Scenario: A part that this change made unused
- **WHEN** a part of an abstraction lost its last caller in this change, is private and has no test of a supported contract
- **THEN** the driver removes the part, its tests and its documentation, and commits

#### Scenario: A part that may have callers elsewhere
- **WHEN** the part is exported, documented as a contract, reached by a dynamic lookup or a hook, or the driver cannot tell
- **THEN** the driver edits nothing and gets a decision

### Requirement: The blocker rules of the spec review come first
The conditions for an automatic abstraction fix SHALL be necessary and not
sufficient. A major or critical abstraction finding of the recheck of the
spec review, or of its last round, SHALL be decided as every blocker of
those rounds is, also when the conditions hold.

#### Scenario: A major abstraction finding in the recheck
- **WHEN** the recheck of the spec review returns a major "use it" finding with an equivalent replacement
- **THEN** the driver edits nothing and gets a decision

#### Scenario: A major abstraction finding in the last round
- **WHEN** the last round of the spec review returns a major abstraction finding
- **THEN** it goes to the user, not to the council

### Requirement: Every other abstraction finding is decided
A finding of the class "extend it" or "go around it", and every finding
that fails the tests for an automatic fix, SHALL go to the council, or to
the user where no council can run. Before apply, a refactor that only this
change needs SHALL become tasks of the change, and a refactor that serves
more than this change SHALL be a question to the user before apply.

#### Scenario: An extension is needed
- **WHEN** a finding says the abstraction lacks something the change needs
- **THEN** the driver puts the question to the council or the user and edits nothing before the decision

#### Scenario: A prerequisite refactor in scope, before apply
- **WHEN** the spec review leads to a decision to extend an abstraction and the extension serves only this change
- **THEN** the extension becomes tasks of the change, before the tasks that use it

#### Scenario: An independent refactor, before apply
- **WHEN** the spec review leads to a decision that needs a refactor beyond what the change asks for
- **THEN** the driver asks the user before the apply step and the council does not authorize it

### Requirement: After apply an extension is made as the fix of its finding
In an abstractions round of the final review, a decision to extend an
abstraction that serves only this change SHALL be carried out as one fix,
with tests that fail on the old code. The same commit SHALL add the
matching tasks to `tasks.md` as done, and SHALL update the design's list,
the delta specs where behavior changes, and the index entry when the
project has an index. The run SHALL NOT go back to the apply step for it.

#### Scenario: An extension after apply
- **WHEN** the council decides, in the final review, to extend a cache helper and use it
- **THEN** one commit holds the extension, the replacement, their tests, the added tasks marked done, and the updated list in `design.md`

#### Scenario: The fix gates as its finding does
- **WHEN** the finding behind the extension was minor and came from an abstractions round after the loop
- **THEN** the fix starts no round of the loop, and the verification step is its check

#### Scenario: A refactor beyond the change, after apply
- **WHEN** the decision needs a refactor that goes beyond what the change asks for
- **THEN** the driver asks the user at once, not the council, with these options: leave the bypass and record it as "go around it" with the reason, do the refactor in this change, or stop the run

#### Scenario: A project without an index
- **WHEN** the project has no index
- **THEN** the commit of the extension creates no `docs/architecture.md` and no `## Index` section

### Requirement: The question says what will review an extension
When an "extend it" finding comes from an abstractions round that ran after
the loop, the question to the council or the user SHALL say what will
review the fix: a round of the loop, verification only, or that it depends
on a decision that is still open.

#### Scenario: No loop round is left
- **WHEN** the loop has no round left
- **THEN** the question says that verification is the only check of the fix, whatever the severity

#### Scenario: A minor finding after the loop
- **WHEN** a loop round is left, the finding is minor, and the batch holds no gating finding, fixed or open
- **THEN** the question says that verification is the only check of the fix

#### Scenario: A gating fix of the batch is already made
- **WHEN** a loop round is left, the finding is minor, and a gating finding of the same batch is already fixed
- **THEN** the question says that a round of the loop reviews the fix

#### Scenario: A major finding after a clean loop
- **WHEN** the finding is major and the loop ended below five rounds at a clean round that is not the confirming round of the executed-text batch
- **THEN** the question says that a round of the loop reviews the fix

#### Scenario: Another gating finding is undecided
- **WHEN** a loop round is left, the finding is minor, and another, gating finding of the same batch is not decided yet
- **THEN** the question says that the review of the fix depends on that decision

### Requirement: The design lists the abstractions the change touches
The driver SHALL ask the proposer to list in `design.md` every existing
shared abstraction the change touches, each with one of the four classes,
or to state that it touches none. The driver SHALL ask for a task that
updates the architecture index when the change adds, extends, narrows or
removes a shared abstraction and the project has an index (a
`docs/architecture.md` with a `## Index` section).

#### Scenario: A change that touches an abstraction
- **WHEN** the driver runs the propose step for a change that uses an existing shared abstraction
- **THEN** `design.md` names that abstraction, its location and its class

#### Scenario: A change that touches none
- **WHEN** the change touches no shared abstraction
- **THEN** `design.md` says so

#### Scenario: A change that extends an abstraction in a project with an index
- **WHEN** the change extends a shared abstraction and `docs/architecture.md` has a `## Index` section
- **THEN** `tasks.md` holds a task that updates the entry of that abstraction

#### Scenario: No index, or a document without the section
- **WHEN** `docs/architecture.md` does not exist, or has no `## Index` section
- **THEN** the driver asks for no index task and creates no index

### Requirement: A round reads the architecture index when the project has one
A project has an index when `docs/architecture.md` has a `## Index`
section. Then the scope of every spec review round and every abstractions
round SHALL name that file and the entries whose locations the change
touches, the old path of a moved file included. Without an index the lens
SHALL work by search alone, the driver SHALL NOT create or extend the
file, and the final report SHALL say once that there was no index.

#### Scenario: A project with an index
- **WHEN** the driver writes the scope of a spec review round and `docs/architecture.md` has a `## Index` section
- **THEN** the scope names the file and the entries whose locations hold a path the change touches

#### Scenario: A project without an index
- **WHEN** `docs/architecture.md` does not exist
- **THEN** the round runs, the driver writes no such file, and the final report says once that there was no index

#### Scenario: A hand-written document without the section
- **WHEN** `docs/architecture.md` exists and has no `## Index` section
- **THEN** the driver treats the project as one without an index: no entries in the scope, no index task, and no edit of the file

#### Scenario: The change moves a file
- **WHEN** the change moves a file and an index entry still names the old path
- **THEN** the scope names that entry

### Requirement: Drift the change did not cause is only reported
When a reviewer finds that an index entry does not agree with the code, and
the mismatch was already there at the base of the implementation, the
driver SHALL name it in the final report and SHALL NOT edit the index,
commit for it, or ask the council about it, also when the change touches
that entry's code. A mismatch that the change caused SHALL be triaged.

#### Scenario: An entry that was wrong before the change
- **WHEN** a finding says an index entry names a path that was already gone at the base of the implementation
- **THEN** the driver lists it in the report and makes no edit

#### Scenario: An old mismatch in an entry the change touches
- **WHEN** an entry promised something the code never had, and the change adds an unrelated function to that abstraction
- **THEN** the old mismatch is only reported

#### Scenario: A mismatch the change caused
- **WHEN** the change itself moved or changed the abstraction of an entry
- **THEN** the finding is triaged as any other, and the index is updated in the change

### Requirement: The driver reads the index through the shipped script
The driver SHALL find out whether a project has an index, and SHALL read
the entries and their locations, with the `entries` command of the script
`architecture-index.sh` that the plugin ships. It SHALL NOT parse
`docs/architecture.md` by itself. The script's status for a missing index
SHALL mean a project without an index and SHALL NOT stop the run.

#### Scenario: The entries come from the script
- **WHEN** the driver prepares the scope of a round in a project with an index
- **THEN** it runs the script's `entries` command for the repository root and matches the printed locations with the paths the change touches

#### Scenario: The file is absent
- **WHEN** `docs/architecture.md` does not exist, so that the `entries` command exits with its status for a missing index
- **THEN** the driver treats the project as one without an index, and the run goes on with no error and no question

#### Scenario: A document without the section
- **WHEN** `docs/architecture.md` exists with no `## Index` section, so that the command exits with the same status
- **THEN** the driver treats the project as one without an index

#### Scenario: An entry without a usable location
- **WHEN** the command prints an entry's name with an empty path
- **THEN** that line matches no path of the change, and the scope still names the file

#### Scenario: The index task of a proposal
- **WHEN** the driver decides in the propose step whether to ask for a task that updates the index
- **THEN** it uses the same command: it asks for the task only when the command succeeds, and asks for none when the project has no index

### Requirement: A failed lookup of the index is not a missing index
When the `entries` command fails in a way other than its status for a
missing index, the driver SHALL NOT guess: the scope SHALL name no entries,
the round SHALL run by search, and the report SHALL name the failure in
place of a statement that there is no index. This SHALL take precedence
over the rules for a project with an index and for one without.

#### Scenario: The script fails in another way
- **WHEN** the `entries` command exits with a status that is neither success nor "no index"
- **THEN** the scope names no entries, the round runs by search, and the report names the failure and does not say that the project has no index

#### Scenario: A failed lookup in the propose step
- **WHEN** the command fails in that way while the driver decides about the index task
- **THEN** the driver asks for no index task and names the failure in the report

#### Scenario: A failed lookup in a project without the file
- **WHEN** the command fails in that way and `docs/architecture.md` does not exist
- **THEN** the report names the failure, and does not say that there was no index
