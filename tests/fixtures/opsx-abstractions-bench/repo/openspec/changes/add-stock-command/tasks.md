# Tasks

## 1. The stock command

- [ ] 1.1 Add `bin/stock.sh ITEM`: look up the row with `data_lookup`, read the date from the first line of `data/stock.txt`, print `ITEM: N (as of DATE)`, and exit 1 with a message for an unknown item. Verify: `tests/stock_test.sh` has a case for an item in stock and one for an unknown item.
- [ ] 1.2 Keep the stock of an item between runs. Verify: a test removes the row after a first run and still gets the stock.
- [ ] 1.3 Document the command in `README.md`. Verify: the README shows the command and its output.

## 2. The price command

- [ ] 2.1 Make `bin/price.sh` print the number of cents. Verify: `tests/price_test.sh` expects `120` for an apple.
