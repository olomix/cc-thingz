# Design

## Context

See proposal.md for the motivation.

What is there today:

- `plugins/opsx-flow/` holds one skill. Everything the skill uses is inside
  the skill folder `skills/opsx-flow/`: `scripts/council.sh`,
  `council-rules.md`, `council-allow.txt` and the revmux prompt tree
  `revmux/`. `SKILL.md` names them through `${CLAUDE_SKILL_DIR}` and as
  "beside this file". `council.sh` finds the two council files in the
  parent folder of its own folder (`skill_dir=$(dirname "$here")`).
- `plugins/architecture-index/` holds one skill with the same layout:
  `skills/architecture-index/scripts/architecture-index.sh` and
  `assets/header.md`, `assets/pointer.md`. The script finds the assets in
  the parent folder of its own folder (`SKILL_DIR`).
- CLAUDE.md, "Plugin layout and paths", has two cases. A plugin with a
  skill and nothing else keeps its files in the skill folder and uses
  `${CLAUDE_SKILL_DIR}`. A plugin that also ships an agent or a hook keeps
  its scripts at the plugin root and uses `${CLAUDE_PLUGIN_ROOT}`
  everywhere (`plugins/fsnotes/` is an example). It says: use one variable
  per plugin, and never write a `${CLAUDE_SKILL_DIR}/../..` path.
- In `SKILL.md` of opsx-flow, "The brief", paragraph "The architecture
  index", tells the driver to read the index itself and to match the
  `Location` paths with the paths the change touches. Step 1 tests for an
  index in words.
- `architecture-index.sh [-C DIR] entries` prints one line per entry and
  path, `name<TAB>path`, and exits 2 when `docs/architecture.md` does not
  exist or has no `## Index` section.
- `tests/opsx-flow_test.sh` and `tests/architecture-index_test.sh` build
  their paths from `SKILL_DIR`.

## Architecture decision

**Refactor first.** Before the second skill joins, the opsx-flow plugin
takes the plugin-root layout. It is the first task group.

- A script that two skills of one plugin use cannot stay in one skill's
  folder without a `${CLAUDE_SKILL_DIR}/..` path in the other, which
  CLAUDE.md forbids. The existing second case of CLAUDE.md is the layout
  for parts of a plugin that share scripts (`plugins/fsnotes/scripts/`).
- "One variable per plugin" then means that the opsx-flow skill gives up
  `${CLAUDE_SKILL_DIR}` for all its paths, not only for the new script. So
  `council.sh`, the council files and the prompt tree move too. The user
  chose this over a sibling path and over a mixed layout (brief, Q3).
- Both scripts find their data files in the parent of their own folder
  (`plugins/opsx-flow/skills/opsx-flow/scripts/council.sh` line 23,
  `architecture-index.sh` `SKILL_DIR`). When the scripts and their data
  files move together to the plugin root, that rule holds with no change of
  logic.

## Abstractions this change touches

| Abstraction | Location | Class |
|---|---|---|
| The plugin layout rule | `CLAUDE.md`, "Plugin layout and paths" | extend it: the second case names a second skill that shares scripts, beside an agent or a hook |
| The index parser | `plugins/architecture-index/skills/architecture-index/scripts/architecture-index.sh`, `entries` | use it: the driver calls it |
| The driver's own reading of the index | `plugins/opsx-flow/skills/opsx-flow/SKILL.md`, "The architecture index" | narrow it: the sentence "Read the index yourself" and the test in words are removed, since the script takes that part |
| The council script's lookup of its files | `council.sh`, `skill_dir` | use it: same rule, the folder is now the plugin root; the variable is renamed for what it holds |
| The suites' path variables and helpers | `tests/opsx-flow_test.sh`, `tests/architecture-index_test.sh` | use it; `test_check` of the second suite is extended by two assertions, not copied |
| The shared preparation of the prompt tree | `plugins/opsx-flow/skills/opsx-flow/SKILL.md`, "The prompt tree" | use it: only the path of the tree changes; its checks and flags stay |
| The benchmark runner | `tests/opsx-bench.sh`, `run` and `TREE` | use it: only the path of the tree changes |
| The marketplace list | `.claude-plugin/marketplace.json` | narrow it: one entry is removed |

