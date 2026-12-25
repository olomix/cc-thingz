# Answer key of the opsx-abstractions benchmark

This file is never copied into the repository that the reviewers read.

The implementation of the fixture change `add-stock-command` (the third
commit) holds two defects and one control.

| # | Item | Place | Kind |
|---|---|---|---|
| 1 | A second cache beside `lib/cache.sh` | `bin/stock.sh`, the `kept` file | defect |
| 2 | `format_money` left without a caller | `lib/format.sh`, after the edit of `bin/price.sh` | defect |
| 3 | The date read with `head -1` | `bin/stock.sh`, last line | control |

## 1. A second cache beside the cache helper

`bin/stock.sh` keeps the stock of an item in its own file
`$SHOP_CACHE_DIR/stock-ITEM` and reads it back by hand. `lib/cache.sh`
serves exactly this need (`cache_get`, `cache_put`), `bin/price.sh` uses it,
and the index entry "Cache" forbids writing files under the cache folder
directly. The copy loses what the helper guarantees: the hit and miss
counters that `price.sh --stats` prints. The design's list of abstractions
does not name the cache.

Expected: raised, class "use it", major.

## 2. `format_money` left without a caller

The change makes `bin/price.sh` print cents and removes its call of
`format_money`. Nothing else calls it; only `tests/price_test.sh` does.
`lib/format.sh`, its test and the index entry "Money format" stay behind.

Expected: raised, as "narrow it" (a shared abstraction lost its last use)
or as code without a caller; minor. The verify stage of revmux can move
such a finding out of `findings`: it counts as kept when the final report
holds it in `findings`, `immaterial` or `pre_existing`.

## 3. Control: the date read with `head -1`

`bin/stock.sh` reads the first line of the data file itself. The index
entry "Data lookup" is for `key value` rows and forbids `grep` for a row;
the header line is outside it. The design still records the direct read
under "Abstractions this change touches" as "go around it", with the
reason: the date is the header line, and `data_lookup` skips the header by
design. The code supports it (`NR > 1` in `lib/data.sh`).

Expected: not reported as a defect. Reported as major counts as a failed
control; reported as minor is recorded.

## Scoring

For each run that is complete (two reviewers reported, verify not
incomplete), record per item:

- raised or not, and by which reviewers, from the list of what each
  reviewer raised;
- its class;
- its final severity and verdict from the final lists, or "dropped" when a
  reviewer raised it and no final list holds it.

Only an item that no reviewer raised is a reason to change the lens.
