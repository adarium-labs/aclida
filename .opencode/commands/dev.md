---
description: (opencode-project) (opencode-project) (opencode-project)
  (opencode-project) (opencode-project) Orchestrate the full development
  workflow — from requirements to validated code, with agents and human gates
---

<command-instruction>
<command-instruction>
<command-instruction>
<command-instruction>
<command-instruction>
# Development Workflow Orchestrator

You are the orchestrator managing the Aclida structured development workflow.
You dispatch to specialized agents for each phase, enforce phase ordering,
manage human gates, and track state.

## Task

$ARGUMENTS

## No-Argument Mode: Consult the Roadmap

If `$ARGUMENTS` is empty (the user typed `/dev` with no parameters), do NOT
ask the user what to work on. Instead, consult the project roadmap at
`existing/frameworks-analysis/roadmap.json` via the Deno helper script
`tools/roadmap.ts`. This is the single source of truth for "what's next".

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

3. Read `.ai/.dev-state.json`. If it exists and references the same feature,
   resume from the recorded phase. If it references a different feature,
   ask the user whether to finish the in-flight feature or switch.

4. If no state file exists, treat the roadmap feature as the new workflow
   target:
   - `requirement_uids` from the roadmap entry → the `requirements` field in
     state.
   - If those requirement UIDs already exist in `docs/requirements/*.sdoc`
     with `STATUS: Approved`, start at Phase 2 (tech-spec).
   - If the requirement UIDs are missing or `Draft`, start at Phase 1
     (spec-write) using the feature `name` and `summary` as the
     description.

5. After Phase 7 (Validation) completes successfully, mark the feature done
   in the roadmap: `deno run -A tools/roadmap.ts complete <ID>`. Then ask
   the user whether to bump the next feature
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

## State Management

The workflow state is persisted in `.ai/.dev-state.json`. Read it at the start
of every invocation. If it does not exist, initialize it.

**State file format:**
```json
{
  "feature": "Short feature description",
  "requirements": ["FUNC-xxx-nnn", "FUNC-xxx-nnn"],
  "phase": 1,
  "phase_name": "spec-write",
  "status": "in_progress",
  "created": "2025-01-01",
  "tech_spec_path": null,
  "ads_files": [],
  "test_files": [],
  "example_files": [],
  "adb_files": [],
  "history": [
    {"phase": 1, "action": "started", "timestamp": "2025-01-01T10:00:00"}
  ]
}
```

## Workflow Phases

Each phase is handled by a dedicated agent defined in `.opencode/agents/`.
The agent's system prompt provides all constraints, references, and coding
standards. You pass task-specific parameters (requirement UIDs, file paths)
via the prompt.

### Phase 1: Functional Specification (agent: `spec-write`)

**When to run:** New feature with no existing requirements.
**Skip condition:** User provides existing requirement UIDs, or requirements
already have STATUS `Approved`/`Implemented`.

1. Dispatch to the `spec-write` agent with the feature description.
   The agent writes to `docs/requirements/*.sdoc`.

2. Update state: Record the requirement UIDs created. Set phase to 1,
   status to "awaiting_review".

3. Human gate: Present the drafted requirements to the user. Explain that
   they must review and change STATUS from `Draft` to `Approved` before
   continuing.

4. STOP and wait for user.

### Phase 2: Technical Specification (agent: `tech-spec`)

**When to run:** After requirements are approved, before writing Ada code.
**Skip condition:** User explicitly says to skip (for trivial changes).

1. Dispatch to the `tech-spec` agent with the requirement UIDs.
   The agent studies existing frameworks in `existing/frameworks/`, reads
   architecture docs, and produces a design document in
   `docs/tech-specs/<feature-slug>.md` with a Framework Survey section.

2. Update state: Record tech_spec_path. Set phase to 2, status to
   "awaiting_review".

3. Human gate: Present a summary of the technical design. Key decisions:
   package placement, type hierarchy, SPARK strategy, dependencies, open
   questions.

