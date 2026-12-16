# Feature workflow

This directory is part of *the engine*: tool-agnostic definitions for driving a
feature through a fixed, auditable process. It is the single source of truth
for the workflow — Claude Code (`.claude/agents/<task>.md`), Codex
(`.codex/agents/<task>.toml`) and OpenCode (`.opencode/agents/<task>.md`) reach
the same specs here through thin wrappers, and each task has a `/<task>`
command in `.claude/commands/` and `.opencode/commands/`. `/dev` drives the
chain.

A **feature** is added as a succession of **Tasks**. Each task has:

- a **spec** in [`tasks/`](tasks/) — **Purpose / Inputs / Outputs / Procedure /
  Oracle / Escalation / Paseo dispatch**;
- an **oracle** — mechanical commands whose success *is* the definition of
  "done". A task is complete only when its oracle passes. Nothing else counts.

`tools/check_workflow.sh` (`gmake check-workflow`) checks this surface: every
task has its spec sections and its three wrappers and two commands, the `/dev`
twins carry the same body, every cited `gmake` target exists.

## Task types and default order

```
hlr ─▶ llr ─▶ architecture ─▶ plan ─▶ ads ─▶ test-generation ─▶ example ─▶ implementation ─▶ [prove] ─▶ [coverage] ─▶ validate ─▶ review
```

Unlike the upstream foundry chain, tests are derived from the LLRs and the
`.ads` contracts **before any body exists** (`test-generation` precedes
`implementation`; its run is expected red). A feature uses **only the subset it
needs** — a requirements clarification may run `hlr` + `llr` alone, a proof
strengthening `prove` + `validate`, a coverage closure `coverage` + `validate`.

| # | Task | Spec | Oracle | Human gate |
|---|------|------|--------|------------|
| 1 | hlr | [`tasks/hlr.md`](tasks/hlr.md) | `gmake validate-reqs TRACE_LAYERS=CONOPS,HLR` | — (CONOPS-coverage rule may block) |
| 2 | llr | [`tasks/llr.md`](tasks/llr.md) | `gmake validate-reqs` | the human reviews the statements |
| 3 | architecture | [`tasks/architecture.md`](tasks/architecture.md) | `docs/tech-specs/<slug>.md` exists and `gmake build` | design approval |
| 4 | plan | [`tasks/plan.md`](tasks/plan.md) | `[ -s workflow/<feature>/implementation.md ]` | — |
| 5 | ads | [`tasks/ads.md`](tasks/ads.md) | the crate's specs compile (`alr build`, bodies absent) and `gmake trace-check-code` | checkpoint: interface summary |
| 6 | test-generation | [`tasks/test-generation.md`](tasks/test-generation.md) | tests compile and `gmake trace-check`; run expected red | — |
| 7 | example | [`tasks/example.md`](tasks/example.md) | examples compile, link failure expected | checkpoint: API usability |
| 8 | implementation | [`tasks/implementation.md`](tasks/implementation.md) | `gmake test` and `gmake trace-check-code` | — |
| 9 | prove (optional) | [`tasks/prove.md`](tasks/prove.md) | `gmake prove` and `gmake trace-check-proof`, no escape hatch | — |
| 10 | coverage (optional) | [`tasks/coverage.md`](tasks/coverage.md) | `gmake all-coverage`, `gmake check-coverage COVERAGE_FILES="<feature files>"` and `gmake trace-check` | — |
| 11 | validate | [`tasks/validate.md`](tasks/validate.md) | `gmake format` leaves the tree clean, `gmake build`, `gmake test`, `gmake e2e`, `gmake trace-check`, `gmake report` | merge decision |
| 12 | review | [`tasks/review.md`](tasks/review.md) | fresh-context verdict `SHIPS`, findings P0–P3 in JSON v1 | merge decision |

The coverage task measures with GNATcoverage (`gmake all-coverage`, stmt+mcdc
over `COVERAGE_CRATES`) and gates on the feature's own files
(`gmake check-coverage COVERAGE_FILES=…`): the repository-wide violation count
is not one feature's to close. `libs/cli/scripts/run_coverage.sh` remains a
manual gcov tool outside the workflow.

## Orchestration

The workflow is driven by a **main (orchestrating) session**, human-in-the-loop
(`/dev`). There is no orchestration engine — the loop is:

1. Slugify the feature and create its run directory `workflow/<feature>/`
   (format: [`workflow/README.md`](../../workflow/README.md)).
