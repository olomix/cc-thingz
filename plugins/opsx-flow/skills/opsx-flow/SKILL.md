---
name: opsx-flow
description: Use after OpenSpec explore, when the user has decided to propose and wants the whole change driven to done, or says "opsx-flow", "drive this change", "propose and implement with review". Runs propose, a revmux spec review, apply, verify and a revmux implementation review in loops, fixes obvious findings, and gets a decision on the rest: from a Claude + Codex council in a new agterm session where one can run, also from a background job, and otherwise from the user, one question at a time. Can start later, e.g. "start from review after implementation".
argument-hint: "<what to propose> | start from <spec review|apply|verify|final review>"
---

# OpenSpec + revmux flow

## Overview

One OpenSpec change, driven from proposal to a reviewed implementation:

```
propose → branch → spec review ⟲ → apply → verify ⟲ → final review ⟲ → done
                                             ↑______________________|
```

Findings with one obvious fix are fixed on the spot. The others are decided
by a council of two agents when `council.sh check` passes (see Council), and
by the user otherwise.

The spec review loop is short: one round, at most one recheck, and at most
one more round that a decision asks for (steps 3 to 5).

Invoking this skill authorizes every step below in one run, including
apply after propose (this overrides the "stop after planning" boundary of
`openspec-propose`) and the local commits. Pushing, merging, archiving and
deploying stay with the user.

It also stands in for the confirmation that `openspec-update-change` asks
of a user before each write: an accepted finding or an applied decision is
that confirmation for the revisions that carry it out, in steps 4, 8, 10,
11 and 12, and the entry check of step 3 is the confirmation for the
revision it requires. A revision the skill proposes beyond that is not written:
queue it as a non-obvious question.

The loop runs inside this skill, in this session. It is not `/loop`: the
user answers questions between rounds, so a timer must not drive it.

## Arguments

`$ARGUMENTS`

| The argument | Start at |
|---|---|
| A description of what to build, or nothing after an explore session | step 1 |
| "start from spec review", "review the proposal" | step 3 |
| "start from apply", "implement" | step 6 |
| "start from verify", "start from review after implementation" | step 7 |
| "start from final review", "revmux the implementation" | step 10 |

A start later than step 1 skips the earlier steps only once. If the
argument names a stage you cannot map, ask. If it is empty and the
conversation has no explore session, ask what to propose.

## Before starting

- Find the project root: `openspec list --json`. `"root": null` means no
  OpenSpec project here: stop and say so.
- When starting after step 1, find the change: the single active change in
  `openspec list --json`, or the one the argument names. If several are
  active and none is named, ask which one.
- The tree must be clean apart from `.opsx-flow/` (revmux loop mode needs
  it). If it is not, stop and show `git status --short`.
- Record the start commit and report it: `git reset --hard <sha>` undoes
  the run.
- Follow the user's commit rules (CLAUDE.md) on every commit. Never push.

## The brief

Create `.opsx-flow/<change>.md` in the repo root. It stays untracked: never
commit it, and never add it to `.gitignore`. Every clean-tree and "changed"
check in this skill ignores `.opsx-flow/`. Stage files by path, never with
`git add -A` or `git add .`. Keep in the brief:

1. **Original prompt** — the user's request, verbatim.
2. **Explore Q&A** — every question and answer from the explore session in
   this conversation, verbatim or tightly summarized.
3. **Decisions** — each question with its ID (Q1, Q2, … across the whole
   run, never reused), who decided it (user or council), the outcome, the
   solution, the dissent if any, and the date. A later answer that reverses
   one stays in the list, marked "replaces Q<n>".
4. **Rejected findings** — finding, place, reason.
5. **Fix history** — for each finding fixed: mechanism + place, each fix
   tried, and the round. This is how a recurrence is detected.
6. **The base** — the base of the implementation, the change's first
   commit, and how the base was resolved (see The base of the
   implementation).
7. **Abstractions review** — for each abstractions round, the commit it
   reviewed and the head after its triage (step 12).
8. **Models** — written when it happens: for each round of a shipped
   profile and each council, the model of its Claude member and the reason
   that `claude-model.sh` printed; an unknown limit with its reason; and
   "Opus is forced for the rest of the run", with who forced it and why.
   The model of a round is the one that
   `revmux config --config-dir <folder>` resolves for the Claude reviewer
   of its profile, not the one that was chosen: a project's own profile
   wins over the choice.

On a resume the file may already exist: read it first, and add to it. When
item 8 says that Opus is forced, put `OPSX_FLOW_CLAUDE_MODEL=opus` in front
of every `claude-model.sh tree` and `council.sh start` of the run, also
after a resume and also when the user's environment names Fable: an exported
variable does not live from one command to the next.
Pass items 1–4 into every revmux round as context, and repeat items 3–4 in
its scope as exclusions, so a settled point is not raised again. In a spec
review round the scope also names `context/brief.md` of that round and the
section of `design.md` that holds the architecture decision, by its own
name: revmux's verify stage reads the scope and not the context. Never
write a round's `input/profile.md`: it replaces the project's own profile.

**The architecture index.** Find out whether the project has an index,
and read it, with the script of the plugin:

```
"${CLAUDE_PLUGIN_ROOT}/scripts/architecture-index.sh" -C "<repository root>" entries
```

Do not read `docs/architecture.md` by hand in its place. The exit status
decides:

- **Status 0:** the project has an index. Each printed line is an entry's
  name and, after a tab, one of its `Location` paths. A line with an empty
  path is an entry with no usable location: it matches nothing. The scope
  of every spec review round and of every abstractions round then names
  `docs/architecture.md` and the entries whose paths contain, or are
  contained in, a path the change touches. Name the file also when no
  entry matches. For an abstractions round take the touched paths from
  `git diff --no-renames --name-only` of its range, so that the old path
  of a moved file counts. For a spec review round take them from the paths
  that the artifacts name: the diff of a plan lists only the artifacts.
- **Status 2:** the project has no index: the file is absent, or it is a
  document with no `## Index` section. This is the ordinary case of most
  projects and no trouble. Add nothing to the scope and go on; the Report
  says once that there was no index.
- **Any other status:** the script could not run, so you do not know
  whether the project has an index. Name no entries, run the round by
  search, and name the failure in the Report in place of "no index".

The scope of a spec review round also names the section "Abstractions this
change touches" of `design.md`, with or without an index. Never create
`docs/architecture.md`, and never add an `## Index` section to a document
that has none.

