---
name: opsx-flow
description: Use after OpenSpec explore, when the user has decided to propose and wants the whole change driven to done, or says "opsx-flow", "drive this change", "propose and implement with review". Runs propose, a revmux spec review, apply, verify and a revmux implementation review in loops, fixes obvious findings, and gets a decision on the rest: inside agterm from a Claude + Codex council in a new session, elsewhere from the user, one question at a time. Can start later, e.g. "start from review after implementation".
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
by a council of two agents when the run is inside agterm, and by the user
otherwise.

Invoking this skill authorizes every step below in one run, including
apply after propose (this overrides the "stop after planning" boundary of
`openspec-propose`) and the local commits. Pushing, merging, archiving and
deploying stay with the user.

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

On a resume the file may already exist: read it first, and add to it.
Pass items 1–4 into every revmux round as context, and repeat items 3–4 in
its scope as exclusions, so a settled point is not raised again.

## "Changed" means a commit

A step changed something if it left
`git status --porcelain -- . ':!.opsx-flow'` non-empty.
Commit right after every such step, one commit per step. Every "if there
were changes" test below is "did that step or loop commit".

## Steps

1. **Propose.** Run `openspec-propose` with the argument and the explore
   context. Write the brief. Do not commit yet.
2. **Branch and commit.** Choose the branch (see Branch), switch to it with
   the new artifacts still uncommitted, and commit them there. Every later
   fix then lands on top of this commit, so the history keeps the proposal
   as it was first written.
3. **Spec review.** Run `revmux:revmux` in the overlay (watch) form over
   the change directory `openspec/changes/<change>/`. Goal of the round:
   do the artifacts deliver the original prompt and the explore answers;
   are proposal, specs, design and tasks consistent with each other;
   is anything missing, contradictory, untestable or out of scope.
   Use the `expert` profile (`--profile=expert`) for every round of this
   step: the user asks for it explicitly here. It does not apply to step 10.
   Pass `--hard-timeout=45m` to every revmux round of this step and of
   step 10 (see Review timeout).
4. **Triage the findings** (see Triage). Commit the fixes.
5. If step 4 committed, go to step 3. Later rounds review the fix commit.
6. **Apply.** Run `openspec-apply-change`. Run the tests and linters for
   every surface touched and fix failures. Commit. If tasks stay unchecked,
   run apply again for them; if a task is blocked, ask the user about it.
7. **Verify.** Run `openspec-verify-change`.
8. **Triage** every CRITICAL, WARNING and SUGGESTION. Commit the fixes.
9. If step 8 committed, go to step 7.
10. **Final review.** Run `revmux:revmux` in the overlay form, loop mode
    (its `references/loop.md`), over the whole implementation: the branch,
    or the commits since the start commit. Goal: the code is correct and
    does what the change's specs and the brief say.
11. **Triage** the findings. Commit. If this committed, go to step 10;
    that round reviews the fix commit.
12. If any round of the 10–11 loop committed, go to step 7.
13. **Done.** Report.

If a fix in steps 8 or 11 changes behavior that the specs describe, update
the artifacts in the same commit (the `openspec-update-change` skill), so
code and specs agree.

## Branch

Long-lived branches: `main`, `master`, `develop`, `dev`, `development`,
`trunk`, `staging`, `production`, `release/*`, and the remote's default
branch (`git symbolic-ref --short refs/remotes/origin/HEAD`). Every other
branch is a feature branch.

- **On a long-lived branch:** create a new branch from it.
- **On a feature branch, and the original prompt says where the change
  goes** ("add it to this branch", "branch off develop"): do that, without
  asking.
- **On a feature branch, and the prompt does not say:** ask, as one
  question with the current branch and its last commits as context:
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
  reviewers that disagree. Get a decision: from the council inside agterm
  (see Council), from the user elsewhere (see Asking the user).

Fix all the obvious ones first, then get the decisions. For each fix sweep the same shape
across the repo and every artifact at once. Prove each code fix with a
test that fails on the old code.

## Council

Inside agterm the non-obvious findings of a triage go to a council, not to
the user: a Claude Code and a Codex in a new agterm session beside this
one. They debate through mailbox chat and choose a fix for each question.
`council.sh` below is `${CLAUDE_SKILL_DIR}/scripts/council.sh`; it does the
agterm work. `council-rules.md` beside this file holds the members' rules
and the decision format.

The council is optional. Before the first hand-over of a run, run
`council.sh check`. Exit 5 means no council can run here (the run is not
inside agterm, or agterm's `agtermctl`, `jq`, `codex` or `mailbox-chat.py`
is missing): ask the user every non-obvious question of this run (see
Asking the user), and name the reason once, in the report.

The members only research and decide. `council.sh` starts them read-only:
the chair can write in `.opsx-flow/` only, Codex in `.opsx-flow/` and in
temp folders, they can search and read the web, and what they are not
allowed is refused without a prompt. The chair runs no `kubectl`, `helm`,
`aws` or `terraform` command unless the user allowed it in their own
list; `council-allow.txt` beside this file ships only deny rules and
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
   a recurring finding each fix tried and why it failed. Put a question
   before the ones that depend on it.
   A context file and its decision path serve one council only: neither
   file may exist before the hand-over, and a pair that one council has
   received never goes to another `start`. For attempt K (2 or more) of
   batch N write the batch again as `.opsx-flow/<change>.council-<N>.try<K>.md`
   with the decision path `…council-<N>.try<K>.decision.md` in its header.
   Leave the files of earlier attempts in place and never read a decision
   from them: a council that answers late must not be taken for the new one.
