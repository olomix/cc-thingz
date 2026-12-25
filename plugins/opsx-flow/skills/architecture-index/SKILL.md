---
name: architecture-index
description: >-
  Create or check docs/architecture.md, an index of a project's shared
  abstractions and patterns: one entry for each, with its location and a
  short rule, so that people and agents use what exists and do not write a
  second mechanism. Use when the user says "architecture index", "index the
  shared abstractions", "create docs/architecture.md", "is the architecture
  index up to date", "check the architecture index", or wants a list of the
  project's shared abstractions for reviewers. The first run writes the
  index for the whole repository; a later run compares it with the code.
allowed-tools: Bash, Read, Write, Edit, Grep, Glob, AskUserQuestion, Skill
---

# Architecture index

`docs/architecture.md` is an index, not an architecture description. It
lists the shared abstractions and patterns of the whole repository: for
each one its name, where it is, and a rule of one or two sentences. People
and agents read it before they add code for a common need. A reviewer and a
script can check it against the code.

`ai.sh` below is `${CLAUDE_PLUGIN_ROOT}/scripts/architecture-index.sh`. It
does what needs no judgment. Run it from the repository root, or with
`-C <root>`.

## The format

The index is the section `## Index` of `docs/architecture.md`. It ends at
the next `## ` heading or at the end of the file. Each entry is a `###`
heading with three lines:

```markdown
## Index

### Cache
- Location: `internal/cache/`
- Use for: all cached data; it records the hit and miss metrics.
- Rule: Do not call Redis directly.
```

- `Location` holds one or more paths in code spans, relative to the
  repository root. `ai.sh` tests that each exists.
- `Use for` says what the abstraction is for.
- `Rule` is one or two sentences that a reviewer can check: "use this for
  X", "do not call Y directly".

Only code that more than one part of the project uses, or must use,
belongs in the index. A helper of one module does not. No history, no
design discussion, no step-by-step guides.

## What to do

Run `ai.sh check` first. Its exit status selects the part.

### 1. No index (exit 2, and no `docs/architecture.md`)

1. Search the whole repository, not only the files of the current work:
   modules that several others import or source, wrappers around a library
   or a service (cache, configuration, logging, metrics, HTTP, storage,
   retries, locks), shared test helpers, and conventions that the project's
   own documents state (`CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`).
2. For each candidate, find its callers. Keep it only when more than one
   part of the project uses it, or the project's rules say that all code
   must.
3. Show the user the proposed entries and ask whether to write the file.
   Use one question, with the list in it.
4. After a yes, write `docs/architecture.md`: the output of `ai.sh header`,
   then `## Index` and the entries. Run `ai.sh check`; it must exit 0. Then
   do part 4.
5. With nothing shared, or after a no: say so and stop. Write no file, no
   pointer and no context line.

### 2. A document without the section (exit 2, and the file exists)

The file is someone's own architecture document. Its content stays.

1. Do steps 1 and 2 of part 1.
2. Ask before any edit: show the proposed entries and say that you will add
   a `## Index` section at the end and change no other line.
3. After a yes, append `## Index`. Directly under that heading, before the
   first entry, put the rules of the index in one short paragraph: what
   belongs in it, and that it changes in the same commit that adds, changes
   or removes a shared abstraction. Then the entries. Run `ai.sh check`,
   then do part 4.
4. After a no: stop, as in part 1. Write nothing.

### 3. An index exists (exit 0 or 1)

First make sure that the section is this index. A document can have a
`## Index` heading that means something else, such as a table of contents.
Then `ai.sh entries` prints nothing while `ai.sh check` still exits 0, or
`ai.sh check` prints `no location:` for headings that are not entries. In
both cases do not rewrite the section and do not do part 4: show the user
what you found and ask.

1. Read what `ai.sh check` printed: `missing:` is a location that does not
   exist, `no location:` and `no path:` are entries without a usable
   `Location` line.
2. Judge what the script cannot. For each entry, read the code: does the
   rule still hold? Search for the direct use that the rule forbids. Then
   look for shared abstractions that have no entry, as in part 1.
3. Report everything in one list: each difference, the entry, the place in
   the code, and the edit you propose. If there is none, say that the index
   is current and change nothing.
4. Change the index only after the user confirms. Then do part 4.

### 4. Pointers, once the project has an index

A pointer tells a reader of the project's instruction files that the index
exists, when to read it and when to update it. Do this part only when
`ai.sh check` exits 0 or 1.

1. Run `ai.sh pointers` and read the state of `CLAUDE.md` and `AGENTS.md`:
   - `absent`: the project has no such file. Never create one. Say so.
   - `names nothing`: the next step adds the pointer.
   - `holds the pointer`: nothing to do.
   - `names the path only`: the file mentions `docs/architecture.md` in
     its own words. Show the user the printed lines and ask whether to add
     the pointer too.
   - `broken link` and `link out of the repository`: write nothing for it,
     and report it.
2. Run `ai.sh pointers --write`. It appends the pointer to each file that
   names nothing. A symbolic link is followed: the pointer goes into the
   real file, once, and the link stays. For a file that names the path only
   and whose pointer the user wants, name it: `ai.sh pointers --write
   CLAUDE.md`.
3. If the project has `openspec/config.yaml`, the proposer of an OpenSpec
   change must be told to read the index. Only the active `context` value
   counts: a mention in a comment or under another key does not. If the
   active `context` does not tell a proposer to read
   `docs/architecture.md`, add one line to it, and keep every other
   setting. Use the `openspec` skill for the edit when it is installed. A
   line such as: "Read docs/architecture.md before you design: it lists the
   shared abstractions to use, extend or narrow." Then check the result
   where a proposer gets it: the `context` that
   `openspec instructions proposal --change <any change> --json` returns
   must hold the line. With no change to ask about, read the file again. A
   project without `openspec/` needs nothing here.

A second run changes nothing: `ai.sh pointers --write` skips a file that
holds the pointer, and the context line is added only when it is missing.

## What to report

- What you wrote, and what the user declined.
- The differences between the index and the code that you found, and which
  of them you fixed.
- Each instruction file that is absent, a broken link or outside the
  repository.