## "Changed" means a commit

A step changed something if it left
`git status --porcelain -- . ':!.opsx-flow'` non-empty.
Commit right after every such step, one commit per step. Every "if there
were changes" test below is "did that step or loop commit".

## Steps

1. **Propose.** Run `openspec-propose` with the argument and the explore
   context, and add this instruction to the argument: write `design.md`
   for this change, also when the schema calls it optional, with a section
   "Architecture decision" that states one of **proceed**, **refactor
   first** or **simplify** and cites the repository paths that support it.
   A refactor that serves only what the change needs is the first task
   group of `tasks.md`. A refactor that goes beyond the original prompt
   changes the scope: ask the user before step 2 (see Asking the user).
   Add two more sentences to that instruction. First: list in `design.md`,
   under "Abstractions this change touches", every existing shared
   abstraction the change touches, each with its location and one class,
   **use it**, **extend it**, **narrow it** or **go around it**, or say
   that it touches none. Second, only when the project has an index, which
   is when the `entries` command of "The architecture index" (see The
   brief) exits 0: when the change adds, extends, narrows or removes a
   shared abstraction, give `tasks.md` a task that updates the index, in
   the group that makes that change. When the command exits 2, ask for no
   such task. When it exits with another status, ask for none and name the
   failure in the Report. Create no index yourself, and add no section to
   a document that has none. Write the brief. Do not commit yet.
2. **Branch and commit.** Choose the branch (see Branch), switch to it with
   the new artifacts still uncommitted, and commit them there. Every later
   fix then lands on top of this commit, so the history keeps the proposal
   as it was first written. Record the base of the implementation in the
   brief (see The base of the implementation).
3. **Spec review.** Run `revmux:revmux` in watch mode (see Watch mode) over
   the change directory `openspec/changes/<change>/`. Goal of the round:
   do the artifacts deliver the original prompt and the explore answers;
   are proposal, specs, design and tasks consistent with each other;
   is anything missing, contradictory, untestable or out of scope.
   Before the first round of a run, in this order:
   - **The decision.** `design.md` must state one of proceed, refactor
     first or simplify, with at least one repository path. Test the
     content, not the heading: a decision under another heading is left
     as it is, and the scope names that section by its own name (see The
     brief). If the file exists and the decision is missing or
     incomplete, revise it through `openspec-update-change`; this check
     is the confirmation for that write. If the file is missing, create
     it from `openspec instructions design --change <change> --json` and
     its template. The two refactor rules of step 1 apply: a refactor in
     scope becomes the first task group, and a refactor beyond the prompt
     is a question to the user before the commit. Validate and commit.
   - **Validation.** Run
     `openspec validate <change> --type change --strict --no-interactive`
     (see Validation). Start no round while it fails.
   - **The prompt tree.** Do "The prompt tree" below for the profile
     `opsx-spec`.

   Every round of this step is a round of that shipped profile: launch it
   with `--profile=opsx-spec` and the flags that "The prompt tree" gives.
4. **Triage the findings** (see Triage). Make the artifact fixes as
   "Artifact fixes" there says, validate, and commit the fixes. In the
   triage of a recheck, and of the last round that a decision asked for,
   a major or critical finding is never fixed here: see "Blockers of a
   recheck".
5. **Recheck or go on.**
   - After the triage of the first round, a recheck is needed when a
     fixed finding was major or critical, or when a fix or a decision
     changed a requirement, a scenario or the architecture decision,
     whatever the severity of its finding. Otherwise go to step 6.
   - The recheck is one round of step 3 whose scope is the fix commits
     (`git diff <reviewed commit>..HEAD`). Name in the scope the
     scenarios, tasks and documentation tasks those commits touch.
   - Triage the recheck (step 4): fix the accepted minors, and apply
     every decision of that triage, later batches included, before you
     choose the next step. If an applied decision ends with "then review
     the fix", run one last round of step 3 over all fix commits since
     the recheck; otherwise go to step 6.
   - After that last round, a major or critical finding that the triage
     does not reject goes to the user (see Asking the user), with fixes
     and "stop the run" as the options. Apply the chosen fix and the
     accepted minors, commit, and go to step 6. No further spec review
     round starts, whatever the answer says.

   A degraded round is run again and counts as none of these rounds.
6. **Apply.** First run
   `openspec validate <change> --type change --strict --no-interactive`
   (see Validation), also when the run starts here. Run
   `openspec-apply-change`. Run the tests and linters for
   every surface touched and fix failures. Commit. If tasks stay unchecked,
   run apply again for them; if a task is blocked, ask the user about it.
7. **Verify.** Run `openspec-verify-change`.
8. **Triage** every CRITICAL, WARNING and SUGGESTION. Validate before a
   commit that edits an artifact. Commit the fixes.
9. **Again or on.** If step 8 committed, go to step 7. Keep count of
   whether any pass of steps 7 to 9 committed since the last final review.
   When a pass commits nothing: after a final review, go to step 10 again,
   with a new count for its loop, if an earlier pass of this cycle
   committed, and to step 13 if none did; before any final review, go to
   step 10.
