# Tasks

`P` is `plugins/opsx-flow`. "The suites" are `tests/opsx-flow_test.sh` and
`tests/architecture-index_test.sh`.

## 1. The plugin-root layout for opsx-flow (the refactor that comes first)

- [ ] 1.1 Move with `git mv`: `P/skills/opsx-flow/scripts/council.sh` to `P/scripts/council.sh`, `P/skills/opsx-flow/council-rules.md` and `council-allow.txt` to `P/`, and `P/skills/opsx-flow/revmux` to `P/revmux`. In `council.sh` rename `skill_dir` to `plugin_dir` and change nothing else. Verify: `shellcheck P/scripts/council.sh` is clean, and `git diff -M --stat` shows the four moves as renames.
- [ ] 1.2 In `P/skills/opsx-flow/SKILL.md`, write every path into the plugin through `${CLAUDE_PLUGIN_ROOT}`: the prompt tree (`${CLAUDE_PLUGIN_ROOT}/revmux`), `council.sh` (`${CLAUDE_PLUGIN_ROOT}/scripts/council.sh`), and the two council files in place of "beside this file". Verify: `grep -c 'CLAUDE_SKILL_DIR' P/skills/opsx-flow/SKILL.md` prints 0 and `grep -c 'beside this file'` prints 0.
- [ ] 1.3 In `tests/opsx-flow_test.sh`, build `COUNCIL`, `TREE` and the paths of `council-rules.md` and `council-allow.txt` from `PLUGIN_DIR`; change the check "skill reaches the script through CLAUDE_SKILL_DIR" to `${CLAUDE_PLUGIN_ROOT}/scripts/council.sh`, the tree check to `${CLAUDE_PLUGIN_ROOT}/revmux`, and add a check that the skill text holds no `${CLAUDE_SKILL_DIR}`. Update `tests/opsx-bench.sh` (`TREE`). Verify: the suite passes with at least as many assertions as before, and `tests/opsx-bench.sh setup spec <dir>` still works.
- [ ] 1.4 In `CLAUDE.md`, "Plugin layout and paths", extend the second case to "an agent, a hook, or a second skill that uses the same scripts", and add `opsx-flow` as the example for the last. Verify: the section names `opsx-flow` under the second case, and names it under no other.
- [ ] 1.5 Update every other reference to the old paths: `README.md` (the three `skills/opsx-flow/…` paths and the Development commands), the comment at the top of `council-allow.txt` if it names its own path, and the main spec text only through the delta of this change. Verify: `git grep -n 'skills/opsx-flow/\(scripts\|revmux\|council\)' -- . ':!openspec/changes/archive'` prints nothing outside this change's own artifacts.

## 2. The skill moves into the plugin

- [ ] 2.1 Move with `git mv`: `plugins/architecture-index/skills/architecture-index/SKILL.md` to `P/skills/architecture-index/SKILL.md`, its `scripts/architecture-index.sh` to `P/scripts/`, and its `assets/` to `P/assets/`. In the script rename `SKILL_DIR` to `PLUGIN_DIR` and change nothing else. Remove `plugins/architecture-index/` and its entry in `.claude-plugin/marketplace.json`. Verify: `shellcheck P/scripts/architecture-index.sh` is clean, `P/scripts/architecture-index.sh header` prints the header, and `ls plugins/architecture-index` fails.
- [ ] 2.2 In `P/skills/architecture-index/SKILL.md`, name the script as `${CLAUDE_PLUGIN_ROOT}/scripts/architecture-index.sh`. Verify: `grep -c 'CLAUDE_SKILL_DIR'` prints 0.
- [ ] 2.3 In `tests/architecture-index_test.sh`: `PLUGIN_DIR` is `plugins/opsx-flow`, the script and the assets come from it, and `SKILL_DIR` is `P/skills/architecture-index`; the manifest test checks that the marketplace lists no plugin `architecture-index`, that `plugins/architecture-index` does not exist, that the opsx-flow plugin holds both skills, and that only one file named `architecture-index.sh` exists under `plugins/`; the path check is for `${CLAUDE_PLUGIN_ROOT}` and for no `${CLAUDE_SKILL_DIR}`. Verify: the suite passes, and fails when a second copy of the script is put under `plugins/`.
- [ ] 2.4 In `P/.claude-plugin/plugin.json` and in the marketplace entry of opsx-flow, name the index skill in the description. Verify: both descriptions name the architecture index, and `test_manifests` of both suites passes.
- [ ] 2.5 In `README.md`: say six plugins; make "architecture-index" a subsection of the opsx-flow section with its text, the new script path and no install command of its own; in the opsx-flow install text add the line for whoever installed the separate plugin (`/plugin uninstall architecture-index@olomix-cc-thingz`); update the Development commands. Verify: `grep -n 'plugin install architecture-index' README.md` prints nothing, and the documented test commands run as written.

## 3. The driver uses the script

- [ ] 3.1 Confirm that `${CLAUDE_PLUGIN_ROOT}` is replaced in a loaded skill text of this plugin: after `/reload-plugins`, or in the text of a skill that already uses it (`fsnotes`), the path is absolute. If it is not replaced in skill texts, stop and ask the user. Verify: the absolute path is seen in a loaded skill text, and the observation is written into the commit message of this group.
- [ ] 3.2 In `P/skills/opsx-flow/SKILL.md`, rewrite the paragraph "The architecture index" of "The brief" as design D3: the `entries` command with `-C <repository root>`, status 0 (match the printed locations with the touched paths, whose sources stay as they are), status 2 (no index: the file is absent or has no `## Index` section; add nothing, create nothing, the Report says so once; not a trouble), any other status (run by search, name the failure in the Report, do not read the file by hand). Remove "Read the index yourself". In step 1, decide the index task with the same command. Verify: suite checks find the command, the three status rules and the absence of "Read the index yourself", in "The brief" and in step 1.
- [ ] 3.3 Add a suite check that runs `P/scripts/architecture-index.sh -C <temp project> entries` for the three cases the skill text names: an index (status 0 and the `name<TAB>path` lines), no file (status 2), a document without the section (status 2). Verify: the suite passes.

## 4. Integration

- [ ] 4.1 Set `version` to `0.6.0` in `P/.claude-plugin/plugin.json`. Verify: `jq -r .version` prints `0.6.0`.
- [ ] 4.2 Run both suites, `shellcheck` on every moved or changed `.sh` file, and `git grep -n 'plugins/architecture-index' -- . ':!openspec/changes/archive'`. Verify: the suites and the linter are clean, and the grep prints nothing outside this change's own artifacts.
