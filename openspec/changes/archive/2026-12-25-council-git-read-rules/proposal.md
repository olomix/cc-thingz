# Proposal

## Why

The council's chair cannot run `git merge-base`: the deny rule `Bash(git merge*)` in `council.sh` also matches it, and a deny wins over every allow rule. The rule line that a run's report suggests to the user therefore has no effect. The chair also lost reads because it joined several commands in one call, where one refused part refuses the whole line.

## What Changes

- `council.sh` denies `git merge` and each state-changing or program-running `git merge-*` command by name, and no longer denies `git merge-base`.
- `council.sh` ships allow rules for `git merge-base` and `git rev-parse`, so no user has to add them.
- `council-rules.md` tells the chair to run each command in its own call: no `;`, `&&` or `||`, and no `xargs`.
- `SKILL.md` tells the driver to compare a refused command with the deny list before its report suggests a rule line for it.
- `README.md` names the two new subcommands where it lists what the chair's git can run in an added folder.

## Capabilities

### New Capabilities

- `council-command-access`: which shell commands the council's chair may run without a rule of the user, which stay refused, how the members' rules tell the chair to call them, and what the report says about a refused one.

### Modified Capabilities

None.

## Impact

- `plugins/opsx-flow/skills/opsx-flow/scripts/council.sh`, `council-rules.md`, `SKILL.md`, `plugins/opsx-flow/.claude-plugin/plugin.json`
- `tests/opsx-flow_test.sh`, `tests/fixtures/council-commands-*.txt`
- `README.md`
- A council that already runs keeps its old settings; the next `start` uses the new ones.
