# Proposal

## Why

The shop staff ask how many pieces of an item are in stock, and from which
day that number is. Today only the price can be printed.

## What Changes

- A new command `bin/stock.sh ITEM` prints the stock of an item and the date
  of the stock data: `apple: 14 (as of 2026-12-20)`.
- The stock of an item is kept between runs, as prices are.
- `bin/price.sh` prints the plain number of cents, so that both commands
  print numbers a script can read.

## Capabilities

### New Capabilities

- `stock`: what the stock command prints, where it reads it from, and how
  the price command prints a price.

### Modified Capabilities

None.

## Impact

- New `bin/stock.sh`; `bin/price.sh`; `tests/`; `README.md`.
