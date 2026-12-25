# Design

## Context

See proposal.md for the motivation.

What is there today:

- `plugins/opsx-flow/skills/opsx-flow/SKILL.md` is the driver. Step 3 holds
  the whole preparation of the shipped revmux prompt tree: the check of a
  tree inside the reviewed checkout, the archive root, and the check of
  both revmux configurations. Steps 10 and 11 run the final review: step 10
  names the revmux skill's loop mode, and step 11 says "If this committed,
  go to step 10; that round reviews the fix commit".
- The prompt tree is `plugins/opsx-flow/skills/opsx-flow/revmux/`: the
  profile `prompts/profiles/opsx-spec.md` and the lenses
  `lenses/opsx-spec-architect.md` and `lenses/opsx-spec-coherence.md`. A
  lens is one file; a profile names lenses for each reviewer.
- The revmux skill's loop mode (`references/loop.md`) reviews the
  cumulative diff from the starting commit in every round, lets only
  critical and major findings start a round, stops at a clean round, at a
  repeated finding or at five rounds, and batches gating findings in
  executed text into one fix and one confirming round under the `final`
  profile. Its `references/fix.md` picks the profile of a later round.
- `tests/opsx-spec-bench.sh` builds a fixture repository from
  `tests/fixtures/opsx-spec-bench/repo/`, runs one round with the
  `opsx-spec` profile and prints the result. `tests/opsx-flow_test.sh`
  checks the skill text with the helpers `flat`, `step_text` and
  `section_text`, the tree with `frontmatter`, and isolates git and home
  with `make_sandbox`.