10. **Final review.** Goal: the code is correct and does what the change's
    specs and the brief say. Two parts, each over the whole
    implementation: the diff from the base of the implementation to the
    head (see The base of the implementation, and derive the base again at
    each entry into this step).
    - **The abstractions round**, when none ran yet in this run, or when
      the commits since the recorded post-triage head qualify under the
      rerun rule of step 12. Otherwise start the loop at once. It is one
      revmux round of the shipped profile `opsx-impl-abstractions` (see
      The prompt tree), in watch mode (see Watch mode), in the revmux
      task `<change>-abstractions`. Its
      scope is the whole implementation the first time, and every commit
      since the post-triage head later. Triage it (step 11) before the
      loop starts.
    - **The loop.** Run `revmux:revmux` in watch mode, loop mode
      (its `references/loop.md`), in the revmux task `<change>`, with the
      user's ordinary revmux configuration. Loop mode's rules decide the
      scope of each round (cumulative, from the base, with every exclusion
      of the earlier rounds), the profile of a later round, and the batch
      rule for findings in executed text. Run no abstractions round
      between the rounds of the loop.

    Name both task ids yourself on every revmux command. The revmux skill
    otherwise matches a task by its branch, and both tasks are on one
    branch: give the task file of `<change>-abstractions` no `branch` line.

    **What gates.** A finding gates when it is critical or major, the
    triage does not reject it, and no exclusion of the round's scope covers
    it. Start another round of the loop only after you fixed a gating
    finding of the last one. A round whose only majors are rejected or
    excluded is a clean round. A commit of minor fixes starts no round.

    **The end comes first.** Test these before any fix for the round's
    gating findings, and at the first that holds start no further round:
    a round with no gating finding (the clean end); a round whose count of
    gating findings in executable code is not lower than the round before
    and that repeats one of them; the fifth round; fixes that have grown
    the implementation well past its size at the first round. In the last
    three cases fix nothing more for that round's gating findings, report
    what is open and ask the user (see Asking the user), also where
    "Recurring findings" would try a different fix. For fixes that grew
    the change, give the size at the first round and the size now. The batch rule for
    executed text is inside the cap: when every gating finding of a round
    is in the skill text or a prompt file and the round is not the fifth,
    fix them in one batch and run one confirming round that reports
    nothing below major; the loop ends with that round, and if it returns
    a gating finding, report it and ask the user. In the fifth round there
    is no confirming round. A degraded round is run again and is no round
    of the loop; this takes the place of loop mode's rule to stop on it.

    In every iteration, run
    `openspec validate <change> --type change --strict --no-interactive`
    before a commit that edits an artifact.
11. **Triage** every round of step 10 and step 12, the abstractions rounds
    included (see Triage): fix an obvious finding, and get a decision for
    another before the next round. This takes the place of loop mode's "no
    questions until it stops": the council keeps the loop automatic. Fix
    the accepted minors of the last round; they start no round. Run
    `openspec validate <change> --type change --strict --no-interactive`
    before a commit that edits an artifact. Commit.
12. **After the loop ends.** After every end of the loop, the clean one and
    the stops alike, test the commits since the recorded post-triage head
    with the rerun rule. When the end asked the user, do it after the
    answer, and only if the run goes on.
    - **The rerun rule.** The range qualifies when a commit in it changes
      a shared abstraction's contract, or adds, removes or changes a use
      or a bypass of one. Read that from the diff: a file that an index
      entry locates, a call that an earlier abstractions round cited, a
      new direct call to something an existing abstraction wraps, or an
      added, removed or changed call to an existing shared abstraction.
      When you cannot rule it out, the range qualifies.
    - If the range qualifies, run one abstractions round over all commits
      of the range: one round for all of them, not one for each. Before
      you triage it, find out how the loop ended.
    - **A loop round is left** when the loop ended below five rounds at a
      clean round that is not the confirming round of the executed-text
      batch. Triage the abstractions round as usual (step 11). A fix of a
      gating finding of it is a gating fix like any other: resume the loop
      with its next round, same count, cumulative from the base. When the
      loop ends again, do step 12 again. Accepted minors are fixed and
      start no round.
    - **No loop round is left** after the fifth round, a repeated finding,
      fixes that grew the change, or the confirming round of the
      executed-text batch, clean or not and also below five. Reject the
      invalid findings of the abstractions round first. Every gating
      finding that remains is reserved for the user before any fix and
      before any council hand-over, an obvious one included. Ask (see
      Asking the user): fix it, with verification as the only check; leave
      it, recorded as open in the brief and the Report, and for a bypass
      that stays also in the design's list as "go around it" with the
      reason; or stop the run. Triage the minors as usual.
    - **Two records.** For every abstractions round keep two commits in
      the brief. Write the commit the round reviewed when the round ran.
      Write the head after its triage only after every authorized fix of
      that round, a fix the user approved included, and every edit that
      records an open finding is committed. The rerun rule and the scope
      of the next abstractions round use the second, so the fixes of a
      round never start another round for themselves.
    - If the final review committed anything, in the loop or in any
      abstractions round, go to step 7. Otherwise go to step 13.
13. **Done.** Close the council, run `council.sh cleanup --change <change>`
    (see Council), and report.

If a fix in steps 8, 11 or 12 changes behavior that the specs describe,
update the artifacts in the same commit (the `openspec-update-change`
skill), so code and specs agree.

## The prompt tree

The plugin ships two revmux profiles and their lenses in
`${CLAUDE_PLUGIN_ROOT}/revmux`: `opsx-spec` for the spec review (step 3) and
`opsx-impl-abstractions` for the abstractions round of the final review
(steps 10 and 12). A round that runs one of them is "a round of a shipped
profile" below. Resolve that folder to an absolute path; it is `<tree>`
below. Copy nothing from it into the project's `.revmux/` or into the
user's revmux configuration. A run that starts at step 10 does this
section before its abstractions round.

The Claude reviewer of both profiles runs on Fable, which has a weekly
limit of its own. Before **every** round of a shipped profile, after the
comparison of the tree below, get the folder of the round:

```
"${CLAUDE_PLUGIN_ROOT}/scripts/claude-model.sh" tree <tree>
```

It prints `<folder>`: `<tree>` itself, or a copy whose Claude reviewer runs
on Opus when 90% or more of the Fable limit is used. The copy lies in the
user's cache folder. When the user chose the base's tree, `<tree>` here is
that one. Use the one `<folder>` for every command of the round, and write
the model into the brief (item 8). When the script fails, start no round and
ask the user, naming its message.

Once per run, before the first round of a shipped profile:

- **The archive.** Read `paths.tasks_dir` from a plain `revmux config`
  (no `--config-dir`), run in the checkout under review; it is `<root>`
  below. When the revmux skill isolates the round in a checkout of the
  merge base, because the branch changes `.revmux/`, take the root by
  that skill's isolation rule and never from a path inside that checkout.
  One task keeps one root.

Before the first round of each shipped profile, `opsx-spec` and
`opsx-impl-abstractions`, and the comparison of the first item also before
every later round of a shipped profile, because the apply step and every
fix of the run can change a shipped file:

