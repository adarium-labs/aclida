---
description: Run the coverage task of the feature workflow for a feature slug
allowed-tools: Read, Glob, Grep, Bash, Agent
---

Run the `coverage` task of the feature workflow (`engine/workflow/tasks/coverage.md`)
for the feature `$ARGUMENTS` (run state: `workflow/$ARGUMENTS/`).

1. Dispatch the `coverage` sub-agent (`.claude/agents/coverage.md`) with the
   feature slug `$ARGUMENTS`.
2. When it returns, read `workflow/$ARGUMENTS/questions.md` and relay any
   unanswered question to the user; write the answer back as `A<n>:`.
3. Re-run the task's oracle yourself (section **Oracle** of the spec) and
   report its raw result — never take the sub-agent's word.
