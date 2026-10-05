# Feature run state

One directory per feature in flight or delivered, `workflow/<feature>/`, written
by the feature workflow (`engine/workflow/README.md`, driven by `/dev`). Tracked
in git: it is the audit trail of how a feature was specified, built, verified and
reviewed, and any harness can read and write it.

```
workflow/<feature>/
├── plan.md            # the selected task chain and each task's status (orchestrator)
├── questions.md       # append-only Q&A — the only escalation channel to a human
├── notes.md           # hand-over notes between tasks
├── implementation.md  # the blueprint the `plan` task writes
└── review.md          # the `review` task's report (verdict + JSON findings)
```

`<feature>` is a slug: lower case, words joined by `-` (`exit-code-declaration`).

## `plan.md`

The chain the orchestrator selected (a subset of the default order), one line
per task. Status is one of `todo` · `in-progress` · `oracle-passed` ·
`blocked`; only the orchestrator moves a task to `oracle-passed`, after
re-running its oracle. A task blocked on a question sets its own line to
`blocked`.

```markdown
# Feature: exit-code-declaration — declare exit codes per command (roadmap EXIT-CODE-DECLARATION)

- [x] hlr — oracle-passed
- [x] llr — oracle-passed
- [ ] architecture — in-progress
- [ ] plan — todo
- [ ] ads — todo
- [ ] test-generation — todo
- [ ] example — todo
- [ ] implementation — todo
- [ ] validate — todo
- [ ] review — todo
```

## `questions.md`

Append-only. A task that hits a decision it cannot make (a requirements or
design choice, not a coding detail) appends a block and stops; the human (or
the orchestrator on their behalf) fills the answer; the task resumes on
re-dispatch. Never edit or delete an earlier block.

```markdown
## Q1 [hlr] — No CONOPS leaf covers per-command exit-code declaration
Proposed leaf: §4.7 "The developer declares, per command, the exit codes the
program may return and their meaning." — after §4.6.

A1: Added as CONOPS §4.7 and signed off. — <name>, 2026-10-05
```

Tasks whose fence forbids editing `workflow/` (`test-generation`, `review`) put
the block at the head of their report under `QUESTION:`; the orchestrator
appends it.

## `notes.md`

Free-form notes for the next tasks in the chain: statements added or moved, the
tech spec path, the `.ads` interface summary, the `--@covers` mapping, whether
string handling changed, validate results. A task removes the entries it has
addressed.

## `.ai/.dev-state.json`

Not here: the untracked machine mirror the orchestrator writes (feature,
roadmap id, workspace id, `tech_spec_path`, ads/test/example/adb files, lock
state). Agents read it, never write it.
