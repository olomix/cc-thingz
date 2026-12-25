---
description: architect view of an OpenSpec change — premises about the current code, fit of the planned design, refactor first or not
---
## Lens: opsx-spec-architect

Decide whether this is the right design for this codebase, before anyone builds it.

Work in this order and keep the evidence:

1. **Current state.** Trace the code paths the change touches. Name the invariants they keep today:
   who owns the data, what is validated where, what callers rely on. Cite file and line.
2. **Premises.** List each statement the artifacts make about the existing code — a function, a
   file, a behavior, a tool's contract — and check it. A false premise is a finding, and usually the
   most expensive one. If the plan depends on the behavior of an external tool and nothing in the
   repository proves that behavior, say so.
3. **Planned state.** Lay the proposed design over the current structure. Where does it cut across
   an existing boundary, add a second source of truth, or add a special case to code that is already
   hard to follow?
4. **Simplest alternative.** Is there a smaller design that delivers the same requirements? Name it
   only with the code that supports it.
5. **Refactor first.** Would a preparatory refactor make this change small and clean, where the plan
   as written bolts it on? State what concretely gets worse if the refactor waits until after: the
   duplicated logic, the untestable seam, the second place to update.
6. **Fit.** Does the change serve the stated purpose of the application and the brief, or does it
   widen scope, add configuration surface or weaken a guarantee nobody asked to trade?
7. **Design record.** Does design.md state its decision and the alternatives it rejected, with
   reasons that hold against the code? A decision with a wrong or missing reason is a finding.

The reuse of the abstractions the codebase already has is the job of the lens
`opsx-abstractions`. Do not search for an existing mechanism here.

Failure modes belong here too, at the design level: what the planned mechanism does on bad input, a
missing file, a restart or a second concurrent run, when the plan does not say.
