# Spec Delta

## Purpose

Defines the `docs/architecture.md` index of a project's shared abstractions
and patterns: its format, how the `architecture-index` skill creates it,
where the skill puts the pointers to it, and what a later run reports.

## ADDED Requirements

### Requirement: The index lists shared abstractions in a fixed form
The index SHALL be the section `## Index` of `docs/architecture.md`. Each
entry SHALL be a `###` heading with the name, a `Location` line with one or
more repository paths in code spans, a `Use for` line and a `Rule` line of
one or two sentences. The index SHALL hold only code that more than one
part of the project uses or must use.

#### Scenario: An entry
- **WHEN** the skill writes an entry for a cache abstraction
- **THEN** the entry has a heading with its name, a `Location` line with its path, a `Use for` line and a `Rule` line

#### Scenario: Code with one user
- **WHEN** a helper is used by one module only
- **THEN** the skill does not list it

### Requirement: The file explains itself
A `docs/architecture.md` that the skill creates SHALL start with a header
that says what the file is, how to use it before adding code, when to
change it, and what belongs in it. The header text SHALL ship with the
plugin, so that every project gets the same rules.

#### Scenario: A new file
- **WHEN** the skill creates `docs/architecture.md`
- **THEN** the file starts with the shipped header and ends with the `## Index` section

#### Scenario: The rules of change
- **WHEN** the header is read
- **THEN** it says to change the index in the same commit that adds, changes or removes a shared abstraction

### Requirement: The first run covers the whole repository
On a project without an index the skill SHALL search the whole repository
for shared abstractions and patterns, write one entry for each, and show
the list to the user before it writes the file. It SHALL NOT limit the
index to the files of the current work.

#### Scenario: A first run
- **WHEN** the skill runs in a project with no `docs/architecture.md`
- **THEN** it proposes entries from the whole repository, and writes the file after the user confirms the list

#### Scenario: Nothing shared
- **WHEN** the search finds no shared abstraction
- **THEN** the skill says so and writes no file

### Requirement: An existing architecture document keeps its content
When `docs/architecture.md` exists without a `## Index` section, the skill
SHALL leave its content unchanged, SHALL ask the user before it edits the
file, and SHALL add the `## Index` section at the end, with the rules of
the index in a short paragraph under that heading.

#### Scenario: A hand-written document
- **WHEN** `docs/architecture.md` exists and has no `## Index` section
- **THEN** the skill asks the user, and after a yes appends the section and changes no earlier line

#### Scenario: The user declines
- **WHEN** the user answers no
- **THEN** the skill writes nothing

### Requirement: Pointers go to the instruction files that exist
The skill SHALL add a short pointer to `CLAUDE.md` and to `AGENTS.md` in
the repository root when the file exists and does not name
`docs/architecture.md`. The pointer SHALL say when to read the index and
when to update it. The skill SHALL NOT create either file.

#### Scenario: Both files exist
- **WHEN** `CLAUDE.md` and `AGENTS.md` exist and neither names the index
- **THEN** each gets the pointer once

#### Scenario: A file is missing
- **WHEN** the project has no `AGENTS.md`
- **THEN** the skill creates none and says so

#### Scenario: A second run
- **WHEN** the skill runs again and the files already name `docs/architecture.md`
- **THEN** no file changes

### Requirement: A symbolic link gets its pointer once, in its target
When `CLAUDE.md` or `AGENTS.md` is a symbolic link, the skill SHALL write
the pointer into the file the link resolves to and SHALL leave the link in
place. When both names resolve to one file, that file SHALL get one
pointer. A link whose target does not exist SHALL be reported and left
alone.

#### Scenario: AGENTS.md links to CLAUDE.md
- **WHEN** `AGENTS.md` is a symbolic link to `CLAUDE.md`
- **THEN** `CLAUDE.md` gets one pointer and `AGENTS.md` is still a link

#### Scenario: A link out of the repository
- **WHEN** `CLAUDE.md` is a symbolic link to a file outside the repository
- **THEN** the skill writes nothing to that file and reports it

#### Scenario: A broken link
- **WHEN** `AGENTS.md` is a symbolic link to a file that does not exist
- **THEN** the skill writes nothing for it and reports it

### Requirement: An OpenSpec project gets one context line
When the project has `openspec/config.yaml`, the skill SHALL add one line
to its `context` that tells a proposer to read `docs/architecture.md`,
unless the file already names it. In a project without OpenSpec the skill
SHALL skip this step without an error.

#### Scenario: A project with OpenSpec
- **WHEN** `openspec/config.yaml` exists and does not name the index
- **THEN** its `context` gets one line that names `docs/architecture.md`, and the file still passes `openspec validate`

#### Scenario: No OpenSpec
- **WHEN** the project has no `openspec/` folder
- **THEN** the skill adds nothing and reports no error

### Requirement: A later run reports the differences between index and code
On a project that has an index the skill SHALL check every entry: a
`Location` path that does not exist, an entry without a `Location` line,
and an entry whose rule the code no longer follows. It SHALL also name
shared abstractions that have no entry. It SHALL report these and SHALL
change the index only after the user confirms.

#### Scenario: A path that is gone
- **WHEN** an entry's `Location` names a path that does not exist
- **THEN** the report names the entry and the path

#### Scenario: An index that agrees with the code
- **WHEN** every entry's path exists and no shared abstraction is missing
- **THEN** the skill reports that the index is current and changes nothing

#### Scenario: A new abstraction without an entry
- **WHEN** the repository has a shared abstraction that the index does not list
- **THEN** the report proposes an entry for it and writes it only after a yes

### Requirement: The mechanical checks run without a model
The plugin SHALL ship a script that, with no model, lists the entries of an
index with their paths, reports each path that does not exist and each
entry without a location, and reports for each instruction file whether it
exists, where it resolves to and whether it names the index. The script
SHALL exit with a status that tells a current index from one with
differences and from a missing one.

#### Scenario: A missing path
- **WHEN** the script checks an index with an entry whose path does not exist
- **THEN** it prints the entry and the path and exits with the status for differences

#### Scenario: No index
- **WHEN** the script checks a project with no `docs/architecture.md`, or with one that has no `## Index` section
- **THEN** it says so and exits with the status for a missing index

#### Scenario: The pointer state
- **WHEN** the script reports the instruction files of a project where `AGENTS.md` links to `CLAUDE.md`
- **THEN** it names one real file for both names and says whether that file names the index