- **The tree inside the checkout.** If `git rev-parse --show-toplevel`
  contains `<tree>`, the plugin is installed from the repository under
  review: run `git diff --quiet <base> -- <tree>`, where `<base>` is the
  base of the implementation. Unchanged: use the tree, and say in the
  report that it came from the reviewed checkout. Changed: ask the user
  whether to review with the branch's tree or to stop the run. Offer the
  base's tree as a third option only when the base holds
  `prompts/profiles/<profile>.md` at that path, for the profile the round
  runs. The answer holds for the later rounds of the run while it still
  applies. A tree that was unchanged and now differs is a new question.
  So is a base's tree in use that lacks the profile of the next round:
  then the options are the branch's tree and stopping the run. Take the
  base's tree from a temporary `git worktree` of the base; keep that
  worktree until the last round of a shipped profile in the run, and
  remove it on every exit of the run. This answers the revmux skill's own
  rules check for an explicit `--config-dir` inside the checkout.
- **Both configurations.** Also before a later round whose `<folder>` is
  not that of the round before.
  `revmux config --config-dir <folder> --tasks-dir <root>` must succeed and
  list the profile the round runs. A plain `revmux config` must succeed
  too: it is the configuration of the final review's loop, and a project
  copy of a shipped profile without the lenses it names breaks it. Then
  run the revmux skill's preflight,
  `preflight.sh <profile> --config-dir <folder>`. If one of the three fails,
  start no round and ask the user, naming the cause. If the project layer
  the round runs with holds a profile with a shipped name or a lens with a
  shipped name, name that file in the report. If the branch adds such a
  file and the revmux skill's isolation leaves it out, say in the report
  that it was not used.

In every round of a shipped profile:

- Pass `--config-dir <folder>` on every revmux command of the round: the
  revmux skill's `preflight.sh` and `task-state.sh`, `revmux config`,
  `revmux new`, the launch and `revmux web`. Pass `--tasks-dir <root>` on
  all of them except `preflight.sh`, which rejects it.
- Pass `--profile=<profile>` on the launch command. `preflight.sh` takes
  the profile as its first argument, with no option name:
  `preflight.sh <profile> --config-dir <folder>`. `task-state.sh` and the
  other commands take no profile.
- Pass `--idle-timeout=7m` and `--hard-timeout=45m` on the launch command
  (see Review timeout).

The loop of the final review gets none of these flags except
`--hard-timeout=45m` (see Review timeout): it keeps the user's ordinary
configuration.

## The base of the implementation

"The whole implementation" is the diff from the base of the
implementation to the head. The base is also what the shipped tree is
compared with (The prompt tree) and what decides whether the change caused
a mismatch with the index (Triage). It takes the place of loop mode's
"starting commit" for the scope of a round; the start commit of the run
stays the undo point. `P` is the change's first commit, `B0` its parent,
`H` the head.

1. **The first commit.** `P` is what
   `git log --full-history --diff-filter=A --format=%H -- openspec/changes/<change>/proposal.md`
   prints. One commit: that is `P`. More than one: the `P` that the brief
   records, when it is one of them; with no such record, ask the user with
   the commits listed. `B0` is `P^`. When the command prints nothing, or
   `git rev-parse --verify <P>^` fails (a shallow checkout, a proposal in
   the root commit), derive no base and ask the user for the base, naming
   the command.
2. **Eligible branches.** Every long-lived branch `L` of the Branch
   section's list, the remote's default branch included, that exists, is
   not the current branch and does not contain `H`
   (`git merge-base --is-ancestor <H> <L>` exits 1). In every
   `--is-ancestor` test only exit 0 is "yes" and only exit 1 is "no". A
   higher status is an error: derive no base from it and ask the user,
   naming the command.
3. **The candidates.** For each eligible `L`, every commit `m` that
   `git merge-base --all <H> <L>` prints, each distinct commit once:
   - `m` is `B0` or an ancestor of `B0`: ignore it.
   - `P` is `m` or an ancestor of `m`: `L` holds commits of the change
     itself. `m` is a candidate for a question.
   - `B0` is an ancestor of `m` and `m` does not hold `P`: `m` is a
     candidate for the forward move.
   - `m` is neither an ancestor nor a descendant of `B0`: a candidate for
     a question.
4. **The result.**
   - No candidate: the base is `B0`.
   - Every candidate is one for the forward move, one of them is a
     descendant of all the others or there is only one, and `P` is on the
     first-parent line of the branch
     (`git rev-list --first-parent <H> ^<B0>` lists `P`): the base is that
     commit. A long-lived branch that was merged in after the proposal
     brought the work of others, which is not the change.
   - Anything else: ask the user, not the council. List `B0` and each
     distinct candidate with its `git diff --shortstat <commit>..<H>`. The
     options: `B0`; with one candidate, that commit, and with more,
     "another listed commit", named in text; "stop the run".
5. **When.** Step 2 records the base in the brief, with `P` and how the
   base was resolved. Derive it again at a start later than step 2 and at
   each entry into the final review, never between the rounds of one loop.
   A recorded resolution, a user's answer included, stands while the
   derivation returns the same `P` and the same candidates. A base that
   changed is written into the brief and named in the Report.

## Validation

`openspec validate <change> --type change --strict --no-interactive` is a
gate. Run it before the first spec review round, on entry to step 6
whatever step the run started at, and before every commit that edits a
planning artifact: the entry check of step 3, step 4, after a council or
user decision, step 8, every iteration of step 10's loop, step 11 and
step 12. A
commit of `openspec-apply-change` that only marks tasks done is exempt.

The gate is the exit status: a zero exit with informational lines is
valid. Start no review round and no apply while it fails. A failure with
one repair is fixed like an obvious finding. A failure that two different
repairs would settle, or whose repair changes the scope, is one question
to the user, not to the council, also when `council.sh check` passes: the
failing edits are not committed, and a council needs a clean tree. After the
answer, repair, validate again and commit.

## Branch

Long-lived branches: `main`, `master`, `develop`, `dev`, `development`,
`trunk`, `staging`, `production`, `release/*`, and the remote's default
branch (`git symbolic-ref --short refs/remotes/origin/HEAD`). Every other
branch is a feature branch.

- **On a long-lived branch:** create a new branch from it.
- **On a feature branch, and the original prompt says where the change
  goes** ("add it to this branch", "branch off develop"): do that, without
  asking.
- **On a feature branch in a linked worktree, and the prompt does not
  say:** stay on the current branch, without asking. The worktree was made
  for this work, for example by `claude -w`. The worktree is linked when
  `git rev-parse --path-format=absolute --git-dir` and the same command
  with `--git-common-dir` print different paths.
- **On a feature branch in the main worktree, and the prompt does not
  say:** ask, as one question with the current branch and its last commits
  as context:
  1. Create a new branch from the current one.
  2. Create a new branch from a long-lived branch (list the local ones; the
     new artifacts carry over the switch).
  3. Stay on the current branch.

