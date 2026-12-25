# Requirements of `spec-review` and where they are implemented

`SKILL.md` is `plugins/opsx-flow/skills/opsx-flow/SKILL.md`; "tree" is
`plugins/opsx-flow/skills/opsx-flow/revmux/`. The text was read three
times: as a driver that starts at step 1, at step 3 and at step 6.

| Requirement | Implemented in | Suite check |
|---|---|---|
| The plugin ships a revmux profile for a plan | tree: `prompts/profiles/opsx-spec.md` (front matter), `lenses/` | `test_spec_review_tree`, `test_spec_review_resolves` |
| The reviewers are told to change nothing | the profile body, paragraph "This review is **read-only**" | `test_spec_review_tree` (read-only, shell redirect, tests/builds/linters) |
| The lenses judge the plan, not its prose | `lenses/opsx-spec-architect.md` items 2, 4 and 5; `lenses/opsx-spec-coherence.md`; profile body "Do not report wording, section order, task numbering" | `test_spec_review_tree` |
| The spec review runs the shipped profile | `SKILL.md` step 3, "The prompt tree" and "In every round of this step" | `test_spec_review_rules` (profile, tree path, nothing copied, step 10 gets neither flag) |
| Spec review rounds keep the user's task archive | `SKILL.md` step 3, "The archive" and the `--tasks-dir` sentence with the `preflight.sh` exception | `test_spec_review_rules` |
| Both revmux configurations are checked before the first round | `SKILL.md` step 3, "Both configurations"; "Keep going" row "The configuration check of step 3 fails" | `test_spec_review_rules`; the broken project copy in `test_spec_review_resolves` |
| A shipped tree inside the reviewed checkout is trusted only when unchanged | `SKILL.md` step 3, "The prompt tree" | `test_spec_review_rules` (comparison command, both outcomes, the merge-base condition) |
| The design records an architecture decision | `SKILL.md` step 1 | `test_spec_review_rules` |
| A run that starts at the spec review gets the same decision | `SKILL.md` step 3, "The decision" | `test_spec_review_rules` (content test, other heading, creation command, refactor question) |
| The artifacts pass strict validation before they are reviewed or applied | `SKILL.md` section "Validation"; the command in steps 3, 6, 10 and 11; "Validate" in steps 4 and 8 and in Council step 7 | `test_spec_review_rules` |
| Artifact fixes of the spec review keep the artifacts coherent | `SKILL.md` Overview (the confirmation paragraph); Triage, "Artifact fixes" | `test_spec_review_rules` |
| Findings with one failure are triaged once | `SKILL.md` Triage, the paragraph "Findings that name the same failure and the same remedy" | `test_spec_review_rules` |
| The scope of a round names the brief and the decision | `SKILL.md` "The brief", last paragraph | `test_spec_review_rules` |
| The spec review loop is capped | `SKILL.md` step 5; Overview note; "Keep going" row "A revmux run is degraded"; Report | `test_spec_review_rules` |
| A reviewer whose model is gone is the user's question | `SKILL.md` "Keep going", row "A spec review round is degraded" | `test_spec_review_rules` |
| A silent reviewer gets more time before it is stopped | `SKILL.md` step 3 (`--idle-timeout=7m`); "Review timeout"; "Keep going" row "…because a reviewer stalled" | `test_spec_review_rules` |
| A blocker of the recheck is decided, never fixed on the spot | `SKILL.md` step 4; Triage, "Blockers of a recheck"; "Recurring findings"; Council step 1; `council-rules.md`, `CUSTOM` | `test_spec_review_rules` |
| A decision can ask for one last review round | `SKILL.md` step 5, last bullet | `test_spec_review_rules` |

## Notes from the three readings

- **From step 1:** the decision reaches `design.md` through the argument of
  `openspec-propose`; the entry check of step 3 then finds it and edits
  nothing.
- **From step 3:** the order is decision, validation, prompt tree, archive,
  both configurations. The decision is committed before the first round, so
  the round's scope can name its section.
- **From step 6:** the first action is strict validation. Nothing of step 3
  runs, so no revmux check is made before the final review, as before this
  change.
- Checks that only a model run can make (that the reviewers follow the
  lens text, that a decision's sequel is honoured) are not in the suite.
  The benchmark covers the first of them.
