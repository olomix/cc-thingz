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

#### Scenario: The script fails in another way
- **WHEN** the `entries` command exits with a status that is neither success nor "no index"
- **THEN** the driver does not guess the entries: it runs the round by search and names the failure in the report

#### Scenario: The index task of a proposal
- **WHEN** the driver decides in the propose step whether to ask for a task that updates the index
- **THEN** it uses the same command and the same meaning of its status
