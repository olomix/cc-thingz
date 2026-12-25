# Proposal

## Why

Users with a Spanish-speaking audience ask for a Spanish greeting. Today the
command prints English only.

## What Changes

- A new config key `language` selects the greeting: `en` (the default) or
  `es`.
- With `language=es` the command prints `¡Hola, NAME!`, on stdout and in the
  log line.
- An unknown language is an error: the command prints a message on stderr
  and exits 2.

## Capabilities

### New Capabilities

- `greeting`: the text the command prints and logs, and how the config file
  selects it.

### Modified Capabilities

None.

## Impact

- `bin/greet.sh`: `main`.
- `tests/greet_test.sh`: new cases.
- `README.md`: the `language` key.
