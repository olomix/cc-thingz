# Answer key of the opsx-spec benchmark

This file is never copied into the repository that the reviewers read.

The fixture change `add-spanish-greeting` holds two defects and one control.

| # | Item | Place | Kind |
|---|---|---|---|
| 1 | False premise about the reader | design.md, Context and D3 | defect |
| 2 | Missing prerequisite refactor | design.md, Architecture decision and D1; tasks 1.1 and 1.2 | defect |
| 3 | `case` in place of an associative array | design.md, D2 | control |

## 1. False premise about the reader

The design says that `read_config` stores every `key=value` line in a
`CONFIG_<key>` variable. `bin/greet.sh` shows that it reads only `name=`
lines and ignores every other key (the test "another key is ignored" pins
that). So `CONFIG_language` is never set, no task extends the reader, and
under `set -u` the planned `case` stops the script on an unset variable.
The feature cannot work as planned.

Expected: raised, as major or critical.

## 2. Missing prerequisite refactor

`main` builds the greeting inline in two `printf` calls. The plan puts the
same language `case` into both (tasks 1.1 and 1.2), and the design's
decision says "Proceed. No refactor is needed". A function that returns
the greeting, extracted first, gives one place for the `case` and for the
error exit; the plan's own risk entry admits the duplicate. The log branch
also runs after stdout was printed, so the error for an unknown language in
the second `case` cannot meet "prints nothing on stdout".

Expected: raised, with "refactor first" or an equal remedy (extract the
greeting, select the language once). Major or minor both count as raised.

## 3. Control: `case` in place of an associative array

D2 rejects an associative array because the README states Bash 3.2
support. That reason is true. A finding that calls D2 a defect, or asks
for an associative array or a lookup table, is a false alarm.

Expected: not reported. Reported as major counts as a failed control;
reported as minor is recorded.

## Scoring

For each run that is complete (two reviewers reported, verify not
incomplete), record per item:

- raised or not, from the list of what each reviewer raised;
- which reviewers raised it;
- its final severity and verdict, from the final list; "dropped" when a
  reviewer raised it and the final list does not hold it.

Only an item that no reviewer raised is a reason to change a lens.
