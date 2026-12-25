# Spec Delta

## ADDED Requirements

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
