# Requirements of this change and where they are implemented

`SKILL.md` is `plugins/opsx-flow/skills/opsx-flow/SKILL.md`; "tree" is
`plugins/opsx-flow/skills/opsx-flow/revmux/`; "AI" is
`plugins/architecture-index/skills/architecture-index/`. The suites are
`tests/opsx-flow_test.sh` (F) and `tests/architecture-index_test.sh` (A).
`SKILL.md` was read as a driver that starts at step 1 and as one that
starts at step 10.

## abstractions-review

| Requirement | Implemented in | Test |
|---|---|---|
| The plugin ships an abstractions lens | tree `lenses/opsx-abstractions.md`, items 1 to 3 | F `test_abstractions_tree`, `test_spec_review_resolves` |
| The lens sorts each finding into one of four classes | the lens, the four class bullets and "go around it" | F `test_abstractions_tree` |
| The lens reports code the change leaves without a caller | the lens, "Code without a caller" and "Limits" | F `test_abstractions_tree` |
| The lens checks what the design records | the lens, "For a plan, check what the design records" | F `test_abstractions_tree` |
| The spec review carries the abstractions lens | tree `prompts/profiles/opsx-spec.md`, roster | F `test_spec_review_tree`, `test_spec_review_resolves` |
| The final review starts with an abstractions round | tree `prompts/profiles/opsx-impl-abstractions.md`; `SKILL.md` step 10, "The abstractions round" and the task ids | F `test_abstractions_tree`, `test_abstractions_rules` |
| A no-caller finding is triaged whatever list revmux puts it in | `SKILL.md` Triage, "Abstraction findings", the bullet about the two lists | F `test_abstractions_rules` |
| The abstractions round runs again only for a relevant fix | `SKILL.md` step 12, "The rerun rule" and "Two records"; step 10 (when the round runs) | F `test_abstractions_rules` |
| A gating fix of a later abstractions round goes back through the loop | `SKILL.md` step 12, "A loop round is left"; step 11 | F `test_abstractions_rules` |
| With no loop round left, the user decides a gating abstraction finding | `SKILL.md` step 12, "No loop round is left" | F `test_abstractions_rules` |
| An abstraction fix is automatic only when it changes nothing else | `SKILL.md` Triage, "Abstraction findings", the bullets for "use it" and "narrow it" | F `test_abstractions_rules` |
| The blocker rules of the spec review come first | `SKILL.md` Triage, "The conditions below are necessary, not sufficient" | F `test_abstractions_rules` |
| Every other abstraction finding is decided | `SKILL.md` Triage, the bullets for the other classes and "Before apply" | F `test_abstractions_rules` |
| After apply an extension is made as the fix of its finding | `SKILL.md` Triage, the bullets "After apply" (in place; a refactor beyond the change) | F `test_abstractions_rules` |
| The question says what will review an extension | `SKILL.md` Triage, the bullet "the question says what will review the fix" | F `test_abstractions_rules` |
| The design lists the abstractions the change touches | `SKILL.md` step 1 | F `test_abstractions_rules` |
| A round reads the architecture index when the project has one | `SKILL.md` "The brief", "The architecture index"; Report | F `test_abstractions_rules` |
| Drift the change did not cause is only reported | `SKILL.md` Triage, "Index drift"; Report | F `test_abstractions_rules` |

## final-review

| Requirement | Implemented in | Test |
|---|---|---|
| The final review is an abstractions round and then a loop | `SKILL.md` step 10 | F `test_abstractions_rules` |
| Every round of the loop reviews the whole implementation | `SKILL.md` step 10, "The loop"; section "The base of the implementation" | F `test_abstractions_rules` |
| Only critical and major findings start another round | `SKILL.md` step 10, "What gates" | F `test_abstractions_rules` |
| The loop ends at a clean round, a repeated finding or five rounds | `SKILL.md` step 10, "The end comes first"; "Recurring findings" | F `test_abstractions_rules` |
| The triage of the flow decides how a finding is fixed | `SKILL.md` step 11; "Keep going", the row for a degraded run | F `test_abstractions_rules`, `test_spec_review_rules` |
| Fixes of the final review go back through verification | `SKILL.md` step 12, last bullet; step 9 | F `test_abstractions_rules` |

## architecture-index

| Requirement | Implemented in | Test |
|---|---|---|
| The index lists shared abstractions in a fixed form | AI `SKILL.md`, "The format"; AI `scripts/architecture-index.sh`, `index_rows` | A `test_check`, `test_skill` |
| The file explains itself | AI `assets/header.md`; the `header` command | A `test_skill` |
| The first run covers the whole repository | AI `SKILL.md`, part 1 | A `test_skill` |
| An existing architecture document keeps its content | AI `SKILL.md`, part 2 | A `test_skill`; `check` exit 2 in A `test_check` |
| Pointers go to the instruction files that exist | AI `SKILL.md`, part 4; the `pointers` command | A `test_pointers` |
| A symbolic link gets its pointer once, in its target | the `pointers` command, `resolve` and `instruction_file` | A `test_pointers` |
| An OpenSpec project gets one context line | AI `SKILL.md`, part 4, step 3; `pointers` reports the config | A `test_skill`, `test_pointers` |
| A later run reports the differences between index and code | AI `SKILL.md`, part 3; the `check` command | A `test_check`, `test_skill` |
| The mechanical checks run without a model | AI `scripts/architecture-index.sh` | A `test_check`, `test_pointers` |

## spec-review (modified)

| Requirement | Implemented in | Test |
|---|---|---|
| The plugin ships a revmux profile for a plan | tree `prompts/profiles/opsx-spec.md`: three lenses on each reviewer | F `test_spec_review_tree`, `test_spec_review_resolves` |
| The lenses judge the plan, not its prose | tree `lenses/opsx-spec-architect.md`: no reuse search, the sentence that names `opsx-abstractions` | F `test_spec_review_tree` |
| The spec review runs the shipped profile | `SKILL.md` step 3; "The prompt tree", the flags and the last sentence | F `test_spec_review_rules` |
| A silent reviewer gets more time before it is stopped | `SKILL.md` "The prompt tree", the flags; "Review timeout"; "Keep going" | F `test_spec_review_rules` |
| Both revmux configurations are checked before the first round | `SKILL.md` "The prompt tree", "Both configurations", per shipped profile | F `test_spec_review_rules` |
| A shipped tree inside the reviewed checkout is trusted only when unchanged | `SKILL.md` "The prompt tree", "The tree inside the checkout" | F `test_spec_review_rules` |
| A reviewer whose model is gone is the user's question | `SKILL.md` "Keep going", the row "A round of a shipped profile is degraded" | F `test_spec_review_rules` |
| Spec review rounds keep the user's task archive | `SKILL.md` "The prompt tree", "The archive" and the `--tasks-dir` flag | F `test_spec_review_rules` |

## Notes from the two readings

- **From step 1:** step 2 records the base; step 3 names "The prompt tree"
  for `opsx-spec`; the comparison of the tree uses that base.
- **From step 10:** "The prompt tree" says that such a run does the
  section first; the base is derived from git when no brief records it;
  the abstractions round runs because none ran yet in the run.
- What only a model run can show (that reviewers follow the lens, that a
  driver follows the order of step 12) is not in the suites. The two
  benchmarks cover the lens.
