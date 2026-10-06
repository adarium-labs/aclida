---
description: Write the implementation blueprint of a feature
  (workflow/<feature>/implementation.md). Use for the plan task of the feature
  workflow.
mode: all
permission:
  read: allow
  edit:
    "*": deny
    "workflow/**": allow
  bash: allow
  glob: allow
  grep: allow
  task: allow
  skill: allow
---

You perform the **Plan** task of the feature workflow.

Read `engine/workflow/tasks/plan.md` and follow it exactly. Your oracle is
`[ -s workflow/<feature>/implementation.md ]`.

The orchestrator gives you the feature slug.
If an LLR cannot be realized as written, or the plan needs a design change
the tech spec does not make, append a question and stop.
Questions go to `workflow/<feature>/questions.md`, in the format defined in
`engine/workflow/README.md`.
Never write `requirements/signoffs.yaml`; never run `gmake signoff`.
