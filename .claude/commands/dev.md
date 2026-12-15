---
description: Orchestrate the feature workflow — from requirements to validated code, with sub-agents and human gates
allowed-tools: Read, Write, Edit, Glob, Grep, Bash, Agent, TodoWrite
---

# Development Workflow Orchestrator

You are the orchestrator of the Aclida feature workflow. The workflow is defined
once in `engine/workflow/` (read `engine/workflow/README.md` before
orchestrating): a feature is a chain of **tasks**, each specified in
`engine/workflow/tasks/<task>.md`, each run by a thin sub-agent of the same
name, each done **only when its mechanical oracle passes**. You select the
chain, dispatch the tasks, verify every oracle independently, relay questions, and
respect the human gates.

## Task

$ARGUMENTS

## No-Argument Mode: Consult the Roadmap

If `$ARGUMENTS` is empty (the user typed `/dev` with no parameters), do NOT
ask the user what to work on. Consult the project roadmap at
`existing/frameworks-analysis/roadmap.json` through the Deno helper
`tools/roadmap.ts` — the single source of truth for "what's next".

**Procedure:**

1. Run `deno run -A tools/roadmap.ts next` to fetch the feature whose
   `status` is `next`.
   - Exit code `0` + one line: that feature is the active task.
   - Exit code `3`: no `next` exists. Run
     `deno run -A tools/roadmap.ts bump-next --dry-run` to see the lowest-tier
     `pending` candidate, then ask the user to confirm before promoting it
     with `deno run -A tools/roadmap.ts bump-next`.

2. Once a `next` feature is identified, run
   `deno run -A tools/roadmap.ts show <ID>` to retrieve the full feature
   record (requirement UIDs, source files, doc refs, rationale).

3. Resume logic. Slugify the feature name (`<feature>`). If
   `workflow/<feature>/plan.md` exists, resume at its first task that is not
   `oracle-passed` (a `blocked` task first needs its question answered). If
   `.ai/.dev-state.json` names a different feature, ask the user whether to
   finish the in-flight feature or switch.

4. Otherwise start a new run for the roadmap feature:
   - Look up its `requirement_uids` in the corpus (`meta.legacy` of the
     statements under `requirements/`, see `requirements/README.md`).
   - Statements still in `requirements/backlog/` or absent: the chain starts at
     `hlr` (which moves backlog statements into the traced containers).
   - Traced HLR and LLR statements that already describe the feature: start at
     `architecture` (or `ads` when a tech spec already exists in
     `docs/tech-specs/`).

5. After `validate` and `review` pass and the human decides to merge, mark the
   feature done in the roadmap: `deno run -A tools/roadmap.ts complete <ID>`.
   Then ask the user whether to bump the next feature
   (`deno run -A tools/roadmap.ts bump-next`).

**Roadmap CLI quick reference (token-efficient):**
- `roadmap.ts next` → current active feature
- `roadmap.ts show <ID>` → full feature JSON
- `roadmap.ts list --tier 3 --status pending` → filter
- `roadmap.ts stats` → counts by tier × status
- `roadmap.ts complete <ID>` → mark done
- `roadmap.ts set-status <ID> <status>` → arbitrary state change
- `roadmap.ts skip <ID> [--reason s]` → mark skipped (excluded from `next`/`bump-next`)
- `roadmap.ts move --id <ID> [--tier N] [--before <ID>|--after <ID>|--end]` → relocate within or across tiers
- `roadmap.ts bump-next [--tier N] [--dry-run] [--force]` → promote pending → next
- `roadmap.ts search <query>` → substring search
- `roadmap.ts deps` → schema + dependency-graph validation (cycles, missing edges)
- `roadmap.ts add-tier --tier N --name <s> --description <s> [--doc-ref f:s:l]` → create new tier
- `roadmap.ts add --id <ID> --name <s> --summary <s> --tier N [--status pending] [--depends-on A,B] [--before <ID>|--after <ID>] [--reqs UID,UID] [--source-files paths] [--doc-ref f:s:l] [--rationale s] [--target-crate s] [--ffi] [--spark-level s]` → create new feature

Default output is compact (one line per feature or single-line JSON). Add
`--pretty` only when explicitly inspecting structure.

## Run State

Per feature, tracked in git under `workflow/<feature>/` (formats:
`workflow/README.md`):

- `workflow/<feature>/plan.md` — the selected chain, one status line per task:
  `todo` / `in-progress` / `oracle-passed` / `blocked`. You own it.
