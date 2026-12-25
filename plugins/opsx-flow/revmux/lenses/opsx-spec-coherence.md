---
description: coherence of an OpenSpec change — brief, proposal, specs, design and tasks agree and every requirement is delivered, testable and documented
---
## Lens: opsx-spec-coherence

Check that the artifacts form one plan an implementer can execute without guessing.

- **Brief to artifacts.** Every agreed item in the brief has a requirement, a design decision where
  one is needed, and a task. Nothing in the artifacts goes beyond the brief without saying so.
- **Requirement to scenario.** Every requirement has a scenario that exercises it, and the scenario
  can be checked with the means this project has. Name a requirement or clause with none.
- **Scenario to task.** Every scenario has a task that adds its check, and that check would fail if
  the behavior were wrong. An existing check counts when the artifact cites it and it does observe
  the scenario. A check that passes for the wrong reason is a finding.
- **Task order.** A task does not depend on the result of a later task.
- **Contradictions.** Two artifacts that state different behavior, names, paths or defaults. Report
  the pair and which one the code supports. Different words for the same thing are not a finding.
- **Documentation.** Every user-visible change — a flag, a file, a default, a message, a changed
  guarantee — has a task that updates the README or other user documentation, and that task does not
  promise more than the specs deliver. Every existing document the change makes stale is named in a
  task.
- **Verification that cannot work.** A manual or automated check in the tasks that cannot observe
  what it claims to verify in the environment the task describes.
