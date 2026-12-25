# Design

## Context

`claude_settings` in `council.sh` prints one JSON object with an allow list and a deny list. Claude Code matches a Bash rule as a glob; a rule that ends in ` *` also matches the bare command; a deny wins over every allow.

Checked with real `claude -p --permission-mode dontAsk` runs (Claude Code 2.1.358) in a scratch repository, with allow rules for `git merge-base` and `git rev-parse` in the user's list:

| Command | `Bash(git merge*)` denied (now) | `Bash(git merge *)` denied, helpers by name |
|---|---|---|
| `git merge-base HEAD HEAD~1` | refused | ran |
| `git rev-parse HEAD` | ran | ran |
| `git merge HEAD~1`, `git merge` | refused | refused |
| `git merge-file a b c` | refused | refused |
| `git merge-base …; git rev-parse …` | refused | ran |

Limits of these runs: no rule of the user allowed `git merge`, and `dontAsk` refuses a command that no rule allows, so the refused rows of the last column do not prove the new deny rules. Claude Code also runs read-only `git` forms in the start folder without a rule, so the `git rev-parse` row does not prove the allow rule. Task 3.2 closes both gaps.

Checked after the change (task 3.2), with the settings that `council.sh settings` prints:

| Settings | Place | Ran | Refused |
|---|---|---|---|
| no list of the user | a repository in an extra folder | `git merge-base HEAD HEAD~1`, `git rev-parse HEAD` | `git ls-files` (control) |
| the user's `Bash(git *)` | the start repository | | `git merge`, `git merge HEAD~1`, `git merge-file a b c`, `git merge-tree HEAD HEAD~1` |
| the user's `Bash(git *)` | a repository in an extra folder | `git ls-files` (control) | |

The last row shows that Claude Code judges each part of a joined line: the line runs only when every part may run.

## Goals / Non-Goals

**Goals:**

- The chair answers questions about commit relations without a rule of the user.
- Nothing that was refused and changes state becomes allowed.

**Non-Goals:**

- Other wide deny rules, for example `Bash(git branch*)` and `Bash(git tag*)`, which also refuse the listing forms. No council needed them.
- Any change to what Codex may run.
- Any change to `find` or `wc`: Claude Code runs them without a rule.

## Architecture decision

**Proceed.** The change edits two literal lists in one function, `claude_settings` in `plugins/opsx-flow/skills/opsx-flow/scripts/council.sh`, and one paragraph of `plugins/opsx-flow/skills/opsx-flow/council-rules.md`. The verdict helper and the command fixtures in `tests/opsx-flow_test.sh` and `tests/fixtures/council-commands-*.txt` already test such rules. No structure is in the way, so there is nothing to refactor or to remove first.

## Abstractions this change touches

- `claude_settings`, `plugins/opsx-flow/skills/opsx-flow/scripts/council.sh`: **use it**. Its rule lists get new entries; its inputs and its output format stay.
- `verdict` and `rule_matches`, `tests/opsx-flow_test.sh`, with the fixture files `tests/fixtures/council-commands-*.txt`: **use it**. New commands become new lines in the fixtures.

## Decisions

**D1. Deny the merge helpers by name.** `Bash(git merge *)` covers `git merge` with and without arguments. Each other command has its own rule: `mergetool`, `merge-file`, `merge-index`, `merge-octopus`, `merge-one-file`, `merge-ours`, `merge-recursive`, `merge-resolve`, `merge-subtree`, `merge-tree`. The list is what Git 2.54 ships. The rules have no space before the `*`, as their neighbours do. Alternative: narrow only `git merge` and rely on the missing allow rule for the helpers. Rejected: a user's `Bash(git *)` would then open them.

**D2. `merge-tree` stays denied.** It leaves refs and the worktree alone, but its default mode writes objects and can run a merge driver that the repository configures.

**D3. The allow rules live in `council.sh`, not in `council-allow.txt`.** The read-only `git` rules are already there, and the header of `council-allow.txt` says that the shipped list allows nothing.

**D4. The rule about joined commands asks for more than Claude Code needs.** A joined line of allowed commands runs, but the chair cannot know which part has no rule, and one refusal costs it every part. A pipe into a filter such as `head` or `wc` stays permitted.

## Risks / Trade-offs

- [A later Git adds a new `merge-*` command that writes] → It has no allow rule, so it is refused by default. Only a broad rule of the user would open it, and the README already warns about such rules.
- [`git merge-base` and `git rev-parse` now run in every added folder] → Both only read commits, refs and paths, and `safe.bareRepository=explicit` holds for them too.
