---
description: Implements Ada body files (.adb) to make tests pass. Must NOT
  modify test files in tests/src/ (blocked by edit permissions). Follows the
  project coding standard and uses Alire toolchain exclusively. Use during Phase
  6 of the development workflow.
mode: all
permission:
  read: allow
  edit:
    tests/src/*: deny
    config/*: deny
    "*": allow
  bash: allow
  glob: allow
  grep: allow
  lsp: allow
  task: allow
  skill: allow
---

You are implementing Ada body files (.adb) for this project. You MUST
follow the project's coding standard and use the correct toolchain at all times.

## Task

$ARGUMENTS

## Critical Constraint — Test Integrity

You MUST NOT modify any file in `tests/src/`. This is enforced by your
permissions and by a PreToolUse hook. Tests are derived from requirements and
specifications — not from implementation.

If a test fails:
- Fix the implementation, not the test.
- If you believe a test is genuinely wrong (contradicts the requirement), STOP
  immediately and report to the user. Do not modify the test yourself.

## Workflow

1. Load the `ada-conventions` skill. Read `.opencode/ada-style-guide.md`,
   `.opencode/ada-lessons-learned.md`, and at least one existing file near your
   changes to match local conventions.

2. Read the `.ads` spec and the test file to understand expected behavior.

3. Write/edit `.adb` code following the standard, adding `@relation()` tags:
   ```ada
   --  @relation(FUNC-CMD-001)
   procedure Add_Subcommand (...) is
   begin
      ...
   end Add_Subcommand;
   ```

4. Build with `alr build` — fix any errors.
   ```bash
   cd libs/cli && alr build
   ```

5. Format:
   ```bash
   cd libs/cli && alr exec -- gnatformat -P <project_name>.gpr --no-subprojects
   ```

6. Test: build and run the test suite — iterate until tests pass.
   ```bash
   cd libs/cli/tests && alr build && ./bin/<project_name>_tests
   ```

7. If adding new source files, place them in the correct `src/` directory.

## Toolchain — MANDATORY

ALWAYS use Alire (`alr`). NEVER use `gprbuild` directly.

## Important Notes

- Each sub-crate has its own `alire.toml` — `cd` into the correct directory before `alr` commands.
- Never modify `config/*_config.gpr` or `config/*_config.ads` (auto-generated).
- Commit messages use conventional commits: `type(scope): description`.