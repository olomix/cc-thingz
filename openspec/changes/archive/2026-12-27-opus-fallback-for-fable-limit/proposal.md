# Proposal

## Why

The Claude reviewer of the spec review and the chair of the council run on
Fable. Fable has a weekly limit of its own, which often runs out while the
other Claude models still work; the review round then degrades and the
council does not answer. Claude Code can report that limit before a start:
`claude -p "/usage"` prints "Current week (Fable): 99% used" in 1 to 4
seconds and uses no tokens.

## What Changes

- Before each review round of a shipped profile and before each council
  start, opsx-flow reads the Fable limit from Claude Code.
- When 90% or more of it is used, `claude/opus:xhigh` takes the place of
  `claude/fable:high`, for the Claude reviewer and for the chair. The
  threshold can be changed.
- The script reads the text of the report. When it does not know the text, for
  example after an update of Claude Code, Haiku reads the shares from it.
- When the limit cannot be read, Fable stays, and the run says so.
- The user can force either model, which skips the check.
- When the Fable limit runs out during a review round or a council, the work
  is repeated on Opus without a question, also when the user forced Fable.
  The report says so. Today every model error is a question to the user.
- When the usage report shows that a limit of all Claude models ran out, or
  does not show which one it was, the run asks: Opus may not help there.
- The report names the model of each round and council that used Opus.
- The abstractions round of the final review follows the same rule. It has
  the same Fable reviewer and would fail in the same way.

Out of scope: the review loop of the final review, which uses the user's own
revmux configuration; the Codex members; the limits that all Claude models
share, where a change of model does not help.

## Capabilities

### New Capabilities
- `claude-model-choice`: how opsx-flow chooses between Fable and Opus for the Claude members it starts, from the usage limit that Claude Code reports.

### Modified Capabilities
- `spec-review`: a round can run from an Opus copy of the shipped tree, and a round that lost its reviewer to the Fable limit is repeated without a question.
- `abstractions-review`: the abstractions round of the final review can run from the same copy.

## Impact

- New script `plugins/opsx-flow/scripts/claude-model.sh`.
- `plugins/opsx-flow/scripts/council.sh`: the chair's launch line and the
  output of `start`.
- `plugins/opsx-flow/skills/opsx-flow/SKILL.md`: The prompt tree, Council,
  Keep going, Report.
- `tests/opsx-flow_test.sh` and `tests/fixtures/fake-council-tool.sh`.
- `README.md`, and the version in the plugin's `plugin.json`.
- The shipped profiles do not change.