Name a new branch after the change (`<change-name>`). If the prompt or the
current branch carries a Jira task ID, follow the user's branch rules
(CLAUDE.md), e.g. `abc123_<change_name>`. Record the choice in the brief.

## Triage

Sort every finding into one of three groups:

- **Invalid** — wrong, already handled, or outside the scope the brief
  states. Reject it with a concrete reason; add it to the brief.
- **Obvious** — there is one clearly correct fix, it contradicts nothing in
  the prompt, the explore answers or the decisions, and it changes no
  behavior, API, scope or UX that the user would notice. Fix it.
- **Non-obvious** — two or more valid fixes, a change to behavior or scope,
  a contradiction with an earlier answer, a cost or risk trade-off, or
  reviewers that disagree. Get a decision: from the council when
  `council.sh check` passes (see Council), from the user otherwise (see
  Asking the user).

Findings that name the same failure and the same remedy are one finding,
whatever places they cite: keep every place, take the highest severity
among them, and count it once in the report.

**Artifact fixes.** Revise every artifact that a fix affects in the same
commit: through `openspec-update-change` when it is installed, by direct
edits otherwise. The accepted finding or the applied decision is the
confirmation that skill asks for (see Overview). The skill creates no
artifact that has no file yet: when a fix needs one, settle any skip
marker first, then create the file from
`openspec instructions <artifact> --change <change> --json` and its
template.

**Blockers of a recheck.** In the triage of the recheck of step 5, and of
the last round that a decision asked for, reject the invalid findings
first. Every major or critical finding that remains is non-obvious by
rule: edit nothing for it, also when one fix is visible, and also when it
is a first return (see Recurring findings). After the last round such a
finding goes to the user and not to the council, with fixes and "stop the
run" as the options (step 5). After the recheck, each option
of its question is a concrete fix with its sequel: "fix A, then apply" or
"fix A, then review the fix". Never offer an option that does nothing
except another review: it chooses no fix and leaves nothing new to review. A
fix outside the options, a council's `CUSTOM` or the user's own text,
states its sequel in the same words; when it states none after the
recheck, the sequel is "then review the fix". After the last round no
sequel applies: the fix is applied and the run goes to step 6.

**Abstraction findings.** The lens `opsx-abstractions` gives a finding
about an existing abstraction one class: use it, extend it, narrow it or
go around it; a finding about other code without a caller has no class.
The conditions below are necessary, not sufficient: "Blockers of a
recheck" still decides a major or critical finding of the spec review's
recheck and last round. In the spec review a fix is a revision of the
artifacts; in the final review it is an edit of the code.

- "Use it" is obvious only when the existing abstraction gives the same
  behavior at that place, failures, defaults and side effects included,
  and needs no change itself.
- "Narrow it" and code without a caller are obvious only when this change
  removed the last caller, the part is not exported, not documented as a
  contract, not reached by a dynamic lookup or a hook, and no test
  protects a supported contract. The removal takes the part's tests and
  documentation with it.
- "Extend it", "go around it" and every doubtful case are non-obvious.
- Before apply, a refactor that only this change needs becomes tasks
  before the tasks that use it. A refactor beyond the change is a question
  to the user before step 6; a council's decision does not authorize it.
- After apply, a decision to extend that serves only this change is made
  in place, as the fix of the finding: the extension and the replacement
  as one fix, with tests that fail on the old code. In the same commit add
  the matching tasks to `tasks.md`, already checked, before the tasks that
  use the extension; update the design's list of abstractions and the
  delta specs where behavior changes; update the index entry when the
  project has an index, and create neither the file nor the section when
  it has none. Never go back to step 6 for it. The fix gates as
  its finding does: a minor alone starts no round, and verification is the
  check of its fix.
- When an "extend it" finding comes from an abstractions round after the
  loop, the question says what will review the fix, by the first of these
  that holds. No loop round is left: "verification only". The finding
  gates, or a gating fix of the same batch is already made: "a round of
  the loop". A gating finding of the same batch is still undecided: "it
  depends on a decision that is still open". Otherwise: "verification
  only".
- After apply, a refactor beyond the change is a question to the user at
  once, not to the council: leave the bypass and record it in `design.md`
  as "go around it" with the reason; do the refactor in this change, in
  place as above; or stop the run.
- revmux's verify stage can move a finding to the `immaterial` or the
  `pre_existing` list. In every round that carries the lens, read those
  two lists too, and triage each finding of the lens there that this
  change caused: a no-caller finding (the lens puts the removed call into
  it), a mismatch between an index entry and the code, and a finding about
  the design's list of abstractions (a missing list, an abstraction it
  leaves out, a class the code does not support, a missing index task).
- **Index drift.** A mismatch between an index entry and the code that was
  already there at the base of the implementation is listed in the Report
  and nowhere else, also when the change touches that entry's code: no
  fix, no commit, no question to the council. A mismatch that the change
  caused is triaged, and the index is updated in the change.

Fix all the obvious ones first, then get the decisions. For each fix sweep the same shape
across the repo and every artifact at once. Prove each code fix with a
test that fails on the old code.

## Council

When `council.sh check` passes, the non-obvious findings of a triage go to a
council, not to the user: a Claude Code and a Codex in a new agterm session.
They debate through mailbox chat and choose a fix for each question.
`council.sh` below is `${CLAUDE_PLUGIN_ROOT}/scripts/council.sh`; it does
the agterm work. `${CLAUDE_PLUGIN_ROOT}/council-rules.md` holds the members' rules
and the decision format.

The council is optional. Before the first hand-over of a run, run
`council.sh check`, and let its exit status decide, not what you know about
the terminal. Exit 5 means no council can run here (its message says why: no
agterm session, a missing `agtermctl`, `jq`, `codex` or `mailbox-chat.py`, or
a background job that cannot reach agterm): ask the user every non-obvious
question of this run (see Asking the user), and name the reason once, in the
report.

**A background job.** When `CLAUDE_JOB_DIR` is set, this session runs under
Claude Code's daemon, and its `AGTERM_*`, `REX_*` and `TERM_PROGRAM` variables
belong to the terminal that first started the daemon. Conclude nothing from
them. The scripts ignore them and open the council and the reviews in an
agterm workspace of the run, `opsx-flow: <change> (<job id>)`, beside whatever
the user looks at and without taking the focus. Give the user the `link` that
`start` prints at once. Never call `agtermctl` yourself: `council.sh` finds
the right window. In any other session the council opens beside this one.