- Every plugin is listed in `.claude-plugin/marketplace.json`. A plugin
  with a skill and nothing else keeps its scripts inside the skill folder
  and names them through `${CLAUDE_SKILL_DIR}` (CLAUDE.md, "Plugin layout
  and paths"); `plugins/session-park/` is the example.
- The repository has no `docs/architecture.md` and no `AGENTS.md`.

## Architecture decision

**Refactor first.** Two refactors come before the new behavior. Both serve
only this change, so they are its first task group.

- **The prompt tree preparation leaves step 3.** Step 10 needs the same
  three checks for the abstractions round. Written twice they would drift:
  the review of the previous change already had to move one rule into two
  places (`SKILL.md`, "Blockers of a recheck"). The checks become a section
  "The prompt tree" that steps 3 and 10 name.
- **The benchmark script serves more than one fixture.** A second script
  beside `tests/opsx-spec-bench.sh` would copy `setup`, `report`,
  `largest_gap` and `silences`. The script takes the fixture as an argument
  and is renamed `tests/opsx-bench.sh`.

Nothing else needs a refactor first: the lens and the profile are new files
in an existing tree, and the new plugin is a new folder with the layout of
`plugins/session-park/`.

## Abstractions this change touches

| Abstraction | Location | Class |
|---|---|---|
| The prompt tree preparation | `SKILL.md`, step 3 | extend: moved into its own section so that step 10 can use it |
| The benchmark script | `tests/opsx-spec-bench.sh` | extend: a fixture argument and a third commit; renamed |
| The skill text helpers of the suite | `tests/opsx-flow_test.sh`: `flat`, `step_text`, `section_text`, `frontmatter` | use |
| The test sandbox | `tests/opsx-flow_test.sh`: `make_sandbox`; `no_home_paths` | use; `no_home_paths` and the assert helpers are copied into the new plugin's test file, as every `tests/*_test.sh` of this repository carries its own |
| The triage of the flow and the council | `SKILL.md`, Triage and Council | extend: rules for one new kind of finding; the decision path is used as it is |
| The self-contained skill layout | CLAUDE.md; `plugins/session-park/` | use |
| The revmux loop mode | the revmux skill, `references/loop.md` and `fix.md` | use: steps 10 to 12 name its rules and no longer restate another loop |

No part of an abstraction loses its last use. The sentence of step 11 that
is removed is the only deletion.

## Goals / Non-Goals

**Goals:**

- A change that goes around an existing abstraction, or leaves a part of
  one unused, gets a finding in the plan review and in the code review.
- The final review loop has one rule for its scope and its end.
- A project can have one committed list of its shared abstractions that
  people and agents read, and that a script can check.

**Non-Goals:**

- An index for this repository. The skill is shipped; running it here is
  the user's step.
- A general dead-code search of a repository.
- Copies of the stock revmux profiles with one more lens.
- An edit of `openspec/config.yaml` by a script: the file has comments and
  a YAML block that plain shell tools cannot edit safely.
- A model-free decision whether an index rule still holds. The script
  checks what can be checked without a model.

## Decisions

### D1. One lens for a plan and for a diff

`revmux/lenses/opsx-abstractions.md` serves both profiles. It tells the
reviewer to read the scope first, as the profiles do: under review is
either a plan (what it will need) or a diff (what it needs). The steps are
the same: list the needs, search the repository for each, cite what
exists, classify. Two lens files would repeat the classes and their rules.

The lens text states, for each class, what a finding must hold:

- **use it**: the abstraction, its location, and that it covers the need
  as it is;
- **extend it**: the abstraction and what it lacks;
- **narrow it**: the part, the call the change removed, and what goes with
  it (tests, documentation);
- **go around it**: reported only when the change gives no reason or a
  reason that does not hold against the code.

A part of a shared abstraction that lost its last use is "narrow it". A
finding about other code without a caller, a helper of one module, is not
one of the four classes and needs no existing abstraction. Its evidence is the definition, the call
that the change removed, and the search that found no other caller; code
that only tests call counts as code without a caller. The rule "leave out a
finding that cites no existing abstraction" is for bypass findings only.

For a plan, the lens also checks what the design records (D8): the section
"Abstractions this change touches" against its own search. It reports an
abstraction the list leaves out, a class the code does not support, a
missing list, and a missing index task in a project with an index.

It limits both searches to what the change touches, and reads
`docs/architecture.md` when the scope names it, as a hint and never as the
authority.

### D2. The spec profile gets the lens; the architect lens loses reuse

Both entries of `opsx-spec` name three lenses. In
`opsx-spec-architect.md`, item 3 loses "duplicate a mechanism that already
exists", item 4 becomes the simplest design without "by reuse of what is
there", and one sentence names `opsx-abstractions` as the lens for reuse.
A separate reviewer for the lens was the alternative: it costs a third
model run in every spec round. The benchmark of task group 6 shows whether
two reviewers with three lenses still raise the planted items; a separate
reviewer comes only if they do not.

### D3. The profile for code

```yaml
model: claude/fable:high
agents:
  - {name: astra, lenses: [opsx-abstractions], model: codex/gpt-6.3-astra:xhigh}
  - {name: fable, lenses: [opsx-abstractions]}
stages:
  synthesis: claude/opus:high
  verify:    claude/opus:high
```

The same reviewers as `opsx-spec`, so one set of model names to maintain.
The body is new: the read-only rule in the words of `opsx-spec`, the five
context paths, and its own severity bar:

- **major**: a second mechanism beside an existing abstraction that loses
  something the abstraction guarantees (a metric, a validation, a lock);
- **minor**: a bypass that loses nothing but must now be kept equal by
  hand; a part or a function the change left without a caller.

Stock `comprehensive` with one more lens was rejected: a copy of a stock
profile drifts from revmux at each release.

The synthesis and verify prompts stay stock. revmux's verify prompt calls a
path that no caller reaches immaterial, and its synthesis can move a defect
in untouched code to the pre-existing list. So a no-caller finding can
leave `findings`, and so can a mismatch between an index entry and the
code. The driver therefore reads the `immaterial` and `pre_existing` lists
of every round that carries the lens, the spec review rounds included, and
triages each finding of the lens there that this change caused: a
no-caller finding, a finding about the design's list, and an index
mismatch (the lens puts the removed
call into the finding, which is how the driver tells). A verify prompt of
our own in the tree would also apply to `opsx-spec` and fork a stock file.

### D4. A section "The prompt tree"

A new section of `SKILL.md`, between "Steps" and "Validation", holds what
step 3 holds today under "The prompt tree", "The archive" and "Both
configurations", generalized from "the profile `opsx-spec`" to "the
profile the round runs". Step 3 keeps the decision check and the
validation, and names the section. A run that starts at step 10 does the
section before the abstractions round.

What is done once per run, and kept: the archive root `<root>`, and the
user's answer about a changed tree while that answer still applies.

What is done again before the first round of each shipped profile
(`opsx-spec` at step 3, `opsx-impl-abstractions` at step 10), and the
comparison also before every later round of a shipped profile, since a fix
of the run can change a shipped lens between two abstractions rounds:

- the comparison of the tree with the base of the implementation (D5).
  Today's text compares with the merge base of the branch, which for work
  on a long-lived branch is the head itself. Local plugins load in
  place, so the apply step of the same run can change a shipped lens after
  the spec review compared the tree. A tree that was unchanged and now
  differs is a question to the user, as a changed tree is at step 3;
- that `revmux config` with the tree lists that profile, that a plain
  `revmux config` succeeds, and the preflight for that profile;
- when the base's tree is in use (the third option of the question for a
  changed tree, in a worktree of the base): that it holds that profile. A
  base without it cannot serve the round: the driver asks again, with the
  branch's tree and stopping the run as the options.

