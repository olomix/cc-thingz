# Architecture index

This file lists the shared abstractions and patterns of this project. Use
it to find what exists before you write something new.

## How to use it

- Before you add code for a common need (cache, configuration, logging,
  metrics, HTTP, storage, retries), look here. If an entry covers the need,
  use it.
- If an entry almost fits, extend it. Do not write a second mechanism
  beside it.
- If you must go around an entry, write the reason where a reviewer sees
  it: in the design or in the pull request.

## When to change it

Change it in the same commit that:

- adds a shared abstraction or pattern;
- changes what an entry is for, or where it is;
- removes an entry, or removes the last use of a part of one.

## What belongs here

Only code that more than one part of the project uses, or must use. Each
entry has a name, a location and a rule of one or two sentences. No
history, no design discussion, no step-by-step guides.

## Index

### Cache
- Location: `lib/cache.sh`
- Use for: every value a command keeps between runs. It counts hits and misses.
- Rule: Do not write files under the cache folder directly. Use `cache_get` and `cache_put`.

### Data lookup
- Location: `lib/data.sh`
- Use for: reading a `key value` row of a data file. It skips the header line and rejects a key that is not a plain word.
- Rule: Do not `grep` a data file for a row.

### Money format
- Location: `lib/format.sh`
- Use for: printing an amount of cents as a price.
- Rule: Do not format prices by hand.
