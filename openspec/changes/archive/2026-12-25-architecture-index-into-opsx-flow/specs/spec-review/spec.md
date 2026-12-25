# Spec Delta

## MODIFIED Requirements

### Requirement: The plugin ships a revmux profile for a plan
The plugin SHALL ship, in its own folder beside its scripts, a revmux prompt tree with
a profile `opsx-spec` and the lenses that profile names. The profile SHALL
name two reviewers on two different model vendors, give each of them
exactly the three lenses `opsx-spec-architect`, `opsx-spec-coherence` and
`opsx-abstractions`, and set the synthesis and the verify stage explicitly.

#### Scenario: The tree is complete
- **WHEN** the shipped prompt tree is read
- **THEN** it holds the profile `opsx-spec` and the lens files `opsx-spec-architect`, `opsx-spec-coherence` and `opsx-abstractions`
- **AND** the profile's roster has two entries, one on a `codex/` runner and one on a `claude/` runner, and each entry names exactly those three lenses
- **AND** the profile sets both `stages.synthesis` and `stages.verify`

#### Scenario: revmux resolves the tree
- **WHEN** `revmux config` runs with `--config-dir` set to the shipped tree in a repository that has no `.revmux/prompts` of its own
- **THEN** its output lists the profile `opsx-spec` with the runners of both roster entries and of both stages as the shipped file states them, and the three lenses