2. **Hand it over.** First batch of the run:
   `council.sh start --cwd <repo root> --name "council <change>" --context <absolute path>`.
   When a question is about code in another checkout, add
   `--add-dir <its absolute path>` for each one, also when the user's
   `council-dirs.txt` may already cover it: a folder given twice counts
   once. Outside the repo and the added folders the chair can read single
   files and cannot search.
   The context file must be complete, its folder line included, before
   `start` or `send` runs: the members read it at once.
   `start` prints the session and pane ids; record them in the brief
   beside the folder list. Read the user's folders again only for a new
   `start`. Later
   batches reuse that session, so the members keep their context:
   `council.sh send --session <id> --pane <claudePane> --context <absolute path>`.
   Exit 2 from `send` means the session is closed: `start` a new one.
   `send` cannot add a folder: when a later batch needs a checkout that
   is not in the recorded list, close the session and `start` a new
   council with every `--add-dir` the run needs.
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
   file and check that it is gone, then say what is missing in an
   `agtermctl msg send --to <session>:<claudePane>`, then wait again on the
   same path. This order matters: a fast corrected answer must not be the
   file that gets deleted.
5. **Apply the decisions one at a time, in order.** After each one, record
   it in the brief and look again at the rest of the batch, as after a
   user's answer: a decision whose question the applied change settled is
   dropped; one whose question it changed is not applied, and the question
   goes into the next batch under a new ID, marked "replaces Q<n>".
   `REJECT` goes to the rejected findings. `ESCALATE` becomes one question
   to the user (see Asking the user). A question that a fix creates goes
   into the next batch.
6. Copy the decision file's "Refused commands" into the brief, under a
   sixth item, **Refused commands**, with the batch number. Never add a
   command to either `council-allow.txt` yourself, and never edit
   `council-dirs.txt` yourself: the user decides what the members may run
   and where they may search.
7. Commit as after any triage. The next review round then judges the result.

One council session serves the whole run, however many batches it gets.
Close it with `council.sh close --session <id>` when the run ends (step 13),
when the user says stop, and before a new council replaces it. The debate
goes with the session; the decision files keep the outcomes, the reasons
and the dissent. A council's agreement authorizes nothing beyond the fix
itself.

| Trouble | Do |
|---|---|
| `start` exits 5 | No council can run here: ask the user, as after a failed `check` |
| `start` exits 1 (it prints why and what the panes showed, and closes the session) | Write the batch again as a new attempt and run `start` once more |
| `start` exits 1 and names a trust prompt | It prints the chair's pane. If the prompt names an `--add-dir` folder, run `start` again without that folder and keep the others, and name the folder in the report. If it names the repository itself or a folder of the user's `council-dirs.txt`, which no option can leave out, ask the user this batch's questions and name the folder. If the output does not show which folder it is, leave all `--add-dir` folders out and list them in the report |
| `wait` exits 4 (both members stopped without a decision), 124 (timeout) or 2 (session closed) | Read both panes with `agtermctl session text --target <id> --pane left` and `--pane right`, close the session, write the batch again as a new attempt and `start` a new council for it |
| `wait` exits 3 (the head commit or the worktree changed during the council) | Stop. Close the session, show the user `git status --short` and `git log -3 --oneline`, and ask what to do; apply no decision of that batch |
| The second attempt fails too | Ask the user this batch's questions (see Asking the user) and say why the council did not run |

## Asking the user

Use this outside agterm, for a question the council escalated, and when
the council could not run.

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
- **Second return:** the fix needs a decision. Make it a non-obvious
  question: show each fix tried and why it failed, and offer the options.

## Review timeout

revmux stops a reviewer after its hard timeout, 20 minutes by default,
and starts it once more from zero. A reviewer at a high effort that reads
sources and runs experiments is still working at that point, so both
attempts end as "degraded: context deadline exceeded" and the round has
one reviewer fewer. Pass `--hard-timeout=45m` on the launch command of
every round. Pass it as a flag, never through a config file under
`.revmux/`: a written config does not follow revmux's updates. Leave
`--idle-timeout` at its default.

A round can now take up to 90 minutes for the reviewers, plus synthesis
and verification. Launch it as a background Bash command with `timeout`
set to the largest value the tool allows. If the tool stops the launcher
first, the review in the overlay goes on: read the round's
`findings.json` when it exists, as revmux's skill says, and do not start
the round again while that review runs. Then treat the result as usual:
a degraded round is run again (see Keep going).

## Keep going

The run is automatic. It ends at step 13; nothing else ends it unless the
user says stop. Handle trouble and continue:

| Trouble | Do |
|---|---|
| A revmux run is degraded or exits 2 | Run the round again; a degraded run is not a clean round |
| The revmux launcher exits 3 | Run it again |
| revmux is not installed (exit 127) | Ask the user; the review steps cannot run without it |
| Tests or linters fail after a fix | Find the cause and fix again, the same as a recurring finding |
| The council fails to start or to answer | See the table in Council |
| The same trouble happens three times in a row | Ask the user, with what was tried |
| The user says stop | Stop and report where the run is |

## Report

Narrate each step in one line. End with a table:
loop | rounds | auto-fixed | council-decided | asked | rejected | commits.
Then list every question of the run, the superseded ones included:
ID | question | decided by (council, user) | outcome | solution chosen |
dissent. Name the decision files in `.opsx-flow/` that hold the reasons,
and confirm that the council session is closed.
If the members had commands refused, list them, each distinct command
once: member | command | what it was for | the rule line to add. Write the
rule line ready to paste into `~/.config/opsx-flow/council-allow.txt`, as narrow as the
command allows (`Bash(gcloud compute instances list*)`, not
`Bash(gcloud *)`), and write "do not add" with the reason for a command
that can change state or print a secret. `council.sh` always refuses a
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