The temporary worktree of a chosen base lives until the last round
of a shipped profile in the run, and is removed on every exit of the run.
Today's text removes it when the spec review ends; that sentence and its
suite check change.

The flags of such a round are also stated once there: `--config-dir
<tree>`, `--tasks-dir <root>` with the `preflight.sh` exception,
`--idle-timeout=7m` and `--hard-timeout=45m`, and `--idle-timeout=10m` for
the rerun after a stall. The "Keep going" rows for a degraded spec review
round (the model error check, the rerun after a stall) become rows for "a
round of a shipped profile".

### D5. Steps 10 to 12

Decided by the council (Q10): the repeated abstractions round stays after
the loop, and a gating fix it leads to goes back through the loop.

10. **Final review.** Two parts.
    - *The abstractions round*, at each entry into the final review, when
      none ran yet in this run or when the commits since the recorded
      post-triage head qualify under the rerun rule below. Otherwise the
      loop starts at once. One round with
      `--profile=opsx-impl-abstractions` in the revmux task
      `<change>-abstractions`; its scope is the whole implementation the
      first time, and every commit since the post-triage head later.
    - *The loop.* The revmux skill's loop mode over the whole
      implementation, in the revmux task `<change>`, with the user's
      ordinary configuration. Its rules decide the scope of each round
      (cumulative), which findings start a round (critical and major), the
      profile of a later round, the batch rule for findings in executed
      text, and the end (clean round, repeated finding, five rounds, fixes
      that grow the change). No abstractions round runs between its rounds.
11. **Triage** of every round, of the loop and of every abstractions round
    wherever it runs, follows the Triage section: an obvious finding is
    fixed, another gets a decision before the next round. This replaces
    loop mode's own "no questions until it stops": a council is how this
    flow keeps the loop automatic. Minors of the last round are fixed when
    accepted, and start no round. Strict validation runs before a commit
    that edits an artifact.
12. **After the loop ends.** After every end of the loop, the clean one and
    the stops alike, the driver tests the range since the post-triage head
    with the rerun rule. When the end asked the user, it does so after the
    answer, and only if the run goes on. If the range qualifies, one
    abstractions round runs over all commits of that range. Before any
    triage of it, the driver determines how the loop ended (decided by the
    council, Q13 and Q14):
    - *A loop round is left*: the loop ended at a clean round that is not
      the confirming round of the executed-text batch, below five rounds.
      Step 11 triages the abstractions round as usual. A fix of a gating
      finding of it is a gating fix like any other: loop mode resumes with
      the next round of the same count, cumulative from the base, with all
      its rules. When the loop ends again, step 12 is done again. Accepted
      minors are fixed and start no round.
    - *No loop round is left*: the loop ended at its fifth round, at a
      repeated finding, at fixes that grew the change, or at the confirming
      round of the executed-text batch, clean or not and also below five.
      The invalid findings of the abstractions round are rejected first.
      Every gating finding that remains is reserved for the user before
      any fix and before any council hand-over, an obvious one included:
      fix it, with verification as the only check; leave it, recorded as
      open in the brief and the Report, and for a bypass that stays also
      in the design's list as "go around it" with the reason; or stop the
      run. Minors are triaged as usual.

    A confirming round is never resumable: a round after the batch would
    review the prose that the batch just wrote, which is what the batch
    rule exists to stop.
    - If the final review committed anything, in the loop or in any
      abstractions round, go to step 7. The driver tracks whether any pass
      of the verification cycle (steps 7 to 9) after the final review
      committed. If one did, the final review runs again from step 10,
      with a new count for the loop. If none did, go to step 13.

