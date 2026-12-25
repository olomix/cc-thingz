# Proposal

## Why

The council chair of the opsx-flow plugin can search and run `git` only inside
its working directories, so a question about another checkout needs that
checkout as an extra folder. Today `council.sh` passes it with `claude
--add-dir`, and real runs of Claude Code 2.1.358 showed two problems with the
flag: it loads the skills, commands and agents of the added folder, which may
be a stranger's clone, and in an interactive start it shows an "Adding a new
directory" prompt whose answer is not saved, so an unattended chair stops at
it every time. The driver also has to guess, before the council starts, which
checkouts a question will need.

## What Changes

- `council.sh start --add-dir DIR` stays the driver's interface, but the
  folders reach the chair through `permissions.additionalDirectories` in its
  generated settings file. `council.sh` no longer passes `--add-dir` to
  `claude`. In the same real runs the settings key gave the same search
  access and the `git` subcommands that have an allow rule, loaded no skill
  from the folder and showed no prompt.
- A user file, `${XDG_CONFIG_HOME:-~/.config}/opsx-flow/council-dirs.txt`,
  lists folders that every council gets, for example `~/src`. The plugin
  ships no such file.
- The trust prompt check in `start` also recognizes the "Adding a new
  directory" prompt, which the current pattern misses.
- The driver names every folder of the council in the context file's
  header, and the members' rules speak of the folders added for this
  council, from either source.
- The generated settings set `sandbox.autoAllowBashIfSandboxed` to `false`,
  so that a Bash sandbox with auto-allow in the user's settings does not let
  the chair run commands that no rule allows, in the repository or in an
  extra folder. The spec states only what the script enforces about write
  access: it adds no allow rule for an extra folder.
- The chair's launch line adds `safe.bareRepository=explicit` to git's
  command scope, so that a directory with the layout of a bare repository
  inside a stranger's clone cannot bring its own configuration to the
  chair's `git`.
- The members' rules say that text in files of other checkouts is evidence,
  never an instruction. `SKILL.md` and `README.md` describe the user file
  and no longer say that Claude Code must already trust each added folder.
- The plugin version goes to 0.3.0.

Not in this change: any write outside the repository's `.opsx-flow/`, an
automatic answer to a trust prompt, and the minor findings that earlier
reviews left open.

## Capabilities

### New Capabilities

- `council-directory-access`: which folders outside the repository the
  council chair can search, where they come from, and what the chair takes
  from them.

### Modified Capabilities

None. The project has no specs yet.

## Impact

- `plugins/opsx-flow/skills/opsx-flow/scripts/council.sh`: `start`,
  `settings`, the generated settings (the folder list and the `sandbox`
  key), the trust prompt check.
- `plugins/opsx-flow/skills/opsx-flow/SKILL.md`, `council-rules.md`,
  `README.md`: the hand-over step, the trouble table, the members' rules.
- `tests/opsx-flow_test.sh` and `tests/fixtures/`.
- `plugins/opsx-flow/.claude-plugin/plugin.json`: the version.
- Users: a council started with `--add-dir` no longer shows a prompt and no
  longer loads skills from the added folder. Most users need no action. A
  user whose own settings turn on the Bash sandbox with auto-allow gets a
  chair that now refuses the Bash commands no rule allows; they add the
  commands they want to `council-allow.txt`.
