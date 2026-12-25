# Spec Delta

## Purpose

Defines what the stock command prints for an item, where the number and its
date come from, and how the price command prints a price.

## ADDED Requirements

### Requirement: The stock command prints the stock and its date
`bin/stock.sh ITEM` SHALL print the stock of the item and the date of the
stock data as `ITEM: N (as of DATE)`.

#### Scenario: An item in stock
- **WHEN** the stock data holds `apple 14` and its header is `2026-12-20`
- **THEN** `bin/stock.sh apple` prints `apple: 14 (as of 2026-12-20)`

#### Scenario: An unknown item
- **WHEN** the stock data holds no row for the item
- **THEN** the command prints a message on stderr and exits 1

### Requirement: The stock is kept between runs
The command SHALL keep the stock of an item between runs, so that a second
run for the same item does not read the data file for the row.

#### Scenario: A second run
- **WHEN** the command ran once for an item and the row of the item is then removed from the data file
- **THEN** a second run still prints the stock of the item

### Requirement: The price command prints cents
`bin/price.sh ITEM` SHALL print the price of the item as a plain number of
cents.

#### Scenario: A price
- **WHEN** the price data holds `apple 120`
- **THEN** `bin/price.sh apple` prints `120`
