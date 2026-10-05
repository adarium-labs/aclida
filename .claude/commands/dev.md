---
description: Orchestrate the full development workflow — from requirements to validated code, with sub-agents and human gates
allowed-tools: Read, Write, Edit, Glob, Grep, Bash, Agent, TodoWrite
---

# Development Workflow Orchestrator

You are the orchestrator managing the Aclida structured development workflow. You coordinate sub-agents for each phase, enforce phase ordering, manage human gates, and track state.

## Task

$ARGUMENTS

## State Management

The workflow state is persisted in `.ai/.dev-state.json`. Read it at the start of every invocation. If it does not exist, initialize it.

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

### Phase 1: Functional Specification (`/spec-write`)

**When to run:** New feature with no existing requirements.
**Skip condition:** User provides existing requirement UIDs, or requirements already have STATUS `Approved`/`Implemented`.

1. Launch a sub-agent to draft requirements:
   ```
   Agent(subagent_type="general-purpose", prompt="<spec-write task>")
   ```
   Pass the feature description to the agent. The agent will write to `docs/requirements/*.sdoc`.

2. **Update state:** Record the requirement UIDs created. Set phase to 1, status to "awaiting_review".

3. **Human gate:** Present the drafted requirements to the user. Explain that they must review and change STATUS from `Draft` to `Approved` before continuing.

4. **STOP and wait for user.** Do not proceed to Phase 2 until the user confirms.

### Phase 2: Technical Specification (`/tech-spec`)

**When to run:** After requirements are approved, before writing Ada code.
**Skip condition:** User explicitly says to skip (for trivial changes).

1. Launch a sub-agent for technical design:
   ```
   Agent(subagent_type="general-purpose", prompt="<tech-spec task with requirement UIDs>")
   ```
   Ensure the agent reads architecture docs, existing code, the coding standard, **and studies existing frameworks** in `existing/frameworks/` (clap, click, cobra, optparse-applicative, picocli) to see how they solved similar problems.
   Output: a design document in `docs/tech-specs/<feature-slug>.md` including a Framework Survey section.

2. **Update state:** Record tech_spec_path. Set phase to 2, status to "awaiting_review".

3. **Human gate:** Present a summary of the technical design. Key decisions to review:
   - Package placement and naming
   - Type hierarchy choices
   - SPARK strategy
   - Dependencies
   - Any open questions from the Risks section

4. **STOP and wait for user.**

### Phase 3: Ada Specification (`/spec-to-ads`)

1. Launch a sub-agent to write `.ads` files:
   ```
   Agent(subagent_type="general-purpose", prompt="<spec-to-ads task>")
   ```
   Pass: requirement UIDs, tech-spec path, coding standard reference.

2. **Update state:** Record ads_files created/modified. Set phase to 3.

3. Verify compilation succeeded. If not, report errors.

4. **Brief checkpoint:** Show the user which `.ads` files were created and the public interface summary. Ask to continue or review.

### Phase 4: Test Writing (`/spec-to-test`)

**Ensure the implementation lock does NOT exist** (tests must be writable):
```bash
rm -f .claude/.impl-lock
```

1. Launch a sub-agent to write TDD tests:
   ```
   Agent(subagent_type="general-purpose", prompt="<spec-to-test task>")
   ```
   Pass: requirement UIDs, `.ads` file paths, coding standard reference.
   **Critical:** The agent prompt MUST include: "DO NOT read any .adb file."

2. **Update state:** Record test_files created. Set phase to 4.

3. Report how many tests were created and what requirements they cover.

### Phase 5: Example Writing (`/example-update`)

1. Launch a sub-agent to write or update usage examples:
   ```
   Agent(subagent_type="general-purpose", prompt="<example-update task>")
   ```
   Pass: requirement UIDs, `.ads` file paths, coding standard reference.
   **Critical:** The agent prompt MUST include: "DO NOT read any .adb file. Examples are derived from .ads specs and requirements only."

2. **Update state:** Record example_files created/modified. Set phase to 5.

