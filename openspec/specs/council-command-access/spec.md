# council-command-access Specification

## Purpose

Defines which shell commands the opsx-flow council chair may run without a rule of the user, which commands stay refused whatever the user allows, and how the chair is told to call them.

## Requirements

### Requirement: The chair can read commit relations
The chair's generated settings SHALL allow `git merge-base` and `git rev-parse`, with their arguments after the subcommand, without a rule in the user's `council-allow.txt`. The only calls of the two that the generated settings refuse SHALL be those that a deny rule for an option of every `git` command matches, such as the one for `--output`.

#### Scenario: merge-base with the shipped rules
- **WHEN** the user has no `council-allow.txt` and the chair runs `git merge-base --is-ancestor A B` or `git merge-base A B`
- **THEN** the settings allow the command

#### Scenario: rev-parse with the shipped rules
- **WHEN** the user has no `council-allow.txt` and the chair runs `git rev-parse HEAD`
- **THEN** the settings allow the command

#### Scenario: An option that is denied for every git command
- **WHEN** the chair runs `git rev-parse --output-object-format=storage HEAD`
- **THEN** the settings refuse the command, because the deny rule for `--output` matches it

#### Scenario: An option before the subcommand
- **WHEN** the chair runs `git -C other merge-base A B`
- **THEN** the settings refuse the command

### Requirement: Merge commands stay refused
The chair's generated settings SHALL deny `git merge`, `git mergetool` and every `git merge-*` command except `git merge-base` that Git ships, also when the user's own rules allow all of `git`.

#### Scenario: A merge
- **WHEN** the user's list holds `Bash(git *)` and the chair runs `git merge`, `git merge main` or `git merge --abort`
- **THEN** the settings refuse the command

#### Scenario: The merge helpers
- **WHEN** the user's list holds `Bash(git *)` and the chair runs `git mergetool`, `git merge-file a b c`, `git merge-index -a`, `git merge-one-file`, `git merge-tree A B`, `git merge-octopus`, `git merge-ours`, `git merge-recursive`, `git merge-resolve` or `git merge-subtree`
- **THEN** the settings refuse the command

### Requirement: The chair runs one command in each call
The members' rules SHALL tell the chair to run each command in a call of its own, without `;`, `&&` or `||` between commands and without `xargs`, and SHALL give the reason: one refused part refuses the whole line.

#### Scenario: The rule is in the members' rules
- **WHEN** the chair reads `council-rules.md`
- **THEN** it finds that rule and its reason in the part about how the chair writes its commands

### Requirement: The report suggests only rule lines that work
The skill SHALL tell the driver to compare each refused command with the deny list of the generated settings before the report suggests a rule line for it, and to report "no rule can allow it" with the name of the deny rule when one matches.

#### Scenario: A deny rule matches the refused command
- **WHEN** the chair was refused `git branch --contains <sha>` and the driver writes the report
- **THEN** the report names `Bash(git branch*)` and says that no rule can allow the command

#### Scenario: Only the leading option is denied
- **WHEN** the chair was refused `kubectl -n prod get pods` and the driver writes the report
- **THEN** the driver compares `kubectl get pods -n prod` with the deny list, and the report gives the rule line for that form

#### Scenario: No deny rule matches
- **WHEN** the chair was refused `git ls-files` in an added folder and the driver writes the report
- **THEN** the report gives a rule line for it