The members only research and decide. `council.sh` starts them read-only:
the chair can write in `.opsx-flow/` only, Codex in `.opsx-flow/` and in
temp folders, they can search and read the web, and what they are not
allowed is refused without a prompt. The chair runs no `kubectl`, `helm`,
`aws` or `terraform` command unless the user allowed it in their own
list; `${CLAUDE_PLUGIN_ROOT}/council-allow.txt` ships only deny rules and
examples.
The allow rules in the user's own Claude Code settings still apply to the
chair; `council.sh` denies the usual state changes (`git commit`,
`git push`, `kubectl apply` and the like) on top of them, and that list
cannot be complete. The user's own
additions live in `~/.config/opsx-flow/council-allow.txt`, in the same
format. Beside it, the user's `council-dirs.txt` lists folders that every
council can search, one per line, for example a root with all their
checkouts. A repo inside `~/.claude` cannot host a council: Claude
Code refuses the chair's write there. Commit the obvious
fixes of the triage before the hand-over, so the members read a clean tree
and `wait` can prove that they left it unchanged.

Only triage questions go to the council. The branch question, a blocked
task and the troubles in "Keep going" stay with the user.

1. **Write the context file** `.opsx-flow/<change>.council-<N>.md`, N being
   the batch number. Header: the change, the repo root, the batch number,
   the absolute path of the decision file,
   `.opsx-flow/<change>.council-<N>.decision.md`, and a line "Folders the
   chair can search" with the council's folder list. For a batch that
   starts a council, build that list now, before the hand-over: every
   checkout a question names, which step 2 passes as `--add-dir`, then
   the user's folders, read once with `council.sh settings <repo root>`
   (`permissions.additionalDirectories`); record the list in the brief.
   For a later batch of a running session, write the recorded list: a
   session's folders are fixed when it starts. Then the brief, items 1–5
   in full. Then every queued question under its ID, written as for the
   user (Context, Example workflow, Options, your recommendation), and for
   a recurring finding each fix tried and why it failed. For a blocker of
   a recheck, write each option as a fix with its sequel (see Triage). Put a question
   before the ones that depend on it.
   A context file and its decision path serve one council only: neither
   file may exist before the hand-over, and a pair that one council has
   received never goes to another `start`. For attempt K (2 or more) of
   batch N write the batch again as `.opsx-flow/<change>.council-<N>.try<K>.md`
   with the decision path `…council-<N>.try<K>.decision.md` in its header.
   Leave the files of earlier attempts in place and never read a decision
   from them: a council that answers late must not be taken for the new one.
2. **Hand it over.** First batch of the run:
   `council.sh start --cwd <repo root> --name "council <change>" --change <change> --context <absolute path>`.
   When a question is about code in another checkout, add
   `--add-dir <its absolute path>` for each one, also when the user's
   `council-dirs.txt` may already cover it: a folder given twice counts
   once. Outside the repo and the added folders the chair can read single
   files and cannot search.
   The context file must be complete, its folder line included, before
   `start` or `send` runs: the members read it at once.
   `start` chooses the chair's model as "The prompt tree" does for a
   reviewer, and prints it as `claudeModel` with the reason on stderr:
   write both into the brief (item 8).
   `start` prints the session and pane ids; record them in the brief
   beside the folder list. Read the user's folders again only for a new
   `start`. Later
   batches reuse that session, so the members keep their context:
   `council.sh send --session <id> --pane <claudePane> --context <absolute path>`.
   Exit 2 from `send` means the session is closed: `start` a new one.
   `send` cannot add a folder: when a later batch needs a checkout that
   is not in the recorded list, close the session and `start` a new
   council with every `--add-dir` the run needs. Do the same, with the
   recorded folders, when Opus was forced after the session started and its
   chair runs on Fable: `send` would only mail that chair.
3. **Wait** with
   `council.sh wait --session <id> --context <absolute path> --decision <absolute path>`
   as a background Bash command. The script's own timeout is 45 minutes,
   and the Bash tool stops a background command at its `timeout`
   parameter, 10 minutes by default: set `timeout` to 2760000, or to the
   largest value the tool allows. If the tool stops `wait` before the
   script exits, run the same `wait` again. Do not poll and do not read
   the panes meanwhile.
4. **Check the decision file**: one section for every ID of the batch, each
   ID once, each with one outcome. If something is missing: delete the
   file and check that it is gone, then say what is missing with
   `council.sh tell --session <id> --pane <claudePane> "<text>"`, then wait
   again on the same path. This order matters: a fast corrected answer must
   not be the file that gets deleted.
5. **Apply the decisions one at a time, in order.** After each one, record
   it in the brief and look again at the rest of the batch, as after a
   user's answer: a decision whose question the applied change settled is
   dropped; one whose question it changed is not applied, and the question
   goes into the next batch under a new ID, marked "replaces Q<n>".
   `REJECT` goes to the rejected findings. `ESCALATE` becomes one question
   to the user (see Asking the user). A question that a fix creates goes
   into the next batch.
6. Copy the decision file's "Refused commands" into the brief, under an
   item of its own after the numbered ones, **Refused commands**, with the
   batch number. Never add a
   command to either `council-allow.txt` yourself, and never edit
   `council-dirs.txt` yourself: the user decides what the members may run
   and where they may search.
7. Validate and commit as after any triage. The next review round judges
   the result when the loop rule of that step starts one: for the spec
   review that is step 5, for the final review steps 10 and 12, and a
   council's decision alone starts no round.

One council session serves the whole run, however many batches it gets.
Close it with `council.sh close --session <id>` when the run ends (step 13),
when the user says stop, and before a new council replaces it. At the end of
the run and when the user says stop, also without a council, run
`council.sh cleanup --change <change>` after that: it removes the workspace of
a background job if it is empty, and does nothing elsewhere. The debate
goes with the session; the decision files keep the outcomes, the reasons
and the dissent. A council's agreement authorizes nothing beyond the fix
itself.

