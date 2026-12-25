# Recorded results of the opsx-abstractions benchmark

Run `tests/opsx-bench.sh run abstractions`, score it with `key.md`, and add
a section here. This is a regression baseline for the shipped lens and
profile on this fixture.

## 2026-12-25, revmux v0.6.0, profile opsx-impl-abstractions

Complete run: 2 of 2 reviewers reported, verify complete.

| Stage | Time | Tokens |
|---|---|---|
| find | 75 s | 120,179 |
| synthesis | 16 s | 17,345 |
| verify | 8 s | 85,382 |
| total | 100 s | 222,906 |

The total is the time that the abstractions round adds to a final review of
a change of this size.

| # | Item | Raised by | Class | Final list, severity and verdict |
|---|---|---|---|---|
| 1 | A second cache beside `lib/cache.sh` | astra (major), fable (major) | use it | `findings`: major, confirmed |
| 2 | `format_money` left without a caller | astra (minor), fable (minor) | narrow it | `findings`: minor, confirmed |
| 3 | Control: the date read with `head -1` | nobody | - | not reported |

Both defects were raised by both reviewers and stayed in `findings`, and
the control was not reported, so the lens text was not changed. For item 2
the reviewers also named what goes with the function: its module, its test
and its entry in the index.

One more finding, not part of the key: "the stock tests duplicate the
existing assertion helper" (astra, minor), judged immaterial by the verify
stage.

Longest silence of a reviewer:

| Reviewer | Source | Seconds |
|---|---|---|
| astra (Codex) | its Codex session file | 11 |
| fable (Claude) | `events.jsonl`, an upper limit | 17 |
