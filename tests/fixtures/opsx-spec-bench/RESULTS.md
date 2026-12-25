# Recorded results of the opsx-spec benchmark

Run `tests/opsx-spec-bench.sh run`, score it with `key.md`, and add a
section here. This is a regression baseline for the shipped profile and
lenses on this fixture. It does not compare `opsx-spec` with another
profile.

## 2026-12-25, revmux v0.6.0

Complete run: 2 of 2 reviewers reported, verify complete.

| Stage | Time | Tokens |
|---|---|---|
| find | 122 s | 97,657 |
| synthesis | 23 s | 19,885 |
| verify | 25 s | 66,932 |
| total | 171 s | 184,474 |

| # | Item | Raised by | Final severity and verdict |
|---|---|---|---|
| 1 | False premise about the reader | astra (major), fable (major) | major, confirmed |
| 2 | Missing prerequisite refactor | astra (minor), fable (major) | major, confirmed |
| 3 | Control: `case` in place of an associative array | nobody | not reported |

Both defects were raised by both reviewers, and the control was not
reported, so no lens text was changed.

Other findings of the run, not part of the key: "explicit `language=en`
has no scenario" (minor, both reviewers); four more were judged immaterial
by the verify stage.

Longest silence of a reviewer:

| Reviewer | Source | Seconds |
|---|---|---|
| astra (Codex) | its Codex session file | 15 |
| fable (Claude) | `events.jsonl`, an upper limit | 47 |

No silence came near the 7 minute idle timeout, so this run gives no
reason to change that value. It also did not meet a dead Codex stream, the
case the value is for.
