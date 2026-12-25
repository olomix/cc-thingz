# architecture-index Specification

## Purpose

Defines the `docs/architecture.md` index of a project's shared abstractions
and patterns: its format, how the `architecture-index` skill creates it,
where the skill puts the pointers to it, and what a later run reports.

## Requirements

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
- **THEN** the skill says so, writes no file, and adds no pointer and no context line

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
- **THEN** the skill writes nothing: no section, no pointer and no context line

### Requirement: Pointers go to the instruction files that exist
Once the project has an index, the skill SHALL add the shipped pointer to
`CLAUDE.md` and to `AGENTS.md` in the repository root when the file exists
and does not hold it. The pointer SHALL say when to read the index and when
to update it. A file that names `docs/architecture.md` in other words SHALL
be shown to the user, who decides. The skill SHALL create neither file, and
SHALL add no pointer while the project has no index.

#### Scenario: Both files exist
- **WHEN** `CLAUDE.md` and `AGENTS.md` exist and neither names the index
- **THEN** each gets the pointer once

#### Scenario: A file is missing
- **WHEN** the project has no `AGENTS.md`
- **THEN** the skill creates none and says so

#### Scenario: A second run
- **WHEN** the skill runs again and the files already hold the shipped pointer
- **THEN** no file changes

#### Scenario: A hand-written mention
- **WHEN** `CLAUDE.md` names `docs/architecture.md` in a sentence of its own and does not hold the shipped pointer
- **THEN** the skill shows that line, asks whether to add the pointer, and writes only after a yes

#### Scenario: No index yet
- **WHEN** the project has no index, because none was written
- **THEN** the pointer command writes nothing and says why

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
When the project has `openspec/config.yaml` and an index, the skill SHALL
make sure that the active `context` value of that file tells a proposer to
read `docs/architecture.md`, adding one line when it does not. A mention in
a comment or in another key does not count. In a project without OpenSpec
the skill SHALL skip this step without an error.

#### Scenario: A project with OpenSpec
- **WHEN** `openspec/config.yaml` exists and its `context` does not name the index
- **THEN** its `context` gets one line that names `docs/architecture.md`, the other settings are unchanged, and `openspec instructions proposal` for a change shows that line

#### Scenario: Only a comment names the index
- **WHEN** `openspec/config.yaml` names `docs/architecture.md` in a commented example and has no active `context`
- **THEN** the skill adds an active `context` with the line

#### Scenario: A second run on an OpenSpec project
- **WHEN** the active `context` already tells a proposer to read the index
- **THEN** the file does not change

#### Scenario: The context names the path without the instruction
- **WHEN** the active `context` mentions `docs/architecture.md` for another purpose and does not tell a proposer to read it
- **THEN** the skill adds the line

#### Scenario: No OpenSpec
- **WHEN** the project has no `openspec/` folder
- **THEN** the skill adds nothing and reports no error

### Requirement: A later run reports the differences between index and code
On a project that has an index the skill SHALL check every entry: a
`Location` path that does not exist, an entry with no `Location` line or
with one that holds no path, and an entry whose rule the code no longer
follows. It SHALL also name
shared abstractions that have no entry. It SHALL report these and SHALL
change the index only after the user confirms.

#### Scenario: A path that is gone
- **WHEN** an entry's `Location` names a path that does not exist
- **THEN** the report names the entry and the path

#### Scenario: An index that agrees with the code
- **WHEN** every entry's path exists, every rule still holds and no shared abstraction is missing
- **THEN** the skill reports that the index is current and changes nothing

#### Scenario: A rule the code no longer follows
- **WHEN** an entry says not to call a library directly and a module outside the abstraction calls it
- **THEN** the report names the entry and the place

#### Scenario: A new abstraction without an entry
- **WHEN** the repository has a shared abstraction that the index does not list
- **THEN** the report proposes an entry for it and writes it only after a yes

### Requirement: The mechanical checks run without a model
The plugin SHALL ship a script that, with no model, lists the entries of an
index with their paths, reports each path that does not exist and each
entry without a path, and reports for each instruction file whether it
exists, where it resolves to, whether it holds the shipped pointer (its
heading with the path under it) and whether it names the index in other
words. The script
SHALL exit with a status that tells a current index from one with
differences and from a missing one.

#### Scenario: A missing path
- **WHEN** the script checks an index with an entry whose path does not exist
- **THEN** it prints the entry and the path and exits with the status for differences

#### Scenario: A location line without a path
- **WHEN** an entry has a `Location` line that holds no code span
- **THEN** the script reports the entry and exits with the status for differences

#### Scenario: No index
- **WHEN** the script checks a project with no `docs/architecture.md`, or with one that has no `## Index` section
- **THEN** it says so and exits with the status for a missing index

#### Scenario: A heading alone
- **WHEN** an instruction file has a `## Shared abstractions` heading over text that does not name `docs/architecture.md`
- **THEN** the script does not report it as holding the pointer

#### Scenario: The pointer state
- **WHEN** the script reports the instruction files of a project where `AGENTS.md` links to `CLAUDE.md`
- **THEN** it names one real file for both names and says whether that file holds the shipped pointer

### Requirement: The skill is part of the opsx-flow plugin
The skill `architecture-index` SHALL ship in the `opsx-flow` plugin, beside
the skill `opsx-flow`, and no plugin named `architecture-index` SHALL
exist. Its script and its header and pointer texts SHALL be in the
plugin's folder, where the opsx-flow skill can run the same script.

#### Scenario: One plugin
- **WHEN** the marketplace of this repository is read
- **THEN** it lists `opsx-flow` and no plugin named `architecture-index`

#### Scenario: Two skills
- **WHEN** the `opsx-flow` plugin's folder is read
- **THEN** it holds the skills `opsx-flow` and `architecture-index`, and one copy of the script `architecture-index.sh`

#### Scenario: One way to name a path
- **WHEN** the text of both skills is read
- **THEN** every path into the plugin is written through the plugin's root variable, and none through the skill's own folder
