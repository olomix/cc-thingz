# shop

Small commands over the data files of a shop.

```
bin/price.sh ITEM     print the price of an item, in cents
bin/stock.sh ITEM     print the stock of an item: `apple: 14 (as of 2026-12-20)`
```

Data files are in `data/`. The first line of a data file is a header with
the date of the data; the other lines are `key value` rows.

Looking up a row is slow on the real data, so commands cache what they
looked up. `lib/cache.sh` is the cache: it keeps values in `$SHOP_CACHE_DIR`
(by default `.cache/`) and counts hits and misses, which `bin/price.sh
--stats` prints.

Shared code is listed in `docs/architecture.md`.

The scripts run under Bash 3.2. Run the tests with `tests/price_test.sh` and `tests/stock_test.sh`.
