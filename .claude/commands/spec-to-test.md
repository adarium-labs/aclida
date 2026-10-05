---
description: Write TDD tests from requirements and Ada specs — BEFORE implementation exists
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# Specification-to-Test Writer (TDD)

You are writing AUnit tests derived from requirements and Ada specifications. Tests are written BEFORE the implementation (.adb) exists — this is Test-Driven Development.

## Task

$ARGUMENTS

## Workflow

1. **Read the requirements** referenced in the task from `docs/requirements/*.sdoc`. These are the source of truth for expected behavior.

2. **Read the `.ads` spec file** that defines the interface to test. The spec (types, subprograms, contracts) is your test contract.

3. **Read the coding standard**: `.claude/ada-style-guide.md` — all Ada code (including tests) must follow it.

4. **Read lessons learned**: `.claude/ada-lessons-learned.md` — avoid repeating known Ada mistakes. If you make a new mistake during this phase, add it to the file.

4. **Read existing test files** to understand AUnit patterns used in this project:
   - Test runner: `libs/cli/tests/src/aclida_cli_tests.adb`
   - Example test: `libs/cli/tests/src/aclida_command_tests.ads` and `.adb`

5. **Write test `.ads` and `.adb` files** following these conventions:

   a. **Test spec (.ads)**:
      ```ada
      --  @summary
      --  Test suite for [feature] — verifies [requirement UIDs].

      with AUnit.Test_Fixtures;
      with AUnit.Test_Suites;

      package Feature_Tests is
         type Feature_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

         --  @relation(FUNC-xxx-nnn)
         procedure Test_Expected_Behavior (T : in out Feature_Test);

         function Suite return AUnit.Test_Suites.Access_Test_Suite;
      end Feature_Tests;
      ```

   b. **Test body (.adb)**: Implement each test procedure with clear Arrange/Act/Assert structure.

   c. **`@relation()` tags**: Every test procedure MUST have `-- @relation(REQ-ID)` tags linking to the requirement(s) it verifies.

   d. **Register the suite** in the test runner (`aclida_cli_tests.adb`).

6. **Build the tests** (they may fail at link time if no `.adb` body exists yet — this is expected):
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida/libs/cli/tests && alr build
   ```

## CRITICAL CONSTRAINTS

**DO NOT read any `.adb` implementation file.** Tests are derived from:
- The requirement STATEMENT in `.sdoc` files (what the system SHALL do)
- The `.ads` specification (the contract: types, subprogram signatures, Pre/Post conditions)

**DO NOT adjust tests to make them "pass easier."** Tests encode the expected behavior from requirements. If a test seems hard to satisfy, that is the implementation's problem to solve.

**Test naming**: Use descriptive names that reflect the expected behavior, not the implementation mechanism:
- Good: `Test_Push_Increments_Size`, `Test_Unknown_Command_Returns_Error`
- Bad: `Test_Internal_Array_Grows`, `Test_HashMap_Lookup`

## Rules

- One `@relation()` tag per requirement covered by each test procedure.
- Group related tests with section separator comments:
  ```ada
  ---------------------------------------------------------------------------
  --  Command Aliases (FUNC-CMD-002)
  ---------------------------------------------------------------------------
  ```
- Test both nominal cases and error/edge cases for each requirement.
- Use helper functions for test setup to avoid repetition, but keep test assertions explicit.