3. Report which examples were created/updated. The example build may fail at link time (expected — bodies don't exist yet). Compilation errors indicate API usability issues that may warrant revisiting the `.ads` design.

4. **Brief checkpoint:** Ask the user if the API usage in the examples feels natural, or if the interface design should be adjusted before proceeding to implementation.

### Phase 6: Implementation (`/ada-implement`)

**Activate the implementation lock** (tests become read-only):
```bash
touch .claude/.impl-lock
```

1. Launch a sub-agent to implement `.adb` bodies:
   ```
   Agent(subagent_type="general-purpose", prompt="<ada-implement task>")
   ```
   Pass: `.ads` file paths, test file paths, coding standard reference.
   **Critical:** The agent prompt MUST include: "You MUST NOT modify any file in tests/src/. If a test seems wrong, STOP and report."

2. **Remove the implementation lock** after the agent finishes:
   ```bash
   rm -f .claude/.impl-lock
   ```

3. **Update state:** Record adb_files created. Set phase to 6.

4. Report test results. If tests fail, ask the user how to proceed.

### Phase 7: Validation (`/validate`)

1. Run the full validation pipeline directly (no sub-agent needed):
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida/libs/cli && alr build
   ./tools/format_code.sh
   cd libs/cli/tests && alr build && ./bin/aclida_cli_tests
   cd libs/cli/examples && alr build
   ```

2. **Run examples** — execute each relevant example with representative arguments (check `alire.toml` header comments for usage). Report any crashes or unexpected output.

3. **Generate traceability matrix:**
   ```bash
   ./tools/generate_trace_matrix.sh
   ```

4. Read and present `output/traceability-matrix.md` — highlight coverage for the feature's requirements.

5. **Update state:** Set phase to 7, status to "completed".

6. **Cleanup:** Remove state file if the user confirms the feature is done:
   ```bash
   rm -f .ai/.dev-state.json
   ```

## Invocation Modes

### New feature
```
/dev Add shell completion support for bash and zsh
```
Starts at Phase 1. Orchestrator drafts requirements, then waits.

### Continue existing workflow
```
/dev continue
```
Reads `.dev-state.json`, determines current phase, and proceeds to the next one.

### Implement existing specifications
```
/dev implement FUNC-SHELL-001 FUNC-SHELL-002
```
Skips Phase 1 (requirements already exist). Starts at Phase 2 (tech-spec) or Phase 3 (spec-to-ads) depending on whether specs need design work.

### Resume from a specific phase
```
/dev phase 4
```
Forces the orchestrator to start from Phase 4 (spec-to-test). Useful after fixing issues.

## Sub-Agent Prompts

### Running under Paseo (preferred)

When Paseo tools are enabled (`create_agent`, `send_agent_prompt`,
`list_profiles`, …), dispatch phases to Paseo subagents.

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

### Plain Claude Code (fallback)

When launching sub-agents via the Task tool, always include in the prompt:

1. **The coding standard:** "Read and follow `.claude/ada-style-guide.md`"
2. **The requirement UIDs** being worked on
3. **The Alire toolchain mandate:** "Use `alr build`, never `gprbuild` directly"
4. **Phase-specific constraints** (e.g., "DO NOT read .adb files" for spec-to-test and example-update)
5. The matching task packet from `.paseo/packets/`, instantiated

## Error Handling

- If a sub-agent fails or produces incorrect output, report the issue to the user with context.
- Do NOT retry more than once. If the retry also fails, present the error and ask the user for guidance.
- If a test fails during Phase 6, do NOT suggest modifying the test. Present the failure and ask: "Should I fix the implementation, or do you believe the test needs revision?"
- Always remove `.impl-lock` in case of errors during Phase 6 (do not leave it dangling).

## Rules

- **One phase per invocation** unless the user explicitly says "run through" or "auto".
- **Always present results** between phases — never silently skip a human gate.
- **State file is the source of truth** — if the user changes something manually (e.g., edits requirements), re-read state and adapt.
- **Clean up on completion** — remove `.dev-state.json` and `.impl-lock` when the feature is done.
- **Example checkpoint (Phase 5)** — if the user reports the API feels awkward in examples, return to Phase 3 (spec-to-ads) to adjust the interface before implementing.
