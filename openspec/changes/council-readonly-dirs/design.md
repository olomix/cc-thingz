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

Results of plain `git` 2.54.0 (Apple Git-157) in scratch folders, run by
the council's Codex member for question Q2 (no `claude` run):

- In a bare-layout directory with `core.bare=false`, `core.worktree` and
  `core.fsmonitor` in its `config`, `git status` ran the fsmonitor program.
  With the pair `safe.bareRepository=explicit` in the command scope,
  `git status` and `git log` failed with "cannot use bare repository ...
  (safe.bareRepository is 'explicit')" and ran nothing.
- With the pair, an ordinary checkout, a linked worktree of a bare
  repository, a repository with a submodule and the submodule itself still
  answered `git status` and `git log`.
- With four pairs (`safe.bareRepository`, `core.fsmonitor`,
  `core.hooksPath`, an empty `diff.external`), a repository's own `filter`
  and `textconv` drivers still ran their programs, and `git diff` failed.
- The appended form kept inherited pairs for a count that was unset, empty,
  0, 1 and 2, in `/bin/sh`, `/bin/bash` 3.2.57 and `zsh` 5.9; a fixed
  `GIT_CONFIG_COUNT=1` dropped them. Without the guard, a count of `abc` or
  `00` left git with the old pairs only.
- `env claude` skipped a shell function named `claude`; the `export` form
  kept it.

Results of the real-run checks of tasks 6.2 and 6.3 with the implemented
`council.sh` (Claude Code 2.1.358, `dontAsk`, scratch folders; the extra
folder was listed in a scratch folder file by a symbolic link to it, so the
settings held only its target):

- `grep` through the link path and `find` in the extra folder ran. In the
  nested repository `git log` ran and `git ls-files` was refused.
- With the `export` text of the launch line before `claude`, `git log` in
  a bare clone below the nested repository gave git's own error, "cannot
  use bare repository ... (safe.bareRepository is 'explicit')", so the pair
  reaches the chair's git. `git log` in the ordinary nested repository
  still ran.
- After a read of a file beside the nested skill and the nested
  `CLAUDE.md`: no skill, command or agent of the extra folder was offered,
  the nested skill was not offered, and the marker word of the nested
  `CLAUDE.md` was not in the session's instructions.
- Sandbox pin, with `sandbox.enabled`, `autoAllowBashIfSandboxed: true` and
  `allowUnsandboxedCommands: false` in the scratch repository's
  `.claude/settings.local.json`. Control run without the `sandbox` key: a
  `touch` in the extra folder, which no rule allows, ran and wrote the
  marker. Pinned run: the same call was denied for permission and no
  marker existed. Sandbox-still-on run: a script allowed by an exact rule
  ran and failed with "Operation not permitted" on its write outside the
  repository, the extra folder and the temp folders. So the pin merges
  with the user's `sandbox` object and does not replace it.
- An interactive start in a folder Claude Code trusts, with the untrusted
  extra folder in the settings, showed no trust prompt, and a search in
  the extra folder ran.

No fall-back of task 6.2 applies.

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

**D10. The chair's git refuses a bare repository that it finds by itself.**
git(1), SECURITY: a `.git` directory from an untrusted source is unsafe for
every git command, while a plain clone is safe to inspect, because a clone
copies no configuration and no hooks. The one exception a plain clone can
carry is a directory with the layout of a bare repository, which brings its
own `config`. `safe.bareRepository=explicit` is honoured only in protected
configuration, which includes the command scope, so one pair closes that
class and the repository cannot turn it off. The chair's launch line
therefore runs, between `cd <DIR> &&` and the `claude` part, one guarded
`export` that appends the pair after the pairs the pane's environment
already holds: a fixed `GIT_CONFIG_COUNT=1` would drop inherited pairs, the
settings file's `env` object would too, and `env ... claude` would skip a
shell alias or function named `claude`, which the line honours today. The
guard stops the launch, with a line that names `GIT_CONFIG_COUNT`, when the
inherited count is not empty and not a plain decimal number: with a count
such as `abc` or `00` git would use the old pairs only. No other key is
set: with `core.fsmonitor=false`, `core.hooksPath=/dev/null` and an empty
`diff.external` as well, a repository whose own configuration defines
`filter.<name>.clean` and `diff.<name>.textconv`, selected by
`.gitattributes`, still ran those programs on `git status`, `git diff`,
`git show` and `git log -p`; a driver has a free name, so no fixed list
closes the class, and the empty `diff.external` broke `git diff`.
Alternatives not taken: document only (leaves the one path through a plain
clone open); a rule for the chair not to run `git`, or not `git status` and
`git diff`, in added folders (an instruction is no limit, `git log` and
`git describe` in other checkouts are a purpose of the change, and
`git log -p` and `git show` run a configured program too). Decided by the
council, question Q2. Fall-back: if the real run of task 6.2 shows that
`git log` in a bare repository runs in the chair's `claude`, or the shell
tests cannot pass in `bash` 3.2 and `zsh`, the pair, its requirement and
its tests are removed and the risk stays documented.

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
  (`core.fsmonitor` on `git status`, `diff.external` on `git diff`, a
  `filter` or `textconv` driver). A plain clone does not carry such
  configuration. A clone that holds a directory with the layout of a bare
  repository is closed by D10 (a git that does not know the key ignores
  it). An unpacked archive or a copied folder with its own `.git` stays
  open, and no fixed list of keys closes it] → the README tells the user to
  list only roots whose repositories they would run `git status` in.
- [The chair cannot run `git` inside the user's own bare repositories below
  a root; a linked worktree of one works] → documented in the README.
- [The launch line now needs `bash` or `zsh` in the chair's pane] →
  documented in the README.