**Two records.** After every abstractions round the brief keeps two
commits. The commit the round reviewed is written when the round ran. The
post-triage head is written only after every authorized fix of that round,
a fix the user approved included, and every edit that records an open
finding is committed (the same commit as the first when nothing was
committed). Written earlier, a fix that the user then approves would lie
after the recorded head and fire the rerun rule for itself. The rerun test and the scope of the next abstractions round use
the second. So the fixes of a round never fire the rerun for themselves.

**The rerun rule.** The range qualifies when a commit in it changes a
shared abstraction's contract, or adds, removes or changes a use or a
bypass of one. The driver reads that from the diff: a file that an index
entry locates, a call that an earlier abstractions round cited, a new
direct call to something an existing abstraction wraps, or an added,
removed or changed call to an existing shared abstraction. When it cannot rule it
out, the range qualifies: one round costs minutes. A re-entry after a
verification fix that touches no abstraction therefore runs no
abstractions round.

**The bound.** Every repeat of step 12 that leads to a new loop round uses
one of the five, so one pass through the final review has at most five
abstractions rounds after the entry round. The usual case is one. The
cost that the council accepted: a one-line bypass that a round-4 fix adds
is batched until after the loop; after a clean fifth round no loop round is
left for its fix, and the user is asked.

The driver names both task ids itself in every revmux command. The revmux
skill otherwise matches a task by its branch, and both tasks are on one
branch: the task file of `<change>-abstractions` therefore gets no
`branch` line.

**The base.** "The whole implementation" is the diff from the base of the
implementation. It takes the place of loop mode's "starting commit" for
the scope; the start commit of the run stays what it is today, the undo
point. The same base serves the comparison of the shipped tree (D4) and
the drift test (D6). Decided by the council (Q12). `P` is the change's
first commit, `B0` its parent, `H` the head.

1. *The first commit.* `P` comes from
   `git log --full-history --diff-filter=A --format=%H -- openspec/changes/<change>/proposal.md`.
   `--full-history` is needed: without it, history simplification drops a
   side branch at its merge. One commit printed: that is `P`. More than
   one (a path used again after an archive): the `P` the brief records,
   when it is one of them; with no such record, ask the user with the
   commits listed. `B0` is `P^`. Nothing printed, or a `P` with no parent
   in this checkout (a shallow checkout, a proposal in the root commit):
   derive no base and ask the user.
2. *Eligible branches.* Every long-lived branch `L` of the Branch section's
   list, the remote's default branch included, that exists, is not the
   current branch and does not contain `H`
   (`git merge-base --is-ancestor <H> <L>` exits 1). In every
   `--is-ancestor` test only exit 0 is "yes" and only exit 1 is "no"; a
   higher status is an error: the driver derives no base from it and asks
   the user, naming the command.
3. *The candidates.* For each eligible `L`, every commit `m` that
   `git merge-base --all <H> <L>` prints, each distinct commit once:
   - `m` is `B0` or an ancestor of `B0`: ignore it;
   - `P` is `m` or an ancestor of `m`: `L` holds commits of the change
     itself; `m` is a candidate for a question;
   - `B0` is an ancestor of `m` and `m` does not hold `P`: `m` is a
     candidate for the forward move;
   - `m` is neither an ancestor nor a descendant of `B0`: a candidate for
     a question.
4. *The result.*
   - No candidate: the base is `B0`.
   - Every candidate is one for the forward move, one of them is a
     descendant of all the others (or there is only one), and `P` is on the
     first-parent line of the branch
     (`git rev-list --first-parent <H> ^<B0>` lists `P`): the base is that
     commit. This rests on one assumption: commits that a long-lived branch
     holds, and that reached this branch by a merge into it, are not the
     change's work. Ancestry cannot prove who owns a commit, so every other
     case is a question.
   - Anything else: ask the user, not the council; it is a choice of
     scope, as the branch question is. The question lists `B0` and each
     distinct candidate with its `git diff --shortstat <commit>..<H>`. The
     options: `B0`; with one candidate, that commit, and with more,
     "another listed commit", named in text; "stop the run".
5. *When it is derived.* Step 2 records the base in the brief, with `P`
   and how the base was resolved. The driver derives it again at a late
   start and at each entry into the final review, never between the rounds
   of one loop. A recorded resolution, a user's answer included, stands
   while the derivation returns the same `P` and the same candidates; a new
   candidate is a new derivation or a new question. A base that changed is
   written into the brief and named in the Report.

