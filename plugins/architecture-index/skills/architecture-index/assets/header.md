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

