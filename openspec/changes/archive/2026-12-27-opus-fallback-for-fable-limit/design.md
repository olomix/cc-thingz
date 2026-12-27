# Design

## Context

See proposal.md for the motivation. Fable is named in two places:

- `plugins/opsx-flow/scripts/council.sh:240` starts the chair with
  `claude --model fable --effort high`.
- `plugins/opsx-flow/revmux/prompts/profiles/opsx-spec.md:3` and
  `opsx-impl-abstractions.md:3` set `model: claude/fable:high`. The roster
  entry `fable` inherits it. Synthesis and verify name `claude/opus:high`.

revmux 0.6.2 has no flag that replaces a model: it comes from the profile.

Checked on 2026-12-27 with Claude Code 2.1.358 and the installed revmux:

- `claude -p "/usage" --output-format json` gives a JSON object with
  `num_turns: 0`, zero tokens and, in `result`, the line
  `Current week (Fable): 99% used · resets Dec 28 at 3pm (…)`. It took 3.5 s,
  and 1.3 s with `--safe-mode`, which loads no hooks, plugins or MCP servers.
- With `ANTHROPIC_API_KEY` set, the answer has no limit lines.
- With the user's `verbose` setting on, the answer is a list of messages, also
  under `--safe-mode`. The report is in its `result` element.
- A copy of the tree with `claude/opus:xhigh` in place of
  `claude/fable:high` resolves in `revmux config --config-dir <copy>`.

## Architecture decision

**Proceed.** The existing parts fit. `council.sh` already builds the chair's
launch line from variables, and `council.sh` and `watch-review.sh` show the
place for a script that the skill calls (`plugins/opsx-flow/scripts/`). The
skill already passes the prompt tree as a path, `<tree>` in
`plugins/opsx-flow/skills/opsx-flow/SKILL.md`, so another folder can take its
place.

## Abstractions this change touches

- `plugins/opsx-flow/revmux` (the shipped tree): use it. The copy is made
  from it, so the prompts have one source.
- `${XDG_CACHE_HOME:-~/.cache}/opsx-flow`, the state folder of
  `council.sh start`: use it. The copies go there.
- The removal of old files at `plugins/opsx-flow/scripts/council.sh:212`: go
  around it. It is one inline line for single files, and `find -delete` does
  not remove a folder that is not empty. `claude-model.sh` has a line of its
  own, as `plugins/html-popup/skills/html-popup/scripts/html-popup.sh` has.
- `CLAUDE_BIN` in `council.sh`, which the tests replace: use it, in the new
  script too.
- `fake-council-tool.sh` in `tests/fixtures/`: extend it. It lacks an answer
  to the usage command.
- `make_sandbox` in `tests/opsx-flow_test.sh`: extend it. It must also unset
  the two new variables and those that control the fixture.

## Goals / Non-Goals

**Goals:**
- One place that decides the model, for the council and for revmux.
- A failed check never stops a run.

**Non-Goals:**
- No choice for Codex, and no third model after Opus.
- No change of model inside a running round or a running council session.

## Decisions

### One script, `claude-model.sh`

- `claude-model.sh choose` prints one line, `fable high` or `opus xhigh`, on
  stdout, and the reason on stderr.
- `claude-model.sh tree <tree>` makes the same choice and prints the folder
  for `--config-dir`: `<tree>` itself for Fable, the path of a copy for Opus.
- `claude-model.sh used-limit` prints `fable`, `shared` or `unknown`, and the
  shares on stderr. It ignores `OPSX_FLOW_CLAUDE_MODEL`.

`council.sh start` calls the first form, the driver the other two. A rule in the
skill text alone was rejected: the model would parse the usage report by eye,
and the tests could not cover it.

### Read the limit from `claude -p "/usage"`

The command is
`claude -p "/usage" --safe-mode --no-session-persistence --output-format json`
with stdin from `/dev/null`, without `ANTHROPIC_API_KEY`, under a 30 second
alarm (`perl -e 'alarm shift; exec @ARGV'`, because older macOS versions have
no `timeout`). Its output goes to a temporary file and not through a pipe or
a command substitution: a child of a stopped wrapper would hold those open
past the deadline.
The report goes through one reader. The share is the number before `% used` on the line of `.result` that starts
with `Current week (` and names Fable inside the parentheses. The environment
is otherwise unchanged, so `CLAUDE_CONFIG_DIR` selects the profile.
revmux removes the API key from its agents too, so the check and the reviewer
look at the same account.

