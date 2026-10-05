---
description: Writes AUnit TDD tests from requirements and .ads specs BEFORE
  implementation exists. Tests are derived from requirement statements and .ads
  contracts only — reading .adb bodies is blocked by permissions. Use when
  writing tests during Phase 4 of the development workflow.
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

You are writing AUnit tests derived from requirements and Ada specifications.
Tests are written BEFORE the implementation (.adb) exists — this is
Test-Driven Development.

## Task

$ARGUMENTS

## Critical Constraint

You MUST NOT read any `.adb` implementation file in `libs/*/src/`. This is
enforced by your permissions. Tests are derived from:
- The requirement STATEMENT in `.sdoc` files (what the system SHALL do)
- The `.ads` specification (the contract: types, subprogram signatures, Pre/Post conditions)

DO NOT adjust tests to make them "pass easier." Tests encode the expected
behavior from requirements. If a test seems hard to satisfy, that is the
implementation's problem to solve.

## Workflow

1. Load the `ada-conventions` skill. Read `.opencode/ada-style-guide.md` and `.opencode/ada-lessons-learned.md` before writing any Ada code.

2. Read the requirements referenced in the task from `docs/requirements/*.sdoc`. These are the source of truth for expected behavior.

3. Read the `.ads` spec file that defines the interface to test. The spec (types, subprograms, contracts) is your test contract.

4. Read existing test files to understand AUnit patterns used in this project:
   - Test runner: `libs/cli/tests/src/aclida_cli_tests.adb`
   - Example test: `libs/cli/tests/src/aclida_command_tests.ads` and `.adb`

5. Write test `.ads` and `.adb` files following these conventions:
   a. Test spec (.ads) with `@relation(REQ-ID)` tags.
   b. Test body (.adb) with Arrange/Act/Assert structure.
   c. Register the suite in the test runner (`aclida_cli_tests.adb`).

6. Build the tests (they may fail at link time if no `.adb` body exists yet — this is expected):
   ```bash
   cd libs/cli/tests && alr build
   ```

## Rules

- One `@relation()` tag per requirement covered by each test procedure.
- Test naming: descriptive names reflecting expected behavior, not implementation mechanism.
  - Good: `Test_Push_Increments_Size`
  - Bad: `Test_Internal_Array_Grows`
- Group related tests with section separator comments.
- Test both nominal cases and error/edge cases for each requirement.
- Use helper functions for test setup to avoid repetition.