| Trouble | Do |
|---|---|
| `start` exits 5 | No council can run here: ask the user, as after a failed `check` |
| `start` exits 1 (it prints why and what the panes showed, and closes the session) | Write the batch again as a new attempt and run `start` once more |
| `start` exits 1 and names a trust prompt | It prints the chair's pane. If the prompt names an `--add-dir` folder, run `start` again without that folder and keep the others, and name the folder in the report. If it names the repository itself or a folder of the user's `council-dirs.txt`, which no option can leave out, ask the user this batch's questions and name the folder. If the output does not show which folder it is, leave all `--add-dir` folders out and list them in the report |
| `wait` exits 4 (both members stopped without a decision), 124 (timeout) or 2 (session closed) | Read both panes with `council.sh panes --session <id>`, close the session, write the batch again as a new attempt and `start` a new council for it. When the chair's pane shows a refusal because of a usage limit, do "A used-up limit" first |
| `wait` exits 3 (the head commit or the worktree changed during the council) | Stop. Close the session, show the user `git status --short` and `git log -3 --oneline`, and ask what to do; apply no decision of that batch |
| The second attempt fails too | Ask the user this batch's questions (see Asking the user) and say why the council did not run |

## Asking the user

Use this when `council.sh check` fails, for every question that a step or a
rule of this skill reserves for the user, for a question the council
escalated, and when the council could not run.

Ask **one question per `AskUserQuestion` call**. Never batch them: an
answer can settle, change or create the next questions, and the user may
change their mind.

Each question stands on its own, because the user may see only the dialog:

- **Context** — what the finding is about, where (`file:line` or artifact
  and section), and which reviewer raised it.
- **Example workflow** — a short concrete scenario: what a user or caller
  does, step by step, and where it goes wrong or becomes unclear.
- **Options** — 2–4 possible fixes. Each `description` says what changes
  and its cost. Use `preview` to show the changed spec text or code. Put
  your recommendation first, marked "(Recommended)".

After each answer:

1. Apply it and add it to the decisions in the brief.
2. Look again at the questions still in the queue. Drop the ones the
   answer settled, rewrite the ones it changed, add the ones it created.
   Fixes that became obvious, make without asking.
3. If the answer reverses an earlier decision, undo what that decision
   made, mark it "replaced" in the brief, and treat the area as changed.

## Recurring findings

A finding recurs when the same mechanism comes back at the same place after
its fix. Check the fix history in the brief on every triage.

- **First return:** the fix treated a symptom. Do not repeat it or patch on
  top of it. Find the root cause again and fix it a different way: a
  different layer, a different design, or remove the code path. Record the
  new approach in the fix history.