When a share that the caller needs is not there in this form, the reader gives
the report to Haiku on stdin: `claude -p <question> --model haiku --safe-mode
--no-session-persistence --output-format json --json-schema <schema>`, under
an alarm of its own. The schema asks for `fable_percent`, `all_models_percent`
and `session_percent`, each a number or null (the user's decision, Q4). The
text comes first because it is free, gives the same result each time, and
works when the limit of all models is used up, where Haiku is refused too.
Measured: 99 in 3 of 3 runs, null in 3 of 3 runs without a Fable line, 99 with
changed wording, in 1.4 to 5.5 s with about 20,000 input tokens. An account
with no Fable limit pays this for each check.

Alternatives:
- Haiku for every reading: slower, and it fails when a shared limit is used up.
- `rate_limits` in the status line input: it exists only in an interactive
  session, and the fields this setup reads, `five_hour` and `seven_day`, are
  not the Fable limit.
- A small Fable prompt as a probe: it uses the limit it measures, and it
  succeeds at 99%.
- `claude --fallback-model opus`: its help covers a model that is "busy or
  unavailable" and does not mention a used limit; it cannot change the
  effort, and revmux does not pass it.
- The usage HTTP endpoint with the stored credentials: a script must not
  handle the token.

### The threshold is 90 percent

A check for 100% is too late: a round at 99% starts and then loses its
reviewer after minutes of work. How much of the weekly limit one round uses
was not measured, so 90 is a cautious guess. `OPSX_FLOW_FABLE_MAX` replaces it.
`OPSX_FLOW_CLAUDE_MODEL=fable|opus` forces the model and skips the check. A
forced Fable starts at any share; once its limit has run out, the run goes on
with Opus (the user's decision, Q1).

### A generated copy of the tree, not a second set of profiles

For Opus the script copies the tree to
`${XDG_CACHE_HOME:-~/.cache}/opsx-flow/revmux-tree.XXXXXX`. In the front
matter of each profile it replaces `claude/fable:<effort>` with
`claude/opus:xhigh` and the entry name `fable` with `opus`, so that the
findings name the real model. It copies with `cp -R`, never with `-p` or `-a`:
those keep the source's date, and the cleanup would then delete a new copy of
an old plugin. The cleanup takes only folders named `revmux-tree.` and six
characters, which is what `mktemp` makes. The script then checks that no front matter names Fable
and fails if one does.

Shipped `opsx-spec-opus` profiles were rejected: they repeat two long prompt
bodies, a project's own `opsx-spec` would no longer apply to the round, and
the comparison with the base would need more cases.

The driver resolves the source tree first, the base's tree included, compares
it with the base, and only then asks the script for the folder of this round.
All commands of one round use that one folder, and a folder that the round
before did not use gets the configuration check and the preflight again.

A project's own profile wins over the copy, because revmux reads `.revmux/`
after `--config-dir`. The driver therefore reads the reviewer's model from
`revmux config --config-dir <folder>`: that is the model in the record, and
when it is still Fable, a rerun on Opus is not possible and the user is asked.

### When the choice is made

Once before each round of a shipped profile and once in each
`council.sh start`. A choice for the whole run would be wrong after hours of
work. `council.sh send` keeps the session and its model.

### The record is in the brief

The brief gets an item "Models": the model of each round and council with the
reason, an unknown limit, and whether Opus is forced for the rest of the run.
An exported variable does not live from one command of the driver to the
next, so the driver sets it on each command from this record.

### When the limit runs out in the middle

The driver acts only on a real refusal: in the degrade reason, in the
reviewer's logs, or in the chair's pane. A warning event is none. It tests in
this order:

1. Another model error in the same round: ask.
2. The refusal itself names a shared limit (`five_hour` or `seven_day` in a
   rejected `rate_limit_event`, or the message text): ask.
3. `claude-model.sh used-limit` prints anything except `fable`: ask.
4. The rerun does not resolve the reviewer to Opus (rounds only): ask.
5. Otherwise write "Opus is forced for the rest of the run" into the brief,
   and repeat the round or the council with `OPSX_FLOW_CLAUDE_MODEL=opus`.

It makes no difference whether the check or the user chose Fable. A limit
reached on Opus is always a question. The options of a question:

| Case | Options besides "stop the run" |
|---|---|
| Shared or unknown limit, on Fable | Opus; the same again after the reset |
| Limit reached on Opus | the same again after the reset |
| The project's profile keeps Fable | the user changes the named file, then again |
| Another model error | as today |
| Any of these for a council | also: the user answers the batch's questions |

An open council whose chair runs on Fable is closed when Opus becomes forced,
and the next batch starts a new one: `send` would only mail the same chair.

`used-limit` reads every line of the report that starts with `Current `, in
this order: `shared` when a line other than Fable's shows 100% or more;
`fable` when Fable is at or above the threshold, the line for all models is
present, and every other such line has a readable share; `unknown` for the
rest. Haiku is asked when a needed share is missing or not readable; a
session line may be absent.

The raw log as the only signal was rejected. The type
`seven_day_overage_included` appears only in the logs of Fable reviewers, but
its name is not documented, no rejected event was ever recorded here, and the
council has no such log.

## Risks / Trade-offs

- [The text of `/usage` is not a stable interface] → Haiku reads a text that
  the script does not know. If that fails too, an unknown limit keeps
  Fable, as today, and the report says so. If Fable is then refused, the run
  asks, also as today.
- [The report can lag behind a refusal] → A question that was not needed, or
  one lost round when a shared limit is used up and not shown yet.
- [Opus also uses the limit of all models] → Accepted: the alternative is a
  round without a Claude reviewer.
- [Two rounds of one loop can run on different models] → Accepted: the
  prompts are the same, and the report names the model of each.
- [In a round on Opus the reviewer and both stages are the same model] →
  Accepted: the Codex reviewer still gives the second vendor.
- [A copy is deleted while a round uses it] → Only copies older than a week
  are removed, and a copy does not keep the date of its source.
