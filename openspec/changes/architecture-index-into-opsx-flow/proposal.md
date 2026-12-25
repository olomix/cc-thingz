# Proposal

## Why

The `architecture-index` skill ships as its own plugin. The index it
maintains has one real reader, the reviews of opsx-flow: opsx-flow works
worse without an index, and the index is of little use without opsx-flow,
because other agents can ignore the file. Two plugins also mean two
installs and two versions, and the new plugin was in fact not installed
after it shipped. And because the two are separate, the opsx-flow driver
reads `docs/architecture.md` by itself, beside a script that already
parses that file with tests.

## What Changes

- The skill `architecture-index` moves into the `opsx-flow` plugin and runs
  as `/opsx-flow:architecture-index`. **BREAKING**: the plugin
  `architecture-index` and its marketplace entry are removed. Whoever
  installed it uninstalls it; the skill comes with opsx-flow.
- The plugin gets the layout that the repository's rules give a plugin
  whose parts share scripts: every script at the plugin root
  (`plugins/opsx-flow/scripts/`: `council.sh` and `architecture-index.sh`),
  and both skills name every path through `${CLAUDE_PLUGIN_ROOT}`. The
  revmux prompt tree, the council rules and allow list, and the index
  assets move to the plugin root with them.
- The opsx-flow driver reads the entries of the index with
  `architecture-index.sh entries`, in place of reading the file by itself.
  The script's status for "no index" (no file, or a file with no `## Index`
  section) means that the project has none: the review runs by search, as
  today, and that status is never an error or a stop.
- `CLAUDE.md` names a second skill that shares scripts as a reason for the
  plugin-root layout, with `opsx-flow` as its example.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `architecture-index`: the skill and its script are part of the opsx-flow
  plugin, and no separate plugin exists.
- `abstractions-review`: the driver takes the entries of the index from
  the shipped script, and treats its "no index" status as a project
  without an index; a failed lookup is not a missing index (two added
  requirements).
- `spec-review`: the revmux prompt tree is in the plugin's folder, not in
  the skill's folder.

## Impact

- Moves, with `git mv`: `plugins/opsx-flow/skills/opsx-flow/scripts/council.sh`,
  `council-rules.md`, `council-allow.txt` and `revmux/` to
  `plugins/opsx-flow/`; `plugins/architecture-index/skills/architecture-index/`
  to `plugins/opsx-flow/skills/architecture-index/` (the skill text),
  `plugins/opsx-flow/scripts/` (the script) and `plugins/opsx-flow/assets/`.
- Removed: `plugins/architecture-index/`, its entry in
  `.claude-plugin/marketplace.json`.
- `plugins/opsx-flow/skills/opsx-flow/SKILL.md` and
  `plugins/opsx-flow/skills/architecture-index/SKILL.md`: every path through
  `${CLAUDE_PLUGIN_ROOT}`; "The architecture index" and step 1 use the
  script.
- `tests/opsx-flow_test.sh`, `tests/architecture-index_test.sh`: paths and
  manifest checks. `README.md`: paths, the plugin list, the
  architecture-index section. `CLAUDE.md`: the layout rule.
  `plugins/opsx-flow/.claude-plugin/plugin.json`: description and version
  0.6.0.
- No behavior of `council.sh` or of `architecture-index.sh` changes.