- **In a recheck of the spec review** a major or critical finding is a
  question at its first return already (see Triage, "Blockers of a
  recheck").
- **In the loop of the final review** a gating finding in executable code
  that repeats while the count of such findings did not fall ends the loop
  with a question to the user (step 10). A repeated finding in executed
  text follows the batch rule.
- **Second return:** the fix needs a decision. Make it a non-obvious
  question: show each fix tried and why it failed, and offer the options.

## Watch mode

Run every revmux round of this flow, reruns included, in the revmux
skill's overlay form, so that the user can watch the reviewers. This skill
is the request to watch: the revmux skill's headless default does not
apply here. The overlay works in agterm, in Rex and in the other terminals
that the revmux skill lists. Never go headless because of the terminal's
name.

Start the revmux skill's launcher through this plugin's wrapper, with the
absolute path of that skill's `scripts/launch-revmux.sh` first:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/watch-review.sh" --change <change> <launch-revmux.sh> --task <id> --run <name> [any revmux flag]
```

The wrapper gives the launcher the variables that it needs in Rex, and
changes nothing in agterm. Exit codes and output are the launcher's.

In a background job (see Council) the launcher does not run. The wrapper opens
an agterm session in the workspace of the run, which revmux fills and which
closes when revmux ends. Output and exit codes mean the same. The user does
not see that session by itself: after the launch read the command's stderr
until it has the `agterm://session/` link or an error, for at most 60 seconds,
and give the user the link. Then wait for the end as usual.

When stderr has a line that begins with
`watch-review: background job without a window:`, a second attempt would end
the same way. Run this round headless at once, as in item 3 below, and quote
that line as the error. The steps below are for every other failure.

When the launcher exits 3 and the round's archive has no `findings.json`:

1. Read the launcher's stderr. Correct the cause that it names, then run
   the wrapper again.
2. If it names no cause, run the wrapper once more. Inside agterm set
   `REVMUX_AGTERM_PERCENT=80` for that run: it asks for the floating panel
   in place of the overlay on one pane.
3. If that also fails, run this one round headless (`--no-tui`). Tell the
   user at once that the round has no window, quote the launcher's error,
   and give the `tail -f` command for the log. Name the round in the
   Report too.

Try watch mode first again in the next round: one failure does not make
the rest of the run headless.

## Review timeout

revmux stops a reviewer after its hard timeout, 20 minutes by default,
and starts it once more from zero. A reviewer at a high effort that reads
sources and runs experiments is still working at that point, so both
attempts end as "degraded: context deadline exceeded" and the round has
one reviewer fewer. Pass `--hard-timeout=45m` on the launch command of
every round. Pass it as a flag, never through a config file under
`.revmux/`: a written config does not follow revmux's updates.

revmux also stops a reviewer that gives no output for its idle timeout,
2 minutes by default. A Codex reviewer whose stream died is silent for
5 minutes before Codex itself opens a new one and goes on. In a round of a
shipped profile, in the spec review and in the abstractions round of the
final review, pass `--idle-timeout=7m` on the launch command, as a flag
too. In the loop of the final review leave `--idle-timeout` at its
default.
A Codex reviewer's log in the round's `agents/` folder stays empty until
the reviewer finishes, so an empty log is not a hang: its live activity
is in the newest session file under the Codex home
(`${CODEX_HOME:-~/.codex}/sessions`).

A round can now take up to 90 minutes for the reviewers, plus synthesis
and verification. Launch it as a background Bash command with `timeout`
set to the largest value the tool allows. If the tool stops the launcher
first, the review in the overlay, or in the session of a background job,
goes on: read the round's
`findings.json` when it exists, as revmux's skill says, and do not start
the round again while that review runs. Then treat the result as usual:
a degraded round is run again (see Keep going).

## Keep going

The run is automatic. It ends at step 13; nothing else ends it unless the
user says stop. Handle trouble and continue:

| Trouble | Do |
|---|---|
| A revmux run exits 2 | Read its stderr log. If it names a failed write of the report, the review is complete: read `findings.json` from the round's archive. If it says that every source degraded, treat the round as a degraded one: the rows below apply, with the round's events and raw logs as the evidence. Otherwise run the round again |
| A revmux run is degraded | Run the round again; a degraded run is not a clean round, and it counts as no round of step 5 and as no round of the final review's loop. For a round of a shipped profile, see the next two rows first |
| A round of a shipped profile is degraded | Before any rerun, look for a model error in the degrade reason and, for a Claude reviewer, in its raw log and its retry log in the round's `agents/` folder. When one is found, ask the user at once, name the model and the profile file, and run the round again after the answer. A usage limit of the Claude reviewer is the exception: do "A used-up limit" |
| A round of a shipped profile is degraded because a reviewer stalled | Run it again with `--idle-timeout=10m` |
| A check of "The prompt tree" fails | Start no round. Ask the user and name the cause |
| The revmux launcher exits 3 | Check the round's archive first. If `findings.json` is there, the review is complete: read it. Otherwise do the steps in Watch mode, which begin with the case of a background job that got no window |
| revmux is not installed (exit 127) | Ask the user; the review steps cannot run without it |
| Tests or linters fail after a fix | Find the cause and fix again, the same as a recurring finding |
| The council fails to start or to answer | See the table in Council |
| The same trouble happens three times in a row | Ask the user, with what was tried |
| The user says stop | Stop, close the council, run `council.sh cleanup --change <change>`, and report where the run is |

### A used-up limit

A Claude member was refused because of a usage limit: the degrade reason,
the reviewer's raw log or retry log, or the chair's pane says so. A
`rate_limit_event` with the status `allowed_warning` is no refusal.

First run `"${CLAUDE_PLUGIN_ROOT}/scripts/claude-model.sh" used-limit` once.
It reads the usage report again and prints `fable`, `shared` or `unknown`,
with the shares on stderr: keep both for the tests and for a question. When
it fails, say in the question that the shares could not be read. Then test
in this order, and ask the user at the first that holds:

1. The round has another model error too: name both.
2. The member ran on Opus.
3. The refusal names a shared limit: a rejected `rate_limit_event` whose
   `rateLimitType` is `five_hour` or `seven_day`, or a message about the
   session limit or the weekly limit of all models.
4. `used-limit` printed anything except `fable`, or failed.
5. For a round: with `OPSX_FLOW_CLAUDE_MODEL=opus` in front of
   `claude-model.sh tree`, `revmux config` does not resolve the Claude
   reviewer to Opus. The project's own profile names another model: name
   that file.

When none holds, the Fable limit ran out. **Do not ask**, also when the
user forced Fable: write "Opus is forced for the rest of the run" into the
brief (item 8), and run the round, or the council's second attempt, again
on Opus.

The question names the limit and the shares. Its options, besides "stop
the run":

- a shared or an unknown limit, on Fable: go on with Opus for the rest of
  the run; the same again after the reset
- a limit reached on Opus: the same again after the reset
- the project's profile: the user changes the named file, then again
- another model error: as for that error alone
- for a council, in each case: the user answers this batch's questions

## Report

Narrate each step in one line. End with a table:
loop | rounds | auto-fixed | council-decided | asked | rejected | commits.
For the spec review, `rounds` counts the first round, the recheck and a
round that a decision asked for; a degraded run is not counted. Say when
the prompt tree came from the reviewed checkout, and name every project
file that replaced a shipped profile or a shipped lens, for a profile with
the model that revmux resolved for its Claude reviewer, Fable included.
Name each round and each council that ran on Opus in place of Fable, with
the reason. When the Fable limit ran out during the run, say: "Fable was out
of limits, Opus was used." Say once when the limit could not be read, and
why. For the final
review, count the abstractions rounds and the rounds of the loop
separately, and name the base and how it was resolved. Without an index,
say once: "No index in `docs/architecture.md`: abstractions were found by
search." When the lookup of the index failed, name the failure and do not
say that there was no index. List under "Index drift" every mismatch between the index and the
code that was already there at the base; these are not fixed. List every
gating finding that the user chose to leave.
Then list every question of the run, the superseded ones included:
ID | question | decided by (council, user) | outcome | solution chosen |
dissent. Name the decision files in `.opsx-flow/` that hold the reasons,
and confirm that the council session is closed. In a background job quote also
the line that `council.sh cleanup` printed about the workspace, or its error
when agterm did not answer.
If the members had commands refused, list them, each distinct command
once: member | command | what it was for | the rule line to add. Write the
rule line ready to paste into `~/.config/opsx-flow/council-allow.txt`, as narrow as the
command allows (`Bash(gcloud compute instances list*)`, not
`Bash(gcloud *)`), and write "do not add" with the reason for a command
that can change state or print a secret. Before you suggest a rule line,
compare the command with `permissions.deny` in the output of
`council.sh settings <repo root>`: a deny rule wins over every allow
rule. Compare a command with a leading option in its rewritten form (see
below). When one matches (`git branch --contains <sha>` against
`Bash(git branch*)`), write "no rule can allow it" and name that deny
rule. `council.sh` always refuses a
`git`, `kubectl`, `helm` or `terraform` command with an option before
the subcommand, and `rg` with `--pre` or `--hostname-bin`; no allow rule changes
that. For such a command give the rule for its rewritten form, with the
same options and no wildcard that the command did not need
(`Bash(kubectl get pods -n prod)` for `kubectl -n prod get pods`). Write
"no rule can allow it" for those `rg` options, and for a command whose
leading option is not valid after the subcommand (`terraform -chdir=…`,
`git -C …`). A `git` command that Claude Code refused inside a folder
the council already had gets its rule line: there only the `git`
subcommands with an allow rule run. For git's own error about
`safe.bareRepository` write "no rule can allow it", and name a linked
worktree of that repository as the way. Only for a read that was refused
because its path is in a checkout the council did not have, write no
rule: say that the next run needs `--add-dir` for that folder, or a line
in the user's `council-dirs.txt`. For a Codex command say that
Codex needs `COUNCIL_CODEX_NETWORK=1`, or that the chair can run it once
the rule exists.
Then state the change, branch, head commit, the start commit for undo, the
brief's path, and that nothing is pushed. Next step: `openspec-archive-change`,
then push/merge with the user's go-ahead. Run revmux's archive housekeeping
once, after the run.
