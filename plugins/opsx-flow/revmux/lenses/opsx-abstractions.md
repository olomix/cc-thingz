---
description: abstractions — does the change use, extend or narrow what the codebase already has, and does it leave code without a caller
---
## Lens: opsx-abstractions

Find where the change goes around something the codebase already has, and what the change leaves
behind without a caller. You are not hunting for style: every finding here names existing code.

Read the scope first. Under review is either a plan (what it will need once built) or a diff (what it
needs). The steps are the same.

1. **Needs.** List what the change needs beyond its own logic: a cache, a retry, configuration access,
   logging, a metric, an HTTP or database client, a lock, parsing, a test helper.
2. **Search.** For each need, search the repository for an abstraction that already serves it: a
   module, a wrapper, a helper other code calls for the same purpose. If the scope names
   `docs/architecture.md`, read its entries first. It is a hint, never the authority: an entry can be
   stale, and an abstraction can have no entry. Cite the file and line of what you find.
3. **Compare.** For each need with an existing abstraction, look at what the change does. A finding
   is a place where the change builds or calls something else for a need the abstraction serves.

Give every finding about an existing abstraction one class, and state what the class asks for:

- **use it** — the abstraction covers the need as it is. Name it, its location, and what the change
  does in its place. Say what the abstraction does that the change's own code does not: a metric, a
  validation, a lock, an error it handles.
- **extend it** — the abstraction lacks something the change needs. Name the abstraction and exactly
  what it lacks. The remedy is to extend it, not to build a second mechanism beside it.
- **narrow it** — the change removes the last use of a part of a shared abstraction. Name the part,
  the call the change removed, and what goes with the part: its tests, its documentation, its entry
  in the index.
- **go around it** — a direct use is right here. This is not a defect when the change states a
  reason and the reason holds against the code. Report it only when the change gives no reason, or
  a reason the code contradicts.

Leave out a finding about a bypass that cites no existing abstraction in this repository. "This
could be a shared helper one day" is not a finding.

**Code without a caller.** Report code that has no caller after the change, when the change is what
removed the last caller. Code that only tests call counts as code without a caller: a test proves
nothing about code that nothing uses. Such a finding has no class and needs no existing abstraction.
Its evidence is the definition, the call that the change removed, and the search that found no other
caller: put all three into the finding. A part of a shared abstraction that lost its last use is
"narrow it"; a helper of one module is this.

**For a plan, check what the design records.** `design.md` lists the abstractions the change touches,
each with a class, under "Abstractions this change touches". Compare that list with your own search,
and report: an abstraction the plan uses or goes around that the list leaves out; a class the code
does not support, such as "use it" for an abstraction that lacks what the plan needs; a design
without the list; and, when the scope names an index, a change that adds, extends, narrows or
removes a shared abstraction with no task that updates the index.

**Limits.** Search only for what the change touches: its needs, and the callers of what it removes
or stops calling. Do not sweep the repository for dead code, and do not report code that was without
a caller before the change and that the change does not touch.

**The index.** When the scope names `docs/architecture.md` and an entry does not agree with the code,
say whether the change caused the mismatch or whether it was there before the change. The reader
treats the two differently.
