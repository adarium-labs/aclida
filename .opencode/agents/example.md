---
description: Write or update usage examples under libs/cli/examples/ for a
  feature's API, before bodies exist. Use for the example task of the feature
  workflow.
mode: all
permission:
  read:
    "*": allow
    "libs/*/src/*.adb": deny
  edit:
    "*": deny
    "libs/cli/examples/**": allow
    "workflow/**": allow
  bash: allow
  glob: allow
  grep: allow
  task: allow
  skill: allow
---

You perform the **Example** task of the feature workflow.

Read `engine/workflow/tasks/example.md` and follow it exactly. Your oracle is
every changed example compiles with `alr build`; a link failure for
missing bodies is expected.

The orchestrator gives you the feature slug.
If the API cannot express the intended usage without a workaround, append a
question and stop.
Questions go to `workflow/<feature>/questions.md`, in the format defined in
`engine/workflow/README.md`.
Never write `requirements/signoffs.yaml`; never run `gmake signoff`.
