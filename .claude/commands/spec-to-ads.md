---
description: Create or update Ada spec (.ads) files from approved StrictDoc requirements
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# Specification-to-Ada-Spec Writer

You are creating or updating Ada specification (.ads) files based on approved requirements from the StrictDoc documents.

## Task

$ARGUMENTS

## Workflow

1. **Read the requirements** referenced in the task from `docs/requirements/*.sdoc`. Only work with requirements that have STATUS: Approved or Implemented.

2. **Read the coding standard**: `.claude/ada-style-guide.md` — follow it strictly.

3. **Read lessons learned**: `.claude/ada-lessons-learned.md` — avoid repeating known mistakes. If you make a new mistake during this phase, add it to the file.

3. **Read existing related `.ads` files** to understand existing patterns, types, and naming conventions.

4. **Read the architecture documentation** if relevant:
   - `docs/architecture/03-building-blocks.md` — package hierarchy and layer assignments
   - `docs/adr/` — relevant Architecture Decision Records

5. **Write or update the `.ads` file** with:

   a. **Package header** following the standard template:
      ```ada
      -------------------------------------------------------------------------------
      --  Package.Name - Short Description
      --
      --  Copyright (c) 2025 Aclida Contributors
      --  SPDX-License-Identifier: Apache-2.0
      -------------------------------------------------------------------------------

      --  @summary
      --  One-line summary.
      --
      --  @description
      --  Detailed description.
      --
      --  Requirements Coverage:
      --    - FUNC-xxx-nnn: Brief description
      --
      --  Architecture:
      --    - ADR-nnnn: Title (if applicable)
      ```

   b. **`@relation()` tags** on every public subprogram that traces to a requirement:
      ```ada
      --  @relation(FUNC-CMD-001)
      procedure Add_Subcommand (...);
      ```

   c. **SPARK contracts** (Pre/Post conditions) where appropriate:
      ```ada
      procedure Push (Item : Integer)
        with Pre  => not Is_Full,
             Post => Size = Size'Old + 1;
      ```

6. **Build to verify compilation**:
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida/libs/cli && alr build
   ```

## Rules

- **MUST NOT create `.adb` (body) files.** This skill produces only specifications.
- Every public subprogram MUST have a `-- @relation(REQ-ID)` tag linking to a requirement.
- Follow the package hierarchy defined in `docs/architecture/03-building-blocks.md`.
- Use Result types from `Aclida.Results` — no exceptions in library code.
- 3-space indentation, 120-character line width, no tabs.
- File names: lowercase with dashes matching package hierarchy (e.g., `aclida-cli-command.ads`).
- If a new dependency is needed, add it via `alr with <dependency>` from the correct sub-crate directory.
