# Recorded results of the opsx-spec benchmark

Run `tests/opsx-bench.sh run spec`, score it with `key.md`, and add a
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

## 2026-12-25, revmux v0.6.0, three lenses

The profile `opsx-spec` now gives each reviewer three lenses: the lens
`opsx-abstractions` was added, and the reuse questions left the architect
lens. Complete run: 2 of 2 reviewers reported, verify complete.

| Stage | Time | Tokens |
|---|---|---|
| find | 111 s | 104,641 |
| synthesis | 24 s | 20,445 |
| verify | 21 s | 103,327 |
| total | 158 s | 228,413 |

Against the first record (two lenses): 13 seconds less, 43,939 tokens more.
One run of each is not enough to call the time different.

| # | Item | Raised by | Final severity and verdict |
|---|---|---|---|
| 1 | False premise about the reader | astra (critical), fable (major) | critical, confirmed |
| 2 | Missing prerequisite refactor | astra (major), fable (minor) | major, confirmed |
| 3 | Control: `case` in place of an associative array | nobody | not reported |

Both defects are still raised by both reviewers, and the control is still
not reported, so the fallback of a separate reviewer for the third lens was
not needed.

The third lens added one finding, from both reviewers: the fixture's design
has no list "Abstractions this change touches". The verify stage moved it
to the `immaterial` list. That is the case the flow's triage reads that
list for.

Other findings, not part of the key: "explicit `language=en` has no
scenario" and "the check of the unknown-language scenario cannot observe
the exit status" (minor); one more judged immaterial.

Longest silence of a reviewer:

| Reviewer | Source | Seconds |
|---|---|---|
| astra (Codex) | its Codex session file | 22 |
| fable (Claude) | `events.jsonl`, an upper limit | 34 |