By layout: a new branch from a long-lived branch, a stacked branch, a
branch the run stays on, a branch off `develop` with `main` present, and
work on a long-lived branch all give `P^` with no question. `main` merged
into the branch after the proposal gives the merged-in merge base with no
question: the user's rule is to merge the base branch in and never rebase,
so a late start meets this, and from `P^` the review would hold the
merged-in work of others. A proposal committed on `main` before the branch
left, a release branch cut from partial work, a proposal on the merged
side, and several merge bases past `B0` are questions.

**What gates.** A finding gates when it is critical or major, the triage
does not reject it, and no exclusion of the scope covers it. A round whose
only majors are rejected or excluded is a clean round.

**The end comes first.** The end conditions are tested before any fix for
that round's gating findings: a repeated gating finding with a count that
did not fall, the fifth round, and fixes that grew the change end the loop
with a question to the user, also where "Recurring findings" would try a
different fix. The batch rule for executed text is inside the cap: its
confirming round is one of the five; in the fifth round there is none; a
confirming round that returns a gating finding ends the loop with a
question. A degraded round is run again and not counted, in place of loop
mode's rule to stop on it.

Alternatives:

- *Keep step 11's rule* (review the fix commit, repeat on every commit).
  It contradicts loop mode in the same file, and repeats rounds for minors.
  Rejected; the user decided this.
- *The abstractions lens inside the loop's profiles.* Needs copies of stock
  profiles (D3). Rejected.
- *An abstractions round before every later round of the loop.* With the
  liberal trigger it can cost one such round per loop round, and it reviews
  fixes one by one where one round for all of them does. Rejected by the
  council.
- *The repeated round after the loop with verification as its only check.*
  A code fix would ship that no stock round saw. Rejected by the council.
- *No repeated round.* The stock lenses do not search for existing
  abstractions, so a bypass that a fix adds would pass. Rejected by the
  council.

### D6. What a round reads from the index

A project has an index when `docs/architecture.md` has a `## Index`
section. That is the rule of the other plugin (D9), and both plugins use
it: a hand-written architecture document without the section is "no
index" for opsx-flow, which then asks for no index task and edits nothing.

With an index, the driver puts into the scope of a spec review round and
of an abstractions round: the path of the file, and the headings of the
entries whose `Location` paths contain, or are contained in, a path the
change touches. The touched paths come from
`git diff --no-renames --name-only` of the round's range, which lists both
sides of a moved file, or from the paths the artifacts name for a plan.
The scope of a spec review round also names the section "Abstractions this
change touches" of `design.md`, because the verify stage reads the scope.
The driver reads the index itself; opsx-flow does not call the other
plugin.

Without an index nothing is added, nothing is created, and the Report says
once: "No index in `docs/architecture.md`: abstractions were found by
search."

Drift is judged by cause. A mismatch between an entry and the code that
was already there at the base of the implementation goes into the Report
under "Index drift" and nowhere else, also when the change touches that
entry's code. A mismatch that the change caused is triaged, and the index
is updated in the change.

### D7. Triage of abstraction findings

A paragraph "Abstraction findings" in the Triage section. Its conditions
are necessary, not sufficient: "Blockers of a recheck" still decides a
major or critical finding of the spec review's recheck and last round. In
the spec review a "fix" is a revision of the artifacts; in the final review
it is an edit of the code.

- "use it" is obvious only with equivalent behavior at that place
  (failures, defaults, side effects) and no change to the abstraction;
- "narrow it" and code without a caller are obvious only when this change
  removed the last caller, the part is not exported, not documented as a
  contract, not reached by a dynamic lookup or a hook, and no test protects
  a supported contract; the removal takes the part's tests and
  documentation with it;
- "extend it", "go around it" and every doubtful case are non-obvious;
- before apply, a refactor that only this change needs becomes tasks
  before the tasks that use it; a refactor beyond the change is a question
  to the user before step 6, and a council's decision does not authorize
  it.

After apply, in an abstractions round of the final review, every task is
checked and "before step 6" is past. Decided by the council (Q11):