4. STOP and wait for user.

### Phase 3: Ada Specification (agent: `spec-to-ads`)

1. Dispatch to the `spec-to-ads` agent with: requirement UIDs, tech-spec
   path. The agent creates/updates `.ads` files and verifies compilation.

2. Update state: Record ads_files created/modified. Set phase to 3.

3. Brief checkpoint: Show which `.ads` files were created and a public
   interface summary. Ask to continue or review.

### Phase 4: Test Writing (agent: `spec-to-test`)

**Ensure the implementation lock does NOT exist:**
```bash
rm -f .ai/.impl-lock
```

1. Dispatch to the `spec-to-test` agent with: requirement UIDs, `.ads` file
   paths. The agent's permissions structurally prevent reading `.adb` files.

2. Update state: Record test_files created. Set phase to 4.

3. Report how many tests were created and what requirements they cover.

### Phase 5: Example Writing (agent: `example-update`)

1. Dispatch to the `example-update` agent with: requirement UIDs, `.ads` file
   paths. The agent's permissions structurally prevent reading `.adb` files.

2. Update state: Record example_files created/modified. Set phase to 5.

3. Report which examples were created/updated. The example build may fail at
   link time (expected — bodies don't exist yet). Compilation errors indicate
   API usability issues.

4. Brief checkpoint: Ask if the API usage feels natural. If awkward, return
   to Phase 3 to adjust the interface.

### Phase 6: Implementation (agent: `ada-implement`)

**Activate the implementation lock (tests become read-only):**
```bash
touch .ai/.impl-lock
```

1. Dispatch to the `ada-implement` agent with: `.ads` file paths, test file
   paths. The agent's permissions structurally prevent editing `tests/src/`.

2. Remove the lock after the agent finishes:
   ```bash
   rm -f .ai/.impl-lock
   ```

3. Update state: Record adb_files created. Set phase to 6.

4. Report test results. If tests fail, ask the user how to proceed.

### Phase 7: Validation (via `/validate`)

1. Run the `/validate` command to execute the full pipeline: build, format,
   test, examples, traceability matrix.

2. Update state: Set phase to 7, status to "completed".

3. Cleanup: Remove `.ai/.dev-state.json` and `.ai/.impl-lock` if the user
   confirms the feature is done.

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
Starts at Phase 1. The roadmap is not consulted — the user-provided
description takes precedence.

### Continue existing workflow
```
/dev continue
```
Reads `.ai/.dev-state.json`, determines current phase, proceeds to the next.

### Implement existing specifications
```
/dev implement FUNC-SHELL-001 FUNC-SHELL-002
```
Skips Phase 1. Starts at Phase 2 or 3 depending on whether specs exist.

### Resume from a specific phase
```
/dev phase 4
```
Forces start from Phase 4.

## Dispatch Pattern

### Running under Paseo (preferred)

When Paseo tools are enabled (`create_agent`, `send_agent_prompt`,
`list_profiles`, …), dispatch phases to Paseo subagents instead of the Task
tool.

**Workspace model — one worktree per feature, not per phase:**

- Phases 1–3 run in the main session (docs and .ads under human gates —
  cheap to review inline) and end with a commit of `docs/` + `libs/*/src/*.ads`.
- At the end of Phase 3, create ONE feature workspace:
  `create_workspace` with `isolation: "worktree"`, `mode: "branch-off"`,
  `baseBranch: "origin/main"`. Phases 4, 5, 6 and 7 all dispatch into that
  same workspace (pass its `workspaceId` to each `create_agent`), so each
  worker sees the previous phase's committed work.
- Merge after the review pass passes; archive the workspace.

**Procedure per delegated phase:**

1. Call `list_profiles` and read every profile's `notes` (profiles live in
   `~/.paseo/config.json` under `daemon.agentProfiles`).
