# Spec Delta

## Purpose

Defines the greeting text that the command prints and logs, and how the
config file selects the language of that text.

## ADDED Requirements

### Requirement: The config file selects the language
The command SHALL read a `language` key from the config file. `en` and a
missing key SHALL give the English greeting `Hello, NAME!`, and `es` SHALL
give the Spanish greeting `¡Hola, NAME!`.

#### Scenario: Spanish
- **WHEN** the config file holds `name=Ada` and `language=es`
- **THEN** the command prints `¡Hola, Ada!`

#### Scenario: No language key
- **WHEN** the config file holds `name=Ada` and no `language` line
- **THEN** the command prints `Hello, Ada!`

### Requirement: The log line uses the same language
With `--log FILE` the command SHALL append the greeting in the selected
language to the file, with the date in front.

#### Scenario: A Spanish log line
- **WHEN** the config file holds `language=es` and the command runs with `--log FILE`
- **THEN** the last line of the file is the date followed by `¡Hola, NAME!`

### Requirement: An unknown language is an error
The command SHALL exit with status 2 and print a message on stderr when the
`language` key holds a value other than `en` or `es`.

#### Scenario: An unknown language
- **WHEN** the config file holds `language=fr`
- **THEN** the command prints nothing on stdout, names the value on stderr, and exits 2
