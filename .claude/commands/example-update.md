---
description: Write or update usage examples showcasing the feature's API — BEFORE implementation exists
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# Example Update / Creation

You are writing or updating CLI usage examples that demonstrate the feature's API. Examples are written BEFORE the implementation (.adb) exists — they serve as a **usability validation** of the `.ads` interface design.

## Task

$ARGUMENTS

## Purpose

Examples act as a "user perspective" smoke test:
- **Can the API be used naturally?** If the example code is awkward, the interface design may need revision.
- **Are there architectural issues?** Examples expose coupling, missing convenience subprograms, or type mismatches before the body is written.
- **Living documentation.** Examples become the first thing new users see.

## Workflow

1. **Read the requirements** from `docs/requirements/*.sdoc` — understand what the feature does from a user perspective.

2. **Read the `.ads` spec files** created in Phase 3 — these define the API you will demonstrate.

3. **Read the coding standard**: `.claude/ada-style-guide.md` — all Ada code must follow it.

4. **Read lessons learned**: `.claude/ada-lessons-learned.md` — avoid repeating known Ada mistakes. If you make a new mistake during this phase, add it to the file.

4. **Decide: update existing example or create new one.**

   a. **If an existing example already covers the feature domain**, update it:
      - Read the existing example's `src/*.adb` files
      - Add new demonstrations of the feature to the existing code
      - Update the `alire.toml` header comment to mention the new feature

   b. **If a new example is needed**, create it:
      ```bash
      cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida/libs/cli/examples
      echo -e "\n\n\n" | alr init --bin <example_name>
      ```
      Then edit the new example's `alire.toml`:
      - Add a descriptive header comment (see existing examples for the pattern)
      - Add the dependency and pin:
        ```toml
        [[depends-on]]
        aclida_cli = "*"

        [[pins]]
        aclida_cli = { path = "../.." }
        ```
      - Update `name`, `description`, `authors`, and `licenses` fields to match the project style

5. **Write the example code** in `src/<example_name>.adb`:
   - Import the relevant Aclida packages (`with Aclida.CLI.*; use Aclida.CLI.*;`)
   - Demonstrate the feature with realistic, useful scenarios
   - Add inline comments explaining what each section demonstrates
   - Keep the example focused — one main concept per example, with variations
   - Show both typical usage and edge cases where relevant

6. **Add a usage comment block** at the top of `alire.toml` showing how to build and run:
   ```toml
   # Example Name - Feature Description
   #
   # Demonstrates:
   #   - Feature aspect 1
   #   - Feature aspect 2
   #
   # Usage:
   #   alr build && ./bin/<example_name> <args>
   ```

7. **Build the example** (it will fail at link time if no `.adb` body exists yet — this is expected and normal):
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida/libs/cli/examples/<example_name> && alr build
   ```
   - If it fails at **compilation** (not link), the API usage is wrong — fix the example code.
   - If it fails at **link** time with missing symbols, that is expected (bodies don't exist yet) — report this as success.

## CRITICAL CONSTRAINTS

**DO NOT read any `.adb` implementation file.** Examples are derived from:
- The requirement STATEMENT in `.sdoc` files (what the user wants to achieve)
- The `.ads` specification (the public API: types, subprogram signatures)

**DO NOT create stub `.adb` bodies** to make the example link. The purpose is to validate the API design before implementation, not to create a working demo.

**Keep examples simple and realistic.** They should look like code a real user would write. Avoid contrived scenarios.

## Rules

- One example per distinct feature area (e.g., "validation", "shell completion", "subcommands")
- Reuse existing examples when the feature extends an existing domain
- Follow the naming pattern: `snake_case` directory and binary names
- Every example must have the `aclida_cli` dependency and pin in its `alire.toml`
- Use `String_Type` from `anystrings`, never Ada's `String` for data storage
- The example's `alire.toml` MUST contain a header comment block with Demonstrates + Usage sections
