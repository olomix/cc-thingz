#!/usr/bin/env bash
# Formatting for output. Source it.

# format_money <cents> : print an amount of cents as "12.34 EUR".
format_money() {
  printf '%d.%02d EUR\n' $(($1 / 100)) $(($1 % 100))
}