2. Write `workflow/<feature>/plan.md` — the selected chain, one status line per
   task — and mirror it in `.ai/.dev-state.json` (orchestrator-only).
3. For each task, in order:
   1. Dispatch the matching sub-agent (task `hlr` → agent `hlr`, etc.), passing
      the feature slug. Under Paseo, follow the task's **Paseo dispatch**
      section; otherwise use the harness's own sub-agent mechanism.
   2. Wait for its completion notification; do not poll. A gate runner waits for its detached gate
      itself ([`runner.md`](runner.md) § WAIT). A runner report headed `HANDOFF: run <id>` means the
      gate still runs: give the same run id to a fresh runner, which resumes the wait; never relaunch.
   3. Read `workflow/<feature>/questions.md`. An unanswered question goes to the
      human; write the answer back as `A<n>:` and re-dispatch so the agent
      resumes. `test-generation` and `review` cannot edit `workflow/`: they put
      their question at the head of their report under `QUESTION:`, and you
      append it.
   4. **Verify the oracle independently** and read the raw output: fast checks
      (`validate-reqs`, `trace-check`, file existence) yourself; heavy gates
      (build, test, e2e, prove, coverage) through a fresh runner agent that
      edits no source and reports the exit codes and the commit hash, using
      the packet in [`runner.md`](runner.md); the `closing` preset goes through
      the same packet. Advance only when it passes; never take the agent's word.
   5. Update the task's status in `plan.md`; respect the task's human gate.
4. The feature is done when every task in the chain is `oracle-passed`; then
   present `gmake report` (the verification report, `reports/report/`).

### Paseo model

- `hlr`, `llr`, `architecture`, `plan` run in the orchestrator's workspace and end
  with a commit of `requirements/`, `docs/` and `workflow/<feature>/`.
- Then ONE feature worktree workspace is created (`create_workspace`,
  `isolation: "worktree"`, `mode: "branch-off"`, `baseBranch: "origin/main"`);
  `ads` through `review` all run in it, each seeing the previous task's commit.
- Each agent: `create_agent` with the profile the spec names, `title:
  "[<task>] <feature>"`, `notifyOnFinish: true`, and a prompt carrying the slug,
  the ids and paths from the run state and the spec path — never the
  orchestrator conversation.
- Profiles (`list_profiles`, read each profile's notes): `quotidien` for hlr,
  llr, architecture, plan, prove; `codeur-pi` for ads, test-generation, example,
  implementation, coverage, validate (`codeur-omp` as the fallback for fine-grained edit
  trouble); `reviewer-pi` for review. An unavailable profile: announce the
  fallback chosen through `list_providers` / `list_models` — never silently
  pick a frontier model.
- Pi/omp have no permission system: the spec's DO NOT list, the fresh context,
  the `.ai/.impl-lock` discipline and the review are the guards.
- Merge after `review` ships and the human decides; archive the workspace.

## Run state

Per feature, under `workflow/<feature>/`, tracked in git (auditable, any CLI can
read and write it): `plan.md` (chain and statuses), `questions.md` (the only
escalation channel), `notes.md` (hand-over between tasks), plus
`implementation.md` (the `plan` task's blueprint) and `review.md` (the review
report). Formats: [`workflow/README.md`](../../workflow/README.md).

`.ai/.dev-state.json` (untracked) is the machine mirror the orchestrator writes:
feature, roadmap id, workspace id, `tech_spec_path`, ads/test/example/adb files,
lock state. Agents read it, never write it. `.ai/.impl-lock` exists only during
`implementation`.

## What the workflow MAY NOT touch

`requirements/signoffs.yaml` records that a *human* read the items no tool can
check — the trace waivers, the derived requirements and the CONOPS. Running
`gmake signoff` is FORBIDDEN to agents and to the orchestrator acting on its
own. Writing `signoffs.yaml` directly is FORBIDDEN. Extending
`requirements/conops.md` is a human act too (the `hlr` task proposes, a human
writes and signs).

## Adding or changing a task type

Edit the spec here; if the oracle or the fences change, update the matching
wrappers (`.claude/agents/<task>.md`, `.codex/agents/<task>.toml`,
`.opencode/agents/<task>.md`), the two `/<task>` commands, the table above,
`/dev` (both twins) and the "Feature workflow" section of `AGENTS.md`. Keep the
substance in this directory; the wrappers stay thin so the harnesses never
diverge. Run `gmake check-workflow`.
