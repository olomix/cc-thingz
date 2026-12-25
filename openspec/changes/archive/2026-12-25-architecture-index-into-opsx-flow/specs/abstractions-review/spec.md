# Spec Delta

## ADDED Requirements

### Requirement: The driver reads the index through the shipped script
The driver SHALL find out whether a project has an index, and SHALL read
the entries and their locations, with the `entries` command of the script
`architecture-index.sh` that the plugin ships. It SHALL NOT parse
`docs/architecture.md` by itself. The script's status for a missing index
SHALL mean a project without an index and SHALL NOT stop the run.

#### Scenario: The entries come from the script
- **WHEN** the driver prepares the scope of a round in a project with an index
- **THEN** it runs the script's `entries` command for the repository root and matches the printed locations with the paths the change touches

#### Scenario: The file is absent
- **WHEN** `docs/architecture.md` does not exist, so that the `entries` command exits with its status for a missing index
- **THEN** the driver treats the project as one without an index, and the run goes on with no error and no question

#### Scenario: A document without the section
- **WHEN** `docs/architecture.md` exists with no `## Index` section, so that the command exits with the same status
- **THEN** the driver treats the project as one without an index

#### Scenario: An entry without a usable location
- **WHEN** the command prints an entry's name with an empty path
- **THEN** that line matches no path of the change, and the scope still names the file

#### Scenario: The index task of a proposal
- **WHEN** the driver decides in the propose step whether to ask for a task that updates the index
- **THEN** it uses the same command: it asks for the task only when the command succeeds, and asks for none when the project has no index

### Requirement: A failed lookup of the index is not a missing index
When the `entries` command fails in a way other than its status for a
missing index, the driver SHALL NOT guess: the scope SHALL name no entries,
the round SHALL run by search, and the report SHALL name the failure in
place of a statement that there is no index. This SHALL take precedence
over the rules for a project with an index and for one without.

#### Scenario: The script fails in another way
- **WHEN** the `entries` command exits with a status that is neither success nor "no index"
- **THEN** the scope names no entries, the round runs by search, and the report names the failure and does not say that the project has no index

#### Scenario: A failed lookup in the propose step
- **WHEN** the command fails in that way while the driver decides about the index task
- **THEN** the driver asks for no index task and names the failure in the report

#### Scenario: A failed lookup in a project without the file
- **WHEN** the command fails in that way and `docs/architecture.md` does not exist
- **THEN** the report names the failure, and does not say that there was no index
