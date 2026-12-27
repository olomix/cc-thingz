# olomix-cc-thingz

A personal [Claude Code](https://docs.claude.com/en/docs/claude-code) plugin
marketplace. It currently ships six plugins, **fsnotes**, **gh-lookup**,
**dotfiles**, **html-popup**, **session-park**, and **opsx-flow**.

## fsnotes

Lets Claude search, create, edit, and delete notes managed by the
[FSNotes](https://fsnot.es) macOS/iOS app through natural requests — "find my
note about X", "make a note", "add to my X note", "delete that note".

FSNotes keeps each note as a plain Markdown file in iCloud, with a few
conventions Claude would otherwise have to guess. This plugin teaches it the
layout so it operates on the store reliably:

- Notes are `.markdown` files (not `.md`).
- The first line is a `# Title` heading; the filename usually matches.
- Subfolders are **notebooks**. Notebook names are discovered at runtime —
  none are hardcoded.
- Tags are inline `#hashtags` in the body; there is no YAML frontmatter.
- `Trash/` (deleted notes) and `files/` (attachments) are reserved and are
  excluded from searches.

The actual logic lives in small, deterministic shell scripts under
`plugins/fsnotes/scripts/`, so it can be unit-tested:

- `fsnotes-search.sh <mode> <query> [notebook]` — search by `text`, `title`, or
  `tag`, with an optional `[notebook]` scoping any mode to one subfolder.
  `folder` is a body search scoped to a notebook and instead takes its
  arguments as `fsnotes-search.sh folder <notebook> <query>`.
- `fsnotes-newpath.sh <title> [notebook]` — print a safe, collision-free path
  for a new note (never overwrites).
- `fsnotes-trash.sh <note-path>` — move a note into `Trash/` (never
  hard-deletes).
- `fsnotes-link.sh [--osc8] <route> <args…>` — build a clickable `fsnotes://`
  deep link into the FSNotes app (routes: `find`, `open`, `tag`, `new`).
  Default output is a markdown link; `--osc8` emits OSC 8 escapes for
  terminals that hyperlink arbitrary schemes.
- `fsnotes-lib.sh` — shared helpers, sourced by the others.

A `fsnotes-search` subagent and the `fsnotes` skill wire these together so
Claude picks the right operation and returns compact results. When Claude
mentions a note in a reply, it emits a `fsnotes://` deep link so you can jump
straight to it in the FSNotes app.

### Install

```
/plugin marketplace add olomix/cc-thingz
/plugin install fsnotes
```

### Recommended: ripgrep

Search uses [ripgrep](https://github.com/BurntSushi/ripgrep) (`rg`) when
available and falls back to `grep -r` otherwise, emitting a one-time hint to
install it. For best performance:

```
brew install ripgrep
```

### Notes directory resolution

The scripts locate the FSNotes store in this order:

1. `$FSNOTES_DIR`, if set and existing.
2. The iCloud primary path
   `~/Library/Mobile Documents/iCloud~co~fluder~fsnotes/Documents`.
3. A glob of `~/Library/Mobile Documents/*fsnotes*/Documents` (used only when
   it resolves to exactly one match).

The `FSNOTES_DIR` override exists so the test suite can target a temporary
fixture directory; in normal use it is unset and the iCloud path applies.

## gh-lookup

Lets Claude look up exact `gh` CLI command and flag syntax — and *discover*
whether a `gh` command exists for a given task — from the **locally installed**
reference, instead of guessing flags from memory (which drift between gh
versions). It is an anti-hallucination guardrail: when Claude needs precise gh
syntax or suspects a command might exist, it consults the installed manual
rather than inventing flags.

The logic lives in a small, deterministic shell script under
`plugins/gh-lookup/scripts/`, so it can be unit-tested:

- `gh-lookup.sh discover <keywords...>` — keyword search across all command
  names and one-line descriptions in `gh reference`, returning compact hits
  like `gh pr merge — Merge a pull request`. Answers "is there a gh command
  for X?" Matching is case-insensitive and requires all keywords; exit 1
  means no matches.
- `gh-lookup.sh show <command words...>` — authoritative per-command detail
  via `gh <command> --help` (exact usage and flags for the installed version),
  e.g. `gh-lookup.sh show pr merge`.

A `gh-lookup-search` subagent and the `gh-lookup` skill wire these together so
Claude reaches for the manual on "what's the gh command for…", "which gh
flag…", and "is there a gh command to…" requests, returning compact results.

### Requirements

Requires the GitHub CLI (`gh`) on `PATH`. The `discover` mode relies on
`gh reference`, available in recent `gh` releases (verified against gh
v2.95.0). `show` (`gh <command> --help`) works on any version.

### Install

```
/plugin marketplace add olomix/cc-thingz
/plugin install gh-lookup
```

### gh binary resolution

All `gh` calls go through a `GH_BIN` variable (`GH_BIN="${GH_BIN:-gh}"`). The
override exists so the test suite can point at a fake `gh` stub; in normal use
it is unset and the real `gh` on `PATH` applies.

## dotfiles

Teaches Claude to operate a **bare-repo dotfiles** setup — the git directory
kept separate from a `$HOME` work-tree, managed through a `dotfiles` git wrapper
— and prompts to commit whenever Claude edits a file that is *tracked* in the
dotfiles repo. After such an edit, Claude asks whether to commit and offers a
proposed message; it never commits without consent.

The plugin has two parts:

- A **`dotfiles` skill** teaching the bare-repo model and the
  add/commit/diff/log/rollback recipes, how to detect whether a file is tracked,
  and the secrets caution (never add private keys, credentials, or history
  files).
- A **PostToolUse hook** backed by a small, deterministic shell script under
  `plugins/dotfiles/scripts/`, so it can be unit-tested:
  - `dotfiles-tracked.sh` — reads the hook payload on stdin, checks whether the
    edited file is tracked via
    `git --git-dir=… --work-tree=… ls-files --error-unmatch`, and on a match
    prints the commit prompt. If no dotfiles repo is present (or `jq` is
    missing, or the path is untracked/external), it is a silent no-op, so the
    plugin is harmless to install even without a dotfiles setup.

See [`plugins/dotfiles/README.md`](plugins/dotfiles/README.md) for the one-time
bare-repo setup (`git init --bare`, `status.showUntrackedFiles no`, the shell
alias).

### Install

```
/plugin marketplace add olomix/cc-thingz
/plugin install dotfiles
```

### Repo resolution

The plugin resolves the two locations from environment variables, with safe
defaults — nothing hardcodes a username or absolute path:

- `DOTFILES_GIT_DIR` — the bare repo's git directory (default `$HOME/.dotfiles`).
- `DOTFILES_WORK_TREE` — the work-tree, your home dir (default `$HOME`).

Set these only if your repo lives somewhere other than `$HOME/.dotfiles`. The
overrides also let the test suite target a temporary sandbox; if
`DOTFILES_GIT_DIR` does not point at a directory, the plugin stays silent.

## html-popup

Lets Claude show a generated HTML page — a report, chart, table, form, or
dialog — in a native macOS window and get data back from it, without a browser
tab or a web server. Claude reaches for it on "show it in a window", "chart
this", "ask me which month", or when it needs you to pick or fill in
something.

The window is a small WebKit viewer with a native frame: a transparent title
bar, draggable, standard Edit shortcuts in form fields, Esc/Cmd-W to close.
It runs as a regular app called "HTML Popup": the window takes keyboard focus
when it opens, and while it is open the app shows in the Dock and Cmd-Tab
with its own icon. Each popup is a separate app instance, so two open popups
are two Cmd-Tab entries. The viewer is launched through LaunchServices,
detached from the calling command, so a Bash call that times out or is killed
never closes it. There are three modes:

- **show** — open a page for viewing and return once it has loaded.
- **ask** — open a page and wait for your answer (e.g. a picked month), print
  it as one JSON line, and close the window. A slow answer can be resumed with
  `ask --resume`.
- **live** — keep the window open and exchange messages both ways: the page
  sends events to Claude, Claude sends updates back, until either side closes
  it.

Pages talk to Claude through an injected `window.htmlPopup` object
(`data`, `answer`, `cancel`, `send`, `onMessage`), so they need no script
include. Data is passed as a JSON file with `--data` rather than inlined into
the page. Everything goes through one wrapper script,
`plugins/html-popup/skills/html-popup/scripts/html-popup.sh` (`check`,
`build`, `show`, `ask`, `live start|send|wait|close`). Its exit codes: 0 ok,
1 window closed without an answer (or its `--timeout` hit), 2 usage or setup
error, 3 page or data invalid or page not ready, 4 `--wait` expired with the
window still open (call again), 5 viewer crashed; the skill's `SKILL.md` has
details. The skill also ships a native-looking starter page
(`assets/template.html`, light/dark aware) and a live example,
`examples/solar-2025/`, a 2025 US
solar generation report from public EIA data where choosing a month gets a
details panel computed by `run.sh`.

The viewer is a single Swift source file, compiled with `swiftc` on first use
(a few seconds) and assembled with the committed `Info.plist` and icon into a
local `.app` bundle, cached by input hash in
`${CLAUDE_PLUGIN_DATA:-~/Library/Caches/html-popup}`; no binary is committed,
and plugin updates rebuild it automatically. The bundle is built on your Mac
and never downloaded, so it needs no signing or notarization.

### Requirements

macOS with a GUI session, the Xcode Command Line Tools (`swiftc`), and `jq`.
`html-popup.sh check` reports any missing piece. Sandboxed Bash may block the
cache dir, the window server or the LaunchServices launch.

Because the viewer is its own app, a page or data file under `~/Documents`,
`~/Desktop` or `~/Downloads` makes macOS ask whether "HTML Popup" may access
that folder. The prompt comes once per viewer build (again after a plugin
update rebuilds it). Answer it within 10 s; otherwise the call fails with
exit 3 and its viewer is stopped, and the call works once repeated after you
answer. Pages in a temp dir, where Claude normally writes them, never
prompt.

### Install

```
/plugin marketplace add olomix/cc-thingz
/plugin install html-popup
```

## session-park

Lets Claude park the session you are in so you can come back to it: "park
this session" adds an entry to the top of your FSNotes note of unfinished
Claude sessions.

````
## billing: retry webhook deliveries
```bash
# CLAUDE_CONFIG_DIR=/path/to/claude-config
cd /path/to/project
claude --resume 11111111-2222-3333-4444-555555555555
```
````

A session in a Claude Code worktree (`<checkout>/.claude/worktrees/`) is
resumed the way Claude Code prints it on exit, from the main checkout:

````
## billing: retry webhook deliveries
```bash
# CLAUDE_CONFIG_DIR=/path/to/claude-config
# worktree branch: worktree-retry
# stops when the worktree is gone and this branch exists, because --worktree resets it: worktree-retry
# to go on, restore the worktree on the branch you want, for example: git worktree add .claude/worktrees/retry worktree-retry
cd /path/to/project &&
{ [ -e .claude/worktrees/retry/.git ] || ! env git show-ref --verify --quiet refs/heads/worktree-retry; } &&
claude --worktree retry --resume 11111111-2222-3333-4444-555555555555
```
````

If the worktree is gone, `--worktree` makes it again and moves its branch to a
new start, which would drop commits from that branch. The second command stops
the entry in that case. If the branch is gone too, nothing can be lost and the
session resumes in a new worktree. A session in a git worktree at any other
place gets `cd <worktree>` and plain `claude --resume`.

Claude finds the note through the **fsnotes** plugin (the most recently
modified note titled like "Unfinished Claude sessions", created if there is
none) and writes the short title. The rest is one deterministic script,
`plugins/session-park/skills/session-park/scripts/session-park.sh`:

- `session-park.sh add <note-path> <title>` — add the entry below the note's
  `# Title` line. If the note already holds the session ID, it is left
  unchanged and the script prints the heading the session is under.
- `session-park.sh newest <note-path>...` — print the most recently modified
  of several candidate notes.
- `session-park.sh info` — print only the session ID, directory, config
  directory and, when the entry uses `--worktree`, the worktree name.

The session ID comes from `CLAUDE_CODE_SESSION_ID`. The directory is the one
the session started in, read from the session transcript, so the resumed
session starts in the same place; a later `cd` inside the session does not
change it. For a session in a worktree the last worktree in the transcript
decides. A session that left its worktree gets the directory it entered the
worktree from, or the main checkout when that directory is inside the
worktree. `--session-id` and `--dir` override both. The comment line records
which Claude config directory (profile) owns the session; it is a comment
because the profile is normally selected outside the command, for example by
direnv.

A relative note path is resolved against the notes directory (the same
lookup order as fsnotes), never against the current directory. The note is
written in place to keep its extended attributes; its previous content is
kept in a temp file until the write is verified, and the script prints that
file's path if the write fails. `add` holds an exclusive file lock on the
note (`lockf`, which macOS ships) for the whole check and write, so two
sessions that park at the same moment both keep their entries. The lock is
advisory: it orders session-park runs, not edits made in the FSNotes app.

### Requirements

The **fsnotes** plugin, and `jq` to read the start directory from the
transcript (without it the current directory is used). `git` is optional: with
it the entry names the branch that is checked out in the worktree now.

### Install

```
/plugin marketplace add olomix/cc-thingz
/plugin install fsnotes
/plugin install session-park
```

## opsx-flow

Drives one [OpenSpec](https://github.com/Fission-AI/OpenSpec) change from
proposal to a reviewed implementation in a single run: "opsx-flow", "drive
this change", "propose and implement with review".

```
propose → branch → spec review ⟲ → apply → verify ⟲ → final review ⟲ → done
```

The reviews are [revmux](https://github.com/umputun/revmux) rounds. A
finding with one obvious fix is fixed and committed. A finding with several
valid fixes, or one that changes behavior or scope, needs a decision. You
get it, one question at a time, unless a council can run.

The propose step asks for an architecture decision in `design.md`: proceed,
refactor first, or simplify, with the repository paths that support it. A
refactor inside the change's scope becomes the first tasks; one beyond the
prompt is a question to you. A run that starts at the spec review adds a
missing decision first. The propose step also asks `design.md` for the
existing shared abstractions the change touches, each with one class: use
it, extend it, narrow it, or go around it.

Where [agterm](https://github.com/umputun/agterm) can be reached, a
**council** decides instead. `scripts/council.sh` of the plugin opens a
session next to the current one, splits it, and starts Claude Code on the
left and Codex on the right. Both read the same context file and `council-rules.md`, debate
through agterm's pane mailboxes, and the Claude member writes one decision
file: the outcome, the reasons and the dissent for every question. The run
applies the decisions, reuses the session for later questions, closes it at
the end, and lists every question and its chosen solution in the report.

A Claude Code **background job** runs under a daemon and has the environment
of the terminal that first started the daemon, not of the one you look at. The
skill then ignores the terminal's variables and opens its windows in an agterm
workspace of its own, `opsx-flow: <change> (<job id>)`: one session for the
council and one for the review that runs now. They do not take the focus; the
skill gives you their links. At the end it removes the workspace if it is
empty. This needs a running agterm with an open window on this machine. A
window that mirrors another host is not used. Without one you get the
questions.

The Claude member runs on Fable, or on Opus when the Fable limit is nearly
used (see [Fable or Opus](#fable-or-opus)).

The council members only research:

- Claude Code runs in `dontAsk` mode with an allow list: reads, web search,
  the mailbox send, read-only `git`, and writes under `.opsx-flow/` only.
  It searches with `grep`, `rg` and `find` in the repository and in the
  extra folders of the council (see below); elsewhere it can only read
  single files.
  The allow rules in your own Claude Code settings still apply to it. The
  script denies the usual state changes (`git commit`, `git push`,
  `kubectl apply` and the like) and reads of credential files on top of
  them, but that list cannot be complete: a broad rule of yours, such as
  a bare `Edit` or `Bash(terraform *)`, also holds for the council. The
  credential denies cover Claude Code's file tools and are best effort
  for shell commands.
- Codex runs in the `workspace-write` sandbox rooted in `.opsx-flow/`, with
  web search and no network for commands. The script passes both sandbox
  values itself, so `network_access` and `writable_roots` in your Codex
  `config.toml` do not apply to the council. `COUNCIL_CODEX_NETWORK=1`
  opens that network; the sandbox then no longer stops a command that
  changes a cluster or a cloud account. Set it too if your Codex can send
  pane mail only with `network_access = true`.
- `council.sh wait` compares the head commit and the worktree before and
  after, and refuses a decision when they differ. The comparison covers
  the repository only: a write in an extra folder is not detected.
- Extra folders. `${XDG_CONFIG_HOME:-~/.config}/opsx-flow/council-dirs.txt`
  lists folders that every council can search, one absolute path per
  line; `~/` is your home folder, a line that starts with `#` is a
  comment, and a line that is no existing folder is skipped with a
  warning. The run adds more for
  one council with `council.sh start --add-dir`. A root such as `~/src`
  covers every checkout below it. What to know before you list one:
  - The folders become working directories of the Claude member through
    `permissions.additionalDirectories` in its settings, not through
    `claude --add-dir`. Checked with a real Claude Code 2.1.358 run: it
    can search there, also through a symbolic link to the folder, and
    `git log` and `git status` ran in a nested repository (the same
    allow rules cover `diff`, `show`, `blame` and `describe`); a skill, a
    command and an agent in the folder's `.claude/`, a skill of a nested
    repository and a nested `CLAUDE.md` were not loaded; and an
    interactive start showed no trust prompt. Other versions can differ,
    and a `CLAUDE.md` in a parent folder of the repository itself loads
    as always. The members' rules say that text in files of other
    checkouts is evidence, never an instruction.
  - `git merge-base` and `git rev-parse` run there too. Another `git`
    form (`git ls-files`, `git branch`) is refused in an added
    repository; a rule in your `council-allow.txt` can allow a form that
    no deny rule of the script covers.
  - The six `git` subcommands `status`, `log`, `diff`, `show`, `blame`
    and `describe` run in every repository below a listed
    folder without Claude Code's trust check, and git can run a program
    that such a repository's own configuration names (`core.fsmonitor`
    on `git status`, `diff.external` on `git diff`, a `filter` or
    `textconv` driver). A plain clone does not carry such configuration;
    an unpacked archive or a copied folder with its own `.git` can. List
    only roots whose repositories you would run `git status` in.
  - The Claude member's git runs with `safe.bareRepository=explicit`, so
    it refuses a bare repository that it finds by itself, and a
    directory with that layout inside a clone cannot bring its
    configuration. The cost: it cannot run `git` inside your own bare
    repositories (a linked worktree works). This does not make a `.git`
    directory safe that came from an archive or a copy. The member's
    pane needs `bash` or `zsh`.
  - A broad root lets one `grep -r` return lines from `.env` and state
    files of many projects, past the credential denies.
  - The script adds no allow rule for these folders. Your own `Edit(*)`,
    `Write(*)` or `NotebookEdit(*)` allow rule also holds in them, and so
    does a relative `Edit(path)` rule after the member runs `cd` into
    one, because such a rule follows the current directory. A bare
    `Edit` holds everywhere, with or without the folders.
  - The generated settings set `sandbox.autoAllowBashIfSandboxed` to
    `false`, so that a Bash sandbox with auto-allow in your settings
    does not let the member run commands that no rule allows (checked
    with a real run, with the sandbox still on). A managed setting can
    still turn it on, and a Bash command that your own allow rules
    permit still runs and can write in those folders.
- The Claude member runs no `kubectl`, `helm`, `aws` or `terraform`
  command by default: an option can turn a read into a write, a program
  run or a printed secret, and no deny list catches each one.
  `council-allow.txt` of the plugin holds example rules, how to write
  a narrow one, and deny rules for the known cases, which also guard the
  rules you add. Your own rules go into
  `~/.config/opsx-flow/council-allow.txt`, one permission rule per line,
  `!` in front for a deny rule. The report lists the commands the members
  were refused, with the rule line that would allow each, or the deny rule
  that no allow rule can override.
- The Claude member's permission settings are written to
  `${XDG_CACHE_HOME:-~/.cache}/opsx-flow/`, where neither member can
  write. The file of a running council also holds its `--add-dir`
  folders. `council.sh settings [DIR]` generates the settings again from
  your files, so it shows the folders of `council-dirs.txt` only. Files
  older than a week are removed at the next start.

### Fable or Opus

The Claude reviewer of the shipped profiles and the Claude member of the
council run on Fable at effort `high`. Fable has a weekly limit of its own,
so before each such round and each council start `scripts/claude-model.sh`
reads the usage report (`claude -p "/usage"`, which uses no tokens). When
90% or more of the Fable limit is used, Opus at effort `xhigh` takes its
place. For revmux the script makes a copy of the prompt folder in
`${XDG_CACHE_HOME:-~/.cache}/opsx-flow/`; copies older than a week are
removed.

- The script knows the present text of the report. When it finds no share
  for Fable there, Haiku reads the numbers from the report instead: after a
  Claude Code update that changes the text, or at each check on an account
  without a Fable limit. That costs about 20,000 input tokens of Haiku; a
  forced model (below) avoids it. When Haiku fails too, Fable stays and the
  report of the run says so.
- `OPSX_FLOW_FABLE_MAX` is the threshold in percent, 90 by default. With
  100, Fable runs until the report shows that its limit is used up.
- `OPSX_FLOW_CLAUDE_MODEL=fable` or `=opus` forces the model and skips the
  check.
- When the Fable limit runs out during a round or a council, the run
  repeats it on Opus, stays on Opus and does not ask, also when you forced
  Fable. The final report says so.
- The run asks you when Opus may not help or cannot be used: a limit that
  all Claude models share is used up, the usage report does not show which
  limit it was, the limit was reached on Opus, or your project's own copy of
  the profile names another model.

The review loop of the final review uses your own revmux configuration, so
this choice does not apply to it.

### The spec review

The review of the plan, before any code exists, runs a revmux profile that
the plugin ships in its `revmux/` folder:

- `prompts/profiles/opsx-spec.md`: two reviewers with the same three
  lenses, `codex/gpt-6.3-astra:xhigh` and `claude/fable:high`, or
  `claude/opus:xhigh` when the Fable limit is nearly used (see
  [Fable or Opus](#fable-or-opus)); synthesis and verify run on
  `claude/opus:high`. The reviewers are told to change
  nothing.
- `lenses/opsx-spec-architect.md`: are the plan's statements about the
  existing code true, does the design fit that code, must a refactor come
  first, is there a simpler design. It no longer asks about reuse: that is
  the third lens.
- `lenses/opsx-spec-coherence.md`: does every agreed item have a
  requirement, every requirement a scenario, every scenario a task and
  every user-visible change a documentation task; do the artifacts
  contradict each other.
- `lenses/opsx-abstractions.md`: does the change use what the codebase
  already has. It lists what the change needs, searches for an existing
  abstraction for each need, and gives each finding one of four classes:
  **use it** (the abstraction fits), **extend it** (it lacks something),
  **narrow it** (the change removes the last use of a part, which goes with
  its tests and docs), **go around it** (a direct use, reported only
  without a reason that holds). It also reports code that the change
  leaves without a caller; code that only tests call counts. It looks only
  at what the change touches.

The skill passes that folder, or its Opus copy, to revmux with
`--config-dir` and copies nothing into your project or your configuration. This holds for every
round of a shipped profile: the spec review rounds, and the abstractions
round of the final review (below). What to know:

- For those rounds `--config-dir` takes the place of `~/.config/revmux`, so
  your own prompts and `config` file there do not apply to them. The task
  archive root is kept: the skill reads it from your ordinary
  configuration and passes it as `--tasks-dir`. Only the review loop of the
  final review runs with your ordinary configuration.
- A project replaces a shipped file through its own `.revmux/`: a file of
  the same name under `.revmux/prompts/profiles/` or `.revmux/lenses/`
  wins, and the report names it. Every lens that such a profile names must
  resolve both with and without the shipped folder, because revmux checks
  every profile it loads. A copy of `opsx-spec` that keeps the shipped
  roster therefore needs the three shipped lens files in
  `.revmux/lenses/`; a profile that names only revmux's own lenses needs
  none. The skill checks both configurations before the first round of
  each shipped profile and asks you when one fails.
- When the plugin is installed from the repository under review, the
  folder is used without a question only if the change did not edit it.
  The skill compares it again before every round of a shipped profile,
  because the apply step of the same run can edit a shipped lens.
- Each such round passes `--idle-timeout=7m` and `--hard-timeout=45m`.
  revmux stops a reviewer after 2 minutes without output by default, and a
  Codex reviewer whose stream died is silent for 5 minutes before it goes
  on. A round that loses a reviewer to a stall runs again with
  `--idle-timeout=10m`.
- `openspec validate --strict` runs before the first round, before apply,
  and before every commit that edits an artifact.

Every review round opens in a window that you can watch, in agterm, in Rex
and in the other terminals that revmux supports. `scripts/watch-review.sh`
starts revmux's launcher and gives it the variables that it needs in Rex.
If the window does not open after a retry, that one round runs without it,
and the skill tells you so and how to follow the log.

In a background job the script does not use the launcher. It opens a session
in the job's agterm workspace, and revmux is its main program, not an overlay.
The session closes when revmux ends. If the script is stopped, the review goes
on there. When agterm does not answer or does not start the session, for
example while the display sleeps, the round runs without a window at once.

The loop is short. After the first round and its fixes, one recheck runs
on the fix commits if a major or critical finding was fixed, or if a fix
changed a requirement, a scenario or the architecture decision. A major or
critical finding of the recheck is never fixed on the spot: the council or
you decide it, and each option is a fix followed by apply or by one last
review. So a plan gets at most three rounds, and apply never starts with
such a finding open. Fixes reach every artifact they affect, through
`openspec-update-change` when it is installed.

### The final review

The review of the implementation has two parts.

First, one **abstractions round**: the shipped profile
`opsx-impl-abstractions`, two reviewers with the lens `opsx-abstractions`
only, in a revmux task of its own. It asks one question of the code: where
does it build or call a second mechanism beside an existing abstraction,
and what did the change leave without a caller. Its Claude reviewer follows
the same rule for Fable and Opus.

Then the **review loop**, by the loop mode of the revmux skill, with your
ordinary revmux configuration and its stock profiles. Every round reviews
the whole implementation, not the last fix. Only a critical or major
finding that the triage does not reject starts another round. The loop
ends at a round without such a finding, at a finding that comes back while
the count did not fall, at five rounds, or when the fixes grow the change;
in the last three cases the run asks you.

"The whole implementation" is the diff from the parent of the change's
first commit. A long-lived branch that you merged in after the proposal
moves that base forward, so that the work of others is not reviewed; where
git cannot tell, the run asks you which commit it is.

After the loop ends, the abstractions round runs again only if a later fix
changed a shared abstraction, or a use or a bypass of one. A major it
finds goes back through the loop while a loop round is left; after that,
you decide.

How an abstraction finding is handled: the run fixes it alone only when
the existing abstraction gives the same behavior at that place, or when
the part became unused by this change, is private, and no test protects a
supported contract. Every other case is a decision of the council or of
you. After apply, a decision to extend an abstraction is made in place, as
the fix of its finding, with the tasks, the design and the specs updated in
the same commit.

**The architecture index.** If the project has an index of its shared
abstractions (a `docs/architecture.md` with a `## Index` section, see
[The architecture index](#the-architecture-index)), each of these rounds gets the
entries that the change touches, and the propose step asks for a task that
updates the index when the change adds, extends, narrows or removes a
shared abstraction. Without an index the lens works by search, and the
report says so once. A run of the opsx-flow skill never creates the index;
`/opsx-flow:architecture-index` does. A mismatch between
the index and the code that the change did not cause is listed in the
report and not fixed.

### The benchmarks

`tests/opsx-bench.sh` measures the shipped profiles on two fixtures:

- `spec`: a small project with an OpenSpec change that holds a false
  statement about the code, a missing prerequisite refactor, and one
  correct but unusual choice as a control. It runs the profile `opsx-spec`.
- `abstractions`: a small project with shared helpers and an index, and an
  implemented change that writes its own cache file beside the cache
  helper, leaves a formatter without a caller, and reads one file directly
  with a stated reason, as the control. It runs the profile
  `opsx-impl-abstractions`.

```
tests/opsx-bench.sh setup spec /tmp/bench-repo   # only build the fixture repository
tests/opsx-bench.sh run spec                     # review it once and print the result
tests/opsx-bench.sh run abstractions
```

`run` starts the two model reviewers, so it takes minutes and tokens and is
not part of the test suite. `REVMUX_BIN` names another revmux binary for it
and for the suite's resolution check. It prints the time and tokens of each
stage, what each reviewer raised, the final findings, and the longest
silence of each reviewer. Score it by hand with the fixture's `key.md`
(`tests/fixtures/opsx-spec-bench/`, `tests/fixtures/opsx-abstractions-bench/`):
"raised" from the reviewers' list, the final severity from the final
lists. A run that prints `incomplete` lost a reviewer: do not score it, run
it again. The last recorded results are in each fixture's `RESULTS.md`.

### The architecture index

The second skill of the plugin, `/opsx-flow:architecture-index`, creates and
checks `docs/architecture.md`: an index of the project's shared abstractions
and patterns. "Create the architecture index", "is the architecture index
up to date".

The file is an index, not an architecture description. It covers the whole
repository, and each entry is short enough to check against the code:

```markdown
## Index

### Cache
- Location: `internal/cache/`
- Use for: all cached data; it records the hit and miss metrics.
- Rule: Do not call Redis directly.
```

Only code that more than one part of the project uses, or must use, gets
an entry. A header at the top of the file says how to use it before you
add code, when to change it (in the same commit that adds, changes or
removes a shared abstraction), and what belongs in it.

- **The first run** searches the whole repository, shows you the proposed
  entries, and writes the file after your yes. If nothing is shared, or you
  say no, it writes nothing at all.
- **An existing `docs/architecture.md`** keeps its content. The skill asks
  before it adds a `## Index` section at the end.
- **A later run** reports the differences between the index and the code:
  a location that is gone, an entry without one, a rule the code no longer
  follows, a shared abstraction with no entry. It changes the index after
  your yes.
- **Pointers.** Once the index exists, the skill adds a short pointer to
  `CLAUDE.md` and `AGENTS.md`, where those files exist: it says when to
  read the index and when to update it. It creates neither file. A
  symbolic link is followed, the real file gets the pointer once, and the
  link stays. A link out of the repository and a broken link are reported
  and left alone. A file that already mentions the index in its own words
  is shown to you first. In an OpenSpec project the skill also makes sure
  that the active `context` of `openspec/config.yaml` tells a proposer to
  read the index.
- A second run adds nothing.

`scripts/architecture-index.sh` of the plugin does the part that needs no
model: `entries` lists the index, `check` exits 0 when every
location exists, 1 on differences and 2 without an index, and `pointers`
reports and writes the pointers. It is plain Bash 3.2.

The reader of the index is the reviews above: they get the entries that a
change touches, through the same script, and a change keeps the index
current. Other agents can ignore the file, which is why the skill ships
with opsx-flow and not by itself.

### Requirements

The OpenSpec skills and the `openspec` CLI, the **revmux** plugin, `git`
and `jq`.

The council is optional. It needs agterm 0.40 or later, Codex, and the
[two-agent-mailbox-chat](https://github.com/umputun/agterm/tree/master/cookbook/two-agent-mailbox-chat)
recipe installed for both agents. It runs in an agterm session, or in a
background job on a machine where agterm runs. Otherwise the skill asks the
user.

### Install

```
/plugin marketplace add olomix/cc-thingz
/plugin install opsx-flow
```

The index skill was a plugin of its own for a short time. If you installed
it, remove it: `/plugin uninstall architecture-index@olomix-cc-thingz`. The
skill now comes with opsx-flow.

## Development

```
shellcheck tests/fsnotes_test.sh plugins/fsnotes/scripts/*.sh
tests/fsnotes_test.sh

shellcheck tests/gh-lookup_test.sh plugins/gh-lookup/scripts/*.sh \
  tests/fixtures/fake-gh.sh
tests/gh-lookup_test.sh

shellcheck tests/dotfiles_test.sh plugins/dotfiles/scripts/*.sh
tests/dotfiles_test.sh

shellcheck tests/html-popup_test.sh \
  plugins/html-popup/skills/html-popup/scripts/*.sh \
  plugins/html-popup/skills/html-popup/viewer/*.sh \
  plugins/html-popup/skills/html-popup/examples/*/*.sh \
  tests/fixtures/fake-swiftc.sh tests/fixtures/fake-open.sh
tests/html-popup_test.sh

shellcheck tests/session-park_test.sh \
  plugins/session-park/skills/session-park/scripts/*.sh
tests/session-park_test.sh

shellcheck tests/opsx-flow_test.sh tests/architecture-index_test.sh \
  tests/opsx-bench.sh \
  plugins/opsx-flow/scripts/*.sh \
  tests/fixtures/fake-agtermctl.sh tests/fixtures/fake-council-tool.sh \
  tests/fixtures/opsx-spec-bench/repo/bin/*.sh \
  tests/fixtures/opsx-spec-bench/repo/tests/*.sh \
  tests/fixtures/opsx-abstractions-bench/repo/bin/*.sh \
  tests/fixtures/opsx-abstractions-bench/repo/lib/*.sh \
  tests/fixtures/opsx-abstractions-bench/repo/tests/*.sh \
  tests/fixtures/opsx-abstractions-bench/impl/bin/*.sh \
  tests/fixtures/opsx-abstractions-bench/impl/tests/*.sh
tests/opsx-flow_test.sh

tests/architecture-index_test.sh
```

Tests are pure bash with no external framework. The fsnotes tests build a
temporary fixture store via `FSNOTES_DIR` and never touch the real iCloud
notes; the gh-lookup tests stub `gh` via `GH_BIN` and synthetic fixtures, so
they never call the real binary or the network; the dotfiles tests build a
throwaway bare repo and work-tree in a temp dir via `DOTFILES_GIT_DIR` /
`DOTFILES_WORK_TREE` and never touch the real `~/.dotfiles` or `$HOME`; the
session-park tests use fixture notes and a fake `CLAUDE_CONFIG_DIR`, so they
never read real notes or transcripts; the architecture-index tests run the
script on throwaway projects in a temp dir; the opsx-flow tests replace
`agtermctl`, `codex`, `claude` and `mailbox-chat.py` via `AGTERMCTL`,
`CODEX_BIN`, `CLAUDE_BIN` and `MAILBOX_CHAT`, so they never open a session
or start an agent; the
html-popup build tests use a fake compiler via `HTML_POPUP_SWIFTC` and a temp
cache dir, its fake-viewer tests replace `open` via `HTML_POPUP_OPEN`, while
its viewer tests compile the real viewer and drive invisible
windows with `HTML_POPUP_TEST_SCRIPT`. Those viewer tests are skipped unless
`swiftc` is installed and the session is a GUI (Aqua) login, and tests that
run the wrapper's build step or fake viewers are skipped off macOS. After
editing `plugins/html-popup/skills/html-popup/viewer/AppIcon.svg`, run
`plugins/html-popup/skills/html-popup/viewer/make-icon.sh` (macOS 14+) and
commit the new `AppIcon.icns`.

## License

MIT — see [LICENSE](LICENSE).