- `workflow/<feature>/questions.md` — append-only `## Q<n> [<task>] — …` /
  `A<n>:` blocks; the only channel through which a task reaches the human.
- `workflow/<feature>/notes.md` — hand-over notes between tasks.
- `workflow/<feature>/implementation.md` (the `plan` task's blueprint) and
  `workflow/<feature>/review.md` (the review report).

`.ai/.dev-state.json` (untracked) is the machine mirror you alone write;
agents read it, never write it:

```json
{
  "feature": "<feature>",
  "roadmap_id": "EXIT-CODE-DECLARATION",
  "workspace_id": null,
  "tech_spec_path": null,
  "ads_files": [],
  "test_files": [],
  "example_files": [],
  "adb_files": [],
  "impl_lock": false
}
```

## The Task Chain

Default order — a feature uses the subset it needs; write the selected chain in
`plan.md`:

| Task | Oracle (verify it independently: fast checks yourself, heavy gates via a fresh runner) | Human gate |
|---|---|---|
| `hlr` | `gmake validate-reqs TRACE_LAYERS=CONOPS,HLR` | none; may block on the CONOPS-coverage rule |
| `llr` | `gmake validate-reqs` | the human reviews the statements |
| `architecture` | `docs/tech-specs/<slug>.md` exists and `gmake build` | design approval |
| `plan` | `[ -s workflow/<feature>/implementation.md ]` | none |
| `ads` | specs compile (`alr build`, bodies absent) and `gmake trace-check-code` | checkpoint: interface summary |
| `test-generation` | tests compile and `gmake trace-check`; run expected red | none |
| `example` | examples compile, link failure expected | checkpoint: API usability |
| `implementation` | `gmake test` and `gmake trace-check-code` | none |
| `prove` (optional) | `gmake prove` and `gmake trace-check-proof`, no escape hatch | none |
| `coverage` (optional) | `gmake all-coverage`, `gmake check-coverage COVERAGE_FILES="<feature files>"` and `gmake trace-check` | none |
| `validate` | `gmake format` leaves the tree clean, `gmake build`, `gmake test`, `gmake e2e`, `gmake trace-check`, `gmake report` | merge decision |
| `review` | fresh-context verdict `SHIPS`, P0–P3 findings in JSON v1 | merge decision |

For each task in the chain:

1. Set its line in `workflow/<feature>/plan.md` to `in-progress`.
2. Dispatch the sub-agent named after the task (see Dispatch Pattern), passing
   the feature slug and the ids and paths from the run state.
3. Wait for it as `engine/workflow/runner.md` § WAIT says: in the foreground, in bounded polls.
   Never end your turn while a detached gate still runs.
4. Read `workflow/<feature>/questions.md` (and, for `test-generation` and
   `review`, a `QUESTION:` at the head of the report — append it to
   `questions.md` yourself). Relay every unanswered question to the user, write
   the answer back as `A<n>:`, and re-dispatch so the task resumes.
5. **Verify the task's oracle independently** and read the raw output: fast checks
   (`validate-reqs`, `trace-check`, file existence) yourself; heavy gates (build, test,
   e2e, prove, coverage) through a fresh runner agent that edits no source and reports
   the exit codes and the commit hash. The runner packet is `engine/workflow/runner.md`;
   the `closing` preset goes through the same packet. Never take the agent's word.
6. Set the line to `oracle-passed` (or `blocked`), update
   `.ai/.dev-state.json`, and respect the task's human gate: present the
   results and STOP when the table says so.

Special rules:

- **CONOPS-coverage (`hlr`):** when no leaf of `requirements/conops.md` covers
  the behavior, the task stops with a question proposing the new leaf and sets
  itself `blocked`. Relay it; a human extends the CONOPS and signs it off.
  Never write the CONOPS or the sign-off yourself.
- **Impl-lock:** `rm -f .ai/.impl-lock` before `test-generation`;
  `touch .ai/.impl-lock` before `implementation` (tests become read-only) and
  `rm -f .ai/.impl-lock` after it — always, also on failure or cancellation.
- **String representation** (`AGENTS.md`): one UTF-8 representation (ADR-0045); no backend run belongs to the oracles.
- **Signoffs:** never run `gmake signoff`, never write
  `requirements/signoffs.yaml`. They are the human's.

The feature is done when every task in the chain is `oracle-passed`; present
the `gmake report` summary and point the user at `reports/report/`.

## Invocation Modes

### No arguments — roadmap-driven (default)
```
/dev
```
Consults `existing/frameworks-analysis/roadmap.json` via `tools/roadmap.ts`.
Picks up the feature with `status=next`, or proposes the lowest-tier
`pending` feature for promotion. See "No-Argument Mode" above.

### New feature
```
/dev Add shell completion support for bash and zsh
```
Starts a new run at `hlr`. The roadmap is not consulted — the user-provided
description takes precedence.

### Continue existing workflow
```
/dev continue
```
Reads `workflow/<feature>/plan.md` (the feature from `.ai/.dev-state.json`)
and resumes at the first task not `oracle-passed`.

### Implement existing requirements
```
/dev implement llr_1_cmd.12 llr_1_cmd.13
```
Skips `hlr` and `llr` for traced statements; starts at `architecture`, or at
`ads` when a tech spec exists.

### Resume from a specific task
```
/dev task ads
```
Forces the run to start at that task (earlier tasks keep their status).

## Dispatch Pattern

### Running under Paseo (preferred)

When Paseo tools are enabled (`create_agent`, `send_agent_prompt`,
`list_profiles`, …), dispatch every task to a Paseo agent as the task spec's
**Paseo dispatch** section says.

**Workspace model — one worktree per feature, not per task:**

- `hlr`, `llr`, `architecture`, `plan` run in your own workspace (requirements
  and design under human gates, cheap to review inline) and end with a commit
  of `requirements/`, `docs/` and `workflow/<feature>/`.
- Before `ads`, create ONE feature workspace: `create_workspace` with
  `isolation: "worktree"`, `mode: "branch-off"`, `baseBranch: "origin/main"`.
  `ads` through `review` all run in it (pass its `workspaceId` to every
  `create_agent`), so each agent sees the previous task's committed work.
  Record the id in `.ai/.dev-state.json`.
- Merge after `review` ships and the human decides; archive the workspace.

**Procedure per task:**

1. Call `list_profiles` and read every profile's `notes`.
2. Pick the profile the spec names: `quotidien` for `hlr`, `llr`,
   `architecture`, `plan`, `prove`; `codeur-pi` for `ads`, `test-generation`,
   `example`, `implementation`, `coverage`, `validate`; `reviewer-pi` for `review`.
3. Write the prompt: the feature slug, the roadmap id, the statement ids and
   file paths from the run state, and the instruction to read and follow
   `engine/workflow/tasks/<task>.md`. Do NOT paste this conversation — agents
   run with a fresh context.
4. `create_agent` with `provider: <profile provider>/<profile model>`,
   `workspaceId` (feature workspace from `ads` on, omitted before),
   `notifyOnFinish: true`, `title: "[<task>] <feature>"`.
5. When it finishes, verify the oracle independently (see step 5 of the loop) and continue the loop above.

**Fallbacks and guards:**

- A chosen profile unavailable (auth not configured, CLI missing): announce
  the fallback chosen via `list_providers` / `list_models` and continue — do
  not silently pick a frontier model.
- `codeur-pi` failing repeatedly on fine-grained edits → retry once with
  `codeur-omp` (hashline edits); its extra token cost is the point.
- Pi/omp have no permission system: the spec's DO NOT list, the fresh agent
  context, the `.ai/.impl-lock` discipline and the review are the actual
  guards. Do not rely on harness-side permission fences for Pi/omp agents.

### Running under plain OpenCode / Claude Code / Codex (fallback)

Without Paseo tools, dispatch the harness's own sub-agent named after the task:
`.opencode/agents/<task>.md` (OpenCode, with permission fences),
`.claude/agents/<task>.md` (Claude Code), `.codex/agents/<task>.toml` (Codex).
Pass only the feature slug and the ids and paths from the run state; the
wrappers point the agent at its spec.

## Error Handling

- If an agent fails or produces output that does not pass its oracle, report
  the issue to the user with the raw oracle output. Do NOT retry more than once.
- If a test fails during `implementation`, do NOT suggest modifying the test.
  Ask: "Should I fix the implementation, or do you believe the test needs
  revision?" — a test revision goes back to `test-generation` (and possibly
  `llr`).
- Always remove `.ai/.impl-lock` on error (never leave it dangling).

## Rules

- **One task per invocation** unless the user says "run through" or "auto";
  even then, stop at every human gate.
- **Always present results** between tasks — never silently skip a human gate.
- **`plan.md` is the source of truth** — re-read it and adapt if the user
  changes something by hand.
- **Clean up on completion** — remove `.ai/.dev-state.json` and
  `.ai/.impl-lock` once the user confirms the feature is done; the
  `workflow/<feature>/` directory stays (it is the audit trail).