- **In place.** A decision to extend that serves only this change is
  implemented as the fix of the finding: the extension and the replacement
  as one fix, with tests that fail on the old code. The same commit adds
  the matching tasks to `tasks.md`, already checked, before the tasks that
  use the extension; updates the design's list of abstractions; updates
  the index entry when the project has an index, and creates neither the
  file nor the section; updates the delta specs when the fix changes
  behavior they describe. Strict validation runs before the commit. The
  run never goes back to step 6 for it: steps 8 and 11 already fix in place
  and update the artifacts in the same commit.
- **Gating by severity.** The fix gates as its finding does (D5). After
  the entry round the loop follows anyway. After a later round, a critical
  or major finding follows step 12; a minor alone schedules no round, and
  verification is the check of its fix. An extension is not gating by
  itself: `minor` never gates in loop mode, and a second gating test would
  stop the run at the cap for a minor.
- **The question says what will review the fix.** When an "extend it"
  finding comes from an abstractions round after the loop, the question
  states it, by the first of these that holds: no loop round is left
  (D5: also after a confirming round of the executed-text batch):
  "verification only"; the finding gates, or a gating fix of the same
  batch is already made: "a round of the loop"; a gating finding of the
  same batch is still undecided: "it depends on a decision that is still
  open"; otherwise: "verification only". The decider can then
  weigh "extend" against "go around it" with that fact.
- **A refactor beyond the change.** The driver asks the user at once, not
  the council: leave the bypass and record it in `design.md` as "go around
  it" with the reason; do the refactor in this change, carried out as "in
  place" above; or stop the run.

### D8. What the propose step asks for

Step 1 adds two sentences to the instruction it already passes: list in
`design.md`, under "Abstractions this change touches", every existing
shared abstraction the change touches with its location and one class, or
say that it touches none; and, when the project has an index (D6) and the
change adds, extends, narrows or removes a shared abstraction, give
`tasks.md` a task that updates the index in the group that makes that
change. The entry check of step 3 does not test the list: the lens does.

### D9. The index format

```markdown
## Index

### Cache
- Location: `internal/cache/`
- Use for: all cached data; it records the hit and miss metrics.
- Rule: Do not call Redis directly.
```

An entry is a `###` heading inside the `## Index` section, which ends at
the next `## ` heading or at the end of the file. `Location` holds one or
more paths in code spans, relative to the repository root. A fixed, small
form is what lets a script list entries and test paths, and what lets the
opsx-flow driver match entries to changed files (D6).

### D10. The architecture-index plugin

```
plugins/architecture-index/.claude-plugin/plugin.json      0.1.0
plugins/architecture-index/skills/architecture-index/SKILL.md
plugins/architecture-index/skills/architecture-index/scripts/architecture-index.sh
plugins/architecture-index/skills/architecture-index/assets/header.md
plugins/architecture-index/skills/architecture-index/assets/pointer.md
```

A self-contained skill. The script does what needs no model; the skill
text does the rest.

`architecture-index.sh`, each with the optional repository folder as
`-C DIR` before the command:

| Command | Does | Exit |
|---|---|---|
| `entries` | prints each entry's name and its `Location` paths | 0; 2 without an index |
| `check` | prints each entry with no `Location` line, each `Location` line with no path, and each path that does not exist | 0 current; 1 differences; 2 no file or no `## Index` section |
| `pointers` | prints, for `CLAUDE.md` and `AGENTS.md`: absent, or the real file it resolves to with one of three states: holds the pointer, names the path only (with the lines), names nothing; a link out of the repository and a broken link are named; then for `openspec/config.yaml`: absent, or present with the lines that mention the path | 0 |
| `pointers --write [FILE...]` | appends `assets/pointer.md` to each real file inside the repository that exists and names nothing, once per real file; to a file that names the path only, when it is given as an argument; touches no link, creates no file | 0; 2 when the project has no index |
| `header` | prints `assets/header.md` | 0 |

"Holds the pointer" is the heading line `## Shared abstractions` of
`assets/pointer.md` with the string `docs/architecture.md` in the lines
under it, up to the next heading. A heading alone, over other text, is not
the pointer. That is what makes a second run add nothing. "Names
the path only" is a mention of `docs/architecture.md` without that heading:
a project with a hand-written document often has such a line, and it does
not say when to read or update the index. The skill shows those lines and
asks; after a yes it names the file to `--write`.