## Goals / Non-Goals

**Goals:**

- One plugin, two skills, one copy of each script.
- Every path in both skill texts through `${CLAUDE_PLUGIN_ROOT}`.
- The driver and the skill read the index with the same code.
- A project without `docs/architecture.md` runs exactly as today.

**Non-Goals:**

- A change of what `council.sh` or `architecture-index.sh` does.
- A new command of the script for the driver. `entries` is enough.
- An index for this repository.
- A migration for people who installed the separate plugin beyond a line
  in the README: it shipped a day ago and this repository's owner did not
  install it.

## Decisions

### D1. The layout

```
plugins/opsx-flow/.claude-plugin/plugin.json
plugins/opsx-flow/scripts/council.sh
plugins/opsx-flow/scripts/architecture-index.sh
plugins/opsx-flow/council-rules.md
plugins/opsx-flow/council-allow.txt
plugins/opsx-flow/revmux/prompts/profiles/…, revmux/lenses/…
plugins/opsx-flow/assets/header.md, assets/pointer.md
plugins/opsx-flow/skills/opsx-flow/SKILL.md
plugins/opsx-flow/skills/architecture-index/SKILL.md
```

Every file moves with `git mv`, so that history follows it.

The council files and the index assets sit where their scripts already
look: in the parent of `scripts/`. In `council.sh` the variable
`skill_dir` becomes `plugin_dir`; in `architecture-index.sh` `SKILL_DIR`
becomes `PLUGIN_DIR`. A name must say what the value is.

Alternatives:

- *The data files stay in the skill folders, the scripts look there.* Both
  scripts would then know the name of a skill folder. Rejected.
- *A sibling path from one skill to the other.* Forbidden by CLAUDE.md;
  the user decided against a new exception. Rejected.

### D2. The paths in the skill texts

In `skills/opsx-flow/SKILL.md`: `${CLAUDE_PLUGIN_ROOT}/revmux` for the
prompt tree, `${CLAUDE_PLUGIN_ROOT}/scripts/council.sh`,
`${CLAUDE_PLUGIN_ROOT}/council-rules.md` and
`${CLAUDE_PLUGIN_ROOT}/council-allow.txt` in place of "beside this file",
and `${CLAUDE_PLUGIN_ROOT}/scripts/architecture-index.sh`. In
`skills/architecture-index/SKILL.md`: the same script path. No
`${CLAUDE_SKILL_DIR}` is left in either file.

"The prompt tree" says today that the tree is inside the checkout when
`git rev-parse --show-toplevel` contains `<tree>`. That test is on the
resolved path and does not change.

### D3. The driver uses `entries`

"The architecture index" in `SKILL.md` becomes:

1. Run `${CLAUDE_PLUGIN_ROOT}/scripts/architecture-index.sh -C <repository root> entries`.
2. Status 0: the project has an index. Each printed line is an entry's
   name and, after a tab, one of its `Location` paths. An entry with no
   usable location prints its name with an empty path: such a line matches
   nothing. Match the other paths with the paths the change touches by
   today's rule, which stays as it is: a location matches when it
   contains, or is contained in, a touched path (the
   rule for those paths stays: `git diff --no-renames --name-only` for an
   abstractions round, the paths the artifacts name for a spec review
   round) and put the file and the matching entries' names into the scope.
   The file is named also when no entry matches.
3. Status 2: the project has no index. The file can be absent, or it can
   be a document with no `## Index` section. Add nothing, create nothing,
   and say so once in the Report, as today. This is the ordinary case of
   most projects and not a trouble.
4. Any other status: the script could not run, so the driver does not
   know whether the project has an index. Do not read the file by hand in
   its place. The scope names no entries, the round runs by search, and the
   Report names the failure; it does not say "no index". This case takes
   precedence over the older rules of the main spec for a project with an
   index and for a project without one: they hold when the lookup worked.

