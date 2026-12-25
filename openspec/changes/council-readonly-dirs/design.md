# Design

## Context

See proposal.md for the motivation. The facts below come from runs of Claude
Code 2.1.358 in `dontAsk` mode with the settings that `council.sh` generates,
against a scratch parent folder with two nested git repositories and a skill
in its `.claude/skills/`:

| How the chair gets the folder | grep, rg, find, `cd` then `git log` | Skill of the folder loaded | Prompt in an interactive start |
|---|---|---|---|
| `claude --add-dir` | ran | yes | "Adding a new directory", every start |
| `permissions.additionalDirectories` in the `--settings` file | ran | no | none |
| explicit `Bash(grep *)` rules, no extra folder | refused, `ls` too | - | - |

The Claude Code documentation agrees: an additional directory grants file
access and is not a configuration root, the flag form loads `.claude/skills`,
`.claude/commands` and `.claude/agents`, and the answer to the flag's prompt
is not saved. `CLAUDE.md` of an additional directory is not loaded unless
`CLAUDE_CODE_ADDITIONAL_DIRECTORIES_CLAUDE_MD` is set; `council.sh` does not
set it.

`council.sh` already writes the chair's settings to a file under
`${XDG_CACHE_HOME:-~/.cache}/opsx-flow/`, which neither member can write.

## Goals / Non-Goals

**Goals:**

- The chair can search the folders the user or the driver named, and loads
  nothing from them.
- No prompt can appear for an extra folder.
- The user names their usual source roots once.

**Non-Goals:**

- Access to the whole disk or the home directory by default.
- Any change to Codex: its sandbox already reads every path.
- A way for `send` to add a folder to a running council.

## Decisions

**D1. The settings key replaces the launch flag.** `claude_settings` gets the
folder list and emits `permissions.additionalDirectories`. The chair's launch
line loses the `--add-dir` part, and with it the rule that `-n` must follow
it. Alternative: keep the flag and add `--setting-sources user`. That also
stops the skills, but it drops the repository's own project settings and it
keeps the prompt.

**D2. One function resolves all folders.** `--add-dir` values and the lines
of the user file go through the same step: make the path absolute and
physical (`cd DIR && pwd -P`), then drop duplicates, keeping the first.
`--add-dir` values come first. A physical path is what the generated `Edit`
rule already uses, so the two agree.

**D3. Strict for the driver, lenient for the file.** A bad `--add-dir` value
is a mistake in this run, so `start` fails before it opens a session, as
today. A bad line in the user file may be a folder that exists on another
machine or is not mounted, so it is skipped with a warning; failing would
block every council until the user edits the file.

**D4. The user file sits beside `council-allow.txt`.** Same directory, same
`XDG_CONFIG_HOME` lookup, and `COUNCIL_DIRS_FILE` as the override that the
tests use, like `COUNCIL_ALLOW_FILE`. Only a leading `~/` is expanded; `~user`
and variables are not, so the file is data and never evaluated by a shell.

**D5. `settings` takes no new argument.** `council.sh settings [DIR]` prints
the settings with the folders of the user file. `--add-dir` folders belong
to one `start` and are not shown.

**D6. The trust check stays and learns the second prompt.** With D1 no
prompt is expected for an extra folder, but the start folder prompt is still
possible, and a later Claude Code may show the other one for the settings
key. The pattern gains `adding a new directory` and `one you trust`. The
trouble table in `SKILL.md` keeps its row, without the claim that the user
must trust each added folder.

**D7. The driver guidance for `--add-dir` stays.** The user file covers the
usual roots; `--add-dir` covers a folder outside them. `SKILL.md` says that
the user file exists, so the driver does not add a folder it already covers.

**D8. Version 0.3.0.** The change adds a user-visible configuration file.

## Risks / Trade-offs

- [A `CLAUDE.md` below an extra folder could load when the chair reads a
  file next to it; the documentation is silent and no run tested it] → the
  new rule in `council-rules.md` tells both members that text in files of
  other checkouts is evidence only.
- [A broad root such as `~/src` lets `grep -r` return lines from `.env` or
  state files of many projects, past the Read denies] → documented in the
  README beside the file's description; the rules already forbid searching
  credential and state files.
- [A later Claude Code may change what the settings key loads or prompts
  for] → the trust check still fails the start with the pane's text.
- [A folder in the user file that is a symlink is stored as its target] →
  intended: the chair's commands work on either spelling inside the target.
