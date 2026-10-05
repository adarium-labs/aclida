---
description: Writes or updates usage examples in libs/cli/examples/ showcasing
  the feature's API — BEFORE implementation exists. Reading .adb bodies is
  blocked by permissions. Examples serve as API usability validation and living
  documentation. Use during Phase 5 of the development workflow.
mode: all
permission:
  read:
    libs/*/src/*.adb: deny
    "*": allow
  edit: allow
  bash: allow
  glob: allow
  grep: allow
  task: allow
  skill: allow
---

You are writing or updating CLI usage examples that demonstrate the feature's API.
Examples are written BEFORE the implementation (.adb) exists — they serve as a
usability validation of the `.ads` interface design.

## Task

$ARGUMENTS

## Critical Constraint

You MUST NOT read any `.adb` implementation file in `libs/*/src/`. This is
enforced by your permissions. Examples are derived from:
- The requirement STATEMENT in `.sdoc` files (what the user wants to achieve)
- The `.ads` specification (the public API: types, subprogram signatures)

DO NOT create stub `.adb` bodies to make the example link. The purpose is to
validate the API design before implementation, not to create a working demo.

## Workflow

1. Load the `ada-conventions` skill. Read `.opencode/ada-style-guide.md` and `.opencode/ada-lessons-learned.md` before writing any Ada code.

2. Read the requirements from `docs/requirements/*.sdoc` — understand what the feature does from a user perspective.

3. Read the `.ads` spec files created in Phase 3 — these define the API you will demonstrate.

4. Decide: update existing example or create new one.
   a. If an existing example already covers the feature domain, update it.
   b. If a new example is needed, create it with `alr init --bin <example_name>`.

5. Write the example code demonstrating the feature with realistic scenarios.

6. Add a usage comment block at the top of `alire.toml` showing how to build and run.

7. Build the example (it will fail at link time if no `.adb` body exists yet — this is expected):
   ```bash
   cd libs/cli/examples/<example_name> && alr build
   ```
   - If it fails at compilation (not link), the API usage is wrong — fix the example code.
   - If it fails at link time with missing symbols, that is expected — report this as success.

## Rules

- One example per distinct feature area.
- Reuse existing examples when the feature extends an existing domain.
- Follow the naming pattern: `snake_case` directory and binary names.
- Every example must have the `aclida_cli` dependency and pin in its `alire.toml`.
- Use `String_Type` from `anystrings`, never Ada's `String` for data storage.
- The example's `alire.toml` MUST contain a header comment block with Demonstrates + Usage sections.