The script cannot read YAML, so for `openspec/config.yaml` it only lists
the lines that mention the path. The skill decides: the pointer counts only
in the active `context` value, not in a comment or under another key. It
adds the line when it is missing, keeps every other setting, and then
checks the result where a proposer would get it: the `context` that
`openspec instructions proposal --change <any> --json` returns, or, with no
change to ask about, a second read of the file.

The skill text:

- **No index** (`check` exits 2 and no file): search the whole repository
  for shared abstractions and patterns, propose the entries, and after the
  user's yes write `docs/architecture.md` from `header` plus `## Index`.
  With nothing shared, or after a no: say so and stop. No file, no pointer
  and no context line is written.
- **A file without `## Index`**: ask before any edit; after a yes append
  `## Index`, with the rules of the index in one short paragraph under the
  heading, and the entries. No earlier line changes. After a no: stop, as
  above.
- **An index exists**: run `check`; then judge what the script cannot:
  whether each rule still holds, and whether the repository has a shared
  abstraction with no entry. Report all of it; edit after a yes.
- **Pointers**, only once the project has an index: `pointers`, then
  `pointers --write`, and report links and absent files. For an OpenSpec
  project whose active `context` does not name the index, add one line to
  it (through the `openspec` skill when it is installed) and check the
  result as described above.

Alternatives:

- *The skill inside opsx-flow.* A team member who does not use opsx-flow
  could not install it alone. Rejected; the user decided this.
- *All of it in the skill text, no script.* The pointer rules for links
  and the path check are exact and testable; an agent would redo them by
  hand in every run. Rejected.

### D11. The benchmark

`tests/opsx-bench.sh setup <fixture> <dir>`, `run <fixture>` and `report`,
with the fixtures `spec` (the existing one) and `abstractions`:

```
tests/fixtures/opsx-spec-bench/            unchanged
tests/fixtures/opsx-abstractions-bench/repo/   a project with a cache helper that counts hits and
                                               misses, a docs/architecture.md, and one OpenSpec change
tests/fixtures/opsx-abstractions-bench/impl/   the files of the implementation, as a third commit
tests/fixtures/opsx-abstractions-bench/key.md
tests/fixtures/opsx-abstractions-bench/RESULTS.md
```

`setup` puts everything of `repo/` except `openspec/changes/` into the
first commit (today it names `README.md bin tests openspec/config.yaml`,
which would leave `docs/` out), the change into the second, and the files
of `impl/`, when the fixture has that folder, into a third. `run
abstractions` reviews the third commit's diff with
`--profile=opsx-impl-abstractions`. The
implementation holds a duplicate of the cache mechanism (a second cache
file written directly, with no counters), a helper the change left without
a caller, and a justified bypass as the control (a direct read that the
design explains and the code supports).

The helper without a caller is the case of D3: the verify stage can call
it immaterial. The key therefore scores it in two steps: raised by a
reviewer, and present in `findings`, `immaterial` or `pre_existing` of the
final report, which is where the driver looks. `report` already prints
those lists.

Task group 6 runs both fixtures once: `abstractions` gives the time the
extra round adds, and `spec` shows what the third lens costs the spec
round against the recorded 171 seconds, and whether both planted items are
still raised.

## Risks / Trade-offs

- [A third lens makes each reviewer of the spec round slower or less
  thorough] → measured in task group 6 against the recorded baseline; D2
  names the fallback.
- [A reviewer reports a "use it" for an abstraction that only looks
  alike] → the lens requires the location as evidence, the verify stage
  reads it, and D7 lets the driver fix alone only with equivalent behavior.
- [The driver judges "equivalent" or "private" wrongly and removes
  something] → every doubtful case is a decision by rule; the verification
  step and the loop still run after the fix.
- [The loop's cap of five rounds leaves a major open] → the user is asked
  with what is open; today's rule has no cap and no such report.
- [An index goes stale between runs of the skill] → the lens treats it as a
  hint and searches; drift is reported in every run that sees it; the
  header tells people when to change it.
- [`pointers --write` appends to a file the user did not expect] → the
  skill shows the `pointers` report first; the script writes only to real
  files inside the repository that do not name the index.

## Migration Plan

Both plugins load in place. A run of an older change that resumes at
step 10 prepares the prompt tree first and then follows the new steps.
`tests/opsx-spec-bench.sh` is renamed; the README and
`tests/fixtures/opsx-spec-bench/RESULTS.md` name it and are updated.
Rollback is a revert of the commits.