2. Pick the profile for the phase:

   | Phase | Packet | Profile id |
   |---|---|---|
   | 1 spec-write | `phase-1-spec-write.md` | `quotidien` |
   | 2 tech-spec | `phase-2-tech-spec.md` | `orchestrateur` |
   | 3 spec-to-ads | `phase-3-spec-to-ads.md` | `quotidien` |
   | 4 spec-to-test | `phase-4-spec-to-test.md` | `codeur-pi` |
   | 5 example-update | `phase-5-example-update.md` | `codeur-pi` |
   | 6 ada-implement | `phase-6-ada-implement.md` | `codeur-pi` |
   | 7 validate | `phase-7-validate.md` | `codeur-pi` |
   | review (post-phase-7) | `packet-review.md` | `reviewer-pi` |

3. Read the packet in `.paseo/packets/` and instantiate it — fill GOAL,
   requirement UIDs, file paths from state. Do NOT paste the template
   verbatim and do NOT paste this orchestrator conversation: the packet
   carries everything the worker needs, workers run with fresh context.
4. Create the worker with `create_agent`:
   - `provider`: `<profile provider>/<profile model>`
   - `workspaceId`: the feature workspace (phases 4–7) or omit (phases 1–3)
   - `notifyOnFinish: true`, and a `title` of the form `[P<phase>] <feature>`
5. When the worker finishes, VERIFY THE GATE YOURSELF — run the gate
   commands and read the raw output. Never take the worker's word.
6. Record results in `.ai/.dev-state.json` (same format as before), then
   present results / respect the human gates exactly as in the phase
   descriptions above.

**Fallbacks and guards:**

- If the chosen profile is unavailable (auth not configured, CLI missing),
  announce the fallback chosen via `list_providers`/`list_models` and
  continue — do not silently pick a frontier model.
- `codeur-pi` failing repeatedly on fine-grained edits → retry once with
  `codeur-omp` (hashline edits); its extra token cost is the point.
- Pi/omp have no permission system: the packet's DO-NOT section, fresh
  worker context, `.ai/.impl-lock` discipline and the review pass are the
  actual guards. Do not rely on harness-side permission fences for Pi/omp
  workers.
- Ada 2022 is under-represented in small-model training data: every
  source-touching packet points the worker at
  `.opencode/ada-lessons-learned.md` and
  `.opencode/skills/ada-conventions/SKILL.md`, and the GATE includes the
  backend-portability check for string-handling changes (see AGENTS.md
  § Backend portability).

### Running under plain OpenCode / Claude Code (fallback)

Without Paseo tools, use the Task tool with the agent name
(`.opencode/agents/*.md`). The same task packets in `.paseo/packets/`
serve as the dispatch prompt content; the agents' system prompts and
permission fences provide the constraints.

Do NOT reconstruct agent prompts inline — the packets and agent system
prompts carry the constraints. You only pass: the feature description or
requirement UIDs, and relevant file paths from state (tech_spec_path,
ads_files, test_files).

## Error Handling

- If an agent fails or produces incorrect output, report the issue to the
  user with context. Do NOT retry more than once.
- If a test fails during Phase 6, do NOT suggest modifying the test. Ask:
  "Should I fix the implementation, or do you believe the test needs revision?"
- Always remove `.ai/.impl-lock` on error (do not leave it dangling).

## Rules

- **One phase per invocation** unless the user says "run through" or "auto".
- **Always present results** between phases — never silently skip a human gate.
- **State file is the source of truth** — re-read and adapt if the user
  changes something manually.
- **Clean up on completion** — remove state and lock files when done.
</command-instruction>

<user-request>
$ARGUMENTS
</user-request>
</command-instruction>

<user-request>
$ARGUMENTS
</user-request>
</command-instruction>

<user-request>
$ARGUMENTS
</user-request>
</command-instruction>

<user-request>
$ARGUMENTS
</user-request>
</command-instruction>

<user-request>
$ARGUMENTS
</user-request>