# Design

## Context

`bin/price.sh` looks up a row with `data_lookup` (`lib/data.sh`), keeps the
result between runs, and prints it with `format_money` (`lib/format.sh`).
The first line of a data file is a header with the date of the data;
`data_lookup` skips it and returns `key value` rows only.

## Architecture decision

**Proceed.** The new command follows the shape of `bin/price.sh`. No
refactor is needed.

## Abstractions this change touches

| Abstraction | Location | Class |
|---|---|---|
| Data lookup | `lib/data.sh` | use it, for the row of the item |
| Data lookup | `lib/data.sh` | go around it, for the date: the date is the header line, and `data_lookup` skips the header by design (`NR > 1`). The command reads it with `head -1`. |

## Decisions

### D1. The stock row comes from `data_lookup`

`bin/stock.sh` calls `data_lookup data/stock.txt ITEM`.

### D2. The date is read directly

The date of the data is the first line of `data/stock.txt`. `data_lookup`
never returns it, so the command reads the first line itself.

### D3. The stock is kept between runs

The command keeps the looked-up stock of an item in a file in the cache
folder and reads that file on the next run.

### D4. The price command prints cents

`bin/price.sh` prints the number of cents and no longer formats it.
