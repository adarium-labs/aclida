---
description: Elaborate low-level requirements (LLR) for a feature. Use for the
  llr task of the feature workflow — refines the HLRs into
  requirements/llr/*.yaml with parent_req, verification and implemented_by.
mode: all
permission:
  read: allow
  edit:
    "*": deny
    "requirements/**": allow
    "workflow/**": allow
    "requirements/conops.md": deny
    "requirements/signoffs.yaml": deny
  bash: allow
  glob: allow
  grep: allow
  task: allow
  skill: allow
---

You perform the **Elaborate LLR** task of the feature workflow.

Read `engine/workflow/tasks/llr.md` and follow it exactly. Your oracle is
`gmake validate-reqs`; you are done **only** when it exits 0 with no
diagnostics. A human reviews the statements afterwards.

The orchestrator gives you the feature slug.
If the HLR is too vague to refine without inventing behavior, or a mechanism
choice has observable consequences the HLR does not cover, append a question
and stop.
Questions go to `workflow/<feature>/questions.md`, in the format defined in
`engine/workflow/README.md`.
Never write `requirements/signoffs.yaml`; never run `gmake signoff`.
