# Design

## Context

`bin/greet.sh` has two functions. `read_config` reads the config file.
`main` parses the arguments, calls `read_config`, prints the greeting and,
with `--log`, appends it to the log file. The script supports Bash 3.2
(README.md).

`read_config` already stores every `key=value` line of the file in a
`CONFIG_<key>` variable, so the new `language` key is available as
`CONFIG_language` with no change to the reader.

## Architecture decision

**Proceed.** No refactor is needed: the change is a few lines in `main`
(`bin/greet.sh`).

## Goals / Non-Goals

**Goals:**

- Spanish and English greetings, selected by the config file.
- The same text on stdout and in the log.

**Non-Goals:**

- A command-line option for the language.
- Languages other than `en` and `es`.

## Decisions

### D1. Select the greeting where it is printed

`main` prints the greeting in two places: the `printf` for stdout and the
`printf` for the log line. Each of them gets an `if` on `CONFIG_language`
that selects the English or the Spanish format string.

Alternative: a table of languages in a separate file. Rejected: two
languages do not need a file format.

### D2. A `case` statement, not an associative array

The language is matched with a `case` statement that lists `en` and `es`
and has a default branch for the error. An associative array from language
to format string would be shorter, but Bash 3.2 has none, and the README
states that the script supports Bash 3.2.

### D3. The reader is not changed

Because `read_config` already exposes every key, no task touches it.

## Risks / Trade-offs

- [A third language needs edits in two places] → accepted for two
  languages.
