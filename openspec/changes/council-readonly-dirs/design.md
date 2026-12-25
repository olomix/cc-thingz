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

Two more results from the same setup, with the folder given through the
settings key:

- In an added repository that Claude Code does not trust, only the `git`
  subcommands with an allow rule ran (`git log`, `git status`); `git
  ls-files` and `git rev-parse` were refused, while `git ls-files` ran in
  the repository itself. The documentation says the same: after a `cd` into
  another repository such forms can prompt, and the settings key does not
  stop that prompt. The other forms need a rule in `council-allow.txt` or
  trust of that folder.
- `grep`, `find` and `ls` on a path spelled through a symbolic link to the
  added folder ran, with only the link's target in the settings.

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
rule already uses, so the two agree. `council.sh` must run under the Bash
3.2 of macOS with `set -u`: the list travels as newline-separated text and
is split in `jq`, as the allow list is today. No array expansion of a
possibly empty array, no `declare -A`, no `mapfile`. The file is read so
that a last line without a newline is kept.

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
key. The pattern gains the dialog's own question, `is this a directory you
created` and `one you trust?` with its question mark; the heading "Adding a
new directory" alone is ordinary task language and must not match, and
neither must Claude Code's git refusal text, which ends in "or to one you
trusted." The trouble table in `SKILL.md`
keeps its row, without the claim that the user must trust each added
folder; for a folder that only the user's file supplies, the row tells the
driver to ask the user this batch's questions and to name the folder.

**D7. The driver guidance for `--add-dir` stays unconditional.** The driver
passes `--add-dir` for every checkout a question names, whether or not the
user's file covers it: duplicates are dropped (D2), a nested folder is
harmless, and a driver that guesses coverage wrongly loses the council's
context to a restart. The driver reads the user's folders with
`council.sh settings` once, before `start`, records the council's whole
folder list in the brief beside the session ids, and writes that recorded
list into the context file's header of every batch for that session, so
the chair knows where it can search. A session's folders are fixed at
`start`: a change of `council-dirs.txt` during a run applies from the next
`start`, and the driver does not restart a council only because the file
changed.
`council-rules.md` speaks of "the folders added for this council", from
either source. `SKILL.md` forbids the driver to edit `council-dirs.txt`,
as it does for `council-allow.txt`: the list is the user's.

**D8. Version 0.3.0.** The change adds a user-visible configuration file.

**D9. The spec states what the script enforces, and the settings pin
sandbox auto-allow off.** The extra folders are working directories of the
chair. Two documented Claude Code behaviours let the user's own settings
give write access there: (a) an `Edit(*)`, `Write(*)` or `NotebookEdit(*)`
allow rule and a relative `Edit(path)` rule hold in the working directories
(a bare `Edit` holds everywhere, with or without the folders); (b) with
`sandbox.enabled` and `autoAllowBashIfSandboxed: true` (the default before
Claude Code 2.1.324) sandboxed Bash runs with no rule and can write to
`permissions.additionalDirectories`. Path (b) is closed by the pin
`"sandbox": {"autoAllowBashIfSandboxed": false}` in the generated settings,
because command line settings outrank user and project settings; managed
settings outrank the command line, so a managed `true` stays. Path (a)
stays open and is documented, as the README already does for a bare `Edit`.
Alternatives not taken: an `Edit` deny rule for each folder (a root that
holds the repository would also deny `.opsx-flow/`); a fingerprint of each
extra folder in `wait` (slow on a broad root, blind outside git
repositories, and only after the fact); a `PreToolUse` hook (new machinery,
outside this change). Decided by the council, question Q1.

## Risks / Trade-offs

- [A `CLAUDE.md` or a nested skill below an extra folder could load when
  the chair reads a file next to it, and a `CLAUDE.md` in a parent of the
  repository loads through Claude Code's normal ancestor lookup whatever
  the folder list says] → the README states what was verified (the settings
  key loads no skill of the folder itself) and does not promise that
  nothing can load; the new rule in `council-rules.md` tells both members
  that text in files of other checkouts is evidence only; task 6.2 checks
  the nested case with a real run, for a skill and for a `CLAUDE.md`.
- [A broad root such as `~/src` lets `grep -r` return lines from `.env` or
  state files of many projects, past the Read denies] → documented in the
  README beside the file's description; the rules already forbid searching
  credential and state files.
- [A later Claude Code may change what the settings key loads or prompts
  for] → the trust check still fails the start with the pane's text.
- [A folder in the user file that is a symlink is stored as its target] →
  intended: a run showed that the chair's searches work on the link's
  spelling too (see Context); task 6.2 repeats the check with the new code.
- [The documents do not say if a `sandbox` object in the `--settings` file
  merges with the user's `sandbox` object or replaces it] → the real-run
  check of task 6.2, with a fall-back that removes the pin.
- [`wait` watches the repository only, so a write in an extra folder is not
  detected] → documented in the README.
- [The six `git` subcommands with an allow rule run in every repository
  below a listed folder without Claude Code's trust check, and git can run
  a program that such a repository's own configuration names
  (`core.fsmonitor` on `git status`, `diff.external` on `git diff`). A
  plain clone does not carry such configuration; an unpacked archive with
  its own `.git`, or a clone that holds an embedded bare repository, can]
  → the README tells the user to list only roots whose repositories they
  would run `git status` in.