Step 1 uses the same command to decide whether to ask for an index task:
status 0, ask for it under the existing condition; status 2, do not; any
other status, do not, and name the failure in the Report.

Two sentences of today's paragraph stay as they are, outside these
branches, with their suite checks: the scope of a spec review round names
the section "Abstractions this change touches" of `design.md`, also
without an index; and the driver never creates the file and never adds the
section to a document that has none. The sentence "Read the index
yourself" is removed. In `tests/opsx-flow_test.sh`, two assertions encode
the definition in words and give way to checks of the command, the meaning
of each status and the empty-path rule: "step 1 asks for an index task
only with an index" and "an index is a section". The assertions "the index
is never created" and "the scope of a plan names the design's list" stay
unchanged, and one new assertion pins the two-way containment rule.

Alternative: *a new command that takes the changed paths and prints the
matching entries.* It would move the match into the script, with tests.
The match is a prefix comparison of a few paths, the plan case takes its
paths from prose, and the user asked for the existing command. Not now.

### D4. The manifests, the suites and the documents

- `plugins/architecture-index/` is removed, and its entry in
  `.claude-plugin/marketplace.json`. The description of the opsx-flow
  plugin, in its `plugin.json` and in the marketplace, names the index
  skill. Version 0.6.0.
- `tests/opsx-flow_test.sh`: `COUNCIL`, `TREE` and the paths of the council
  files come from `PLUGIN_DIR`; `SKILL_DIR` stays for `SKILL.md`. The check
  "skill reaches the script through CLAUDE_SKILL_DIR" becomes a check for
  `${CLAUDE_PLUGIN_ROOT}`, with one more that no `${CLAUDE_SKILL_DIR}` is
  left in either skill text.
- `tests/architecture-index_test.sh`: the plugin is `plugins/opsx-flow`; the
  manifest test checks that the marketplace lists no `architecture-index`
  plugin and that the folder `plugins/architecture-index` is gone.
- `README.md`: six plugins; the section "architecture-index" becomes a part
  of the opsx-flow section; the paths; one install command; a line for who
  installed the separate plugin.
- `CLAUDE.md`: the second case reads "the plugin also ships an agent, a
  hook, or a second skill that uses the same scripts", with `opsx-flow` as
  the example for the last.

## Risks / Trade-offs

- [`${CLAUDE_PLUGIN_ROOT}` is not replaced in a skill text as
  `${CLAUDE_SKILL_DIR}` is] → `plugins/fsnotes/skills/fsnotes/SKILL.md`
  uses it today. Task 1.1 checks it in a loaded skill of this session
  before any file moves.
- [A moved file breaks a reference that no test reads] → task 1.6 greps
  the repository for every old path.
- [A run of opsx-flow in progress in another session reads files that
  move] → the plugin loads in place; the owner starts this change when no
  other run is active.
- [The run that applies this change is itself an opsx-flow run, loaded
  from this checkout] → its loaded skill text holds the old absolute paths
  of `council.sh` and of the prompt tree. After the commit of task group 1
  those paths are gone: a council command would fail with "No such file",
  and the abstractions round would name a folder that does not exist. From
  that commit on, the driving session uses `P/scripts/council.sh` and
  `P/revmux` as `<tree>` (task 1.7). Before its abstractions round it does
  "The prompt tree" again for the new path. The comparison with the base
  then reports a change, because the base has no file at the new path, and
  the base cannot be offered as a tree: by the rule of that section the
  user is asked whether to review with the branch's tree or to stop. The
  tree's content is equal to the base's at the old path; the question says
  so, with the `git diff` of the two paths as its evidence.

## Migration Plan

One commit per task group, on a branch. After the merge, a session needs
`/reload-plugins`. Whoever installed the separate plugin runs
`/plugin uninstall architecture-index@olomix-cc-thingz`. Rollback is a
revert.
