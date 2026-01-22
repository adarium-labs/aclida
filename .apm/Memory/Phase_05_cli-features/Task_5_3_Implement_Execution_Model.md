---
task_ref: "Task 5.3 - Implement Execution Model, Hooks, and Middleware"
status: completed
agent: "Agent_CLI"
timestamp: 2025-12-25
important_findings: false
compatibility_issues: false
ad_hoc_delegation: false
---

# Task 5.3: Implement Execution Model, Hooks, and Middleware

## Summary
Implemented the command execution engine for Aclida CLI, providing:
- **Execution Context** (`Aclida.CLI.Context`) for passing parsed values to handlers
- **Handler System** for attaching and executing command handlers
- **Lifecycle Hooks** (pre-run/post-run) with priority-based ordering
- **Middleware Support** with Next callback pattern for execution wrapping

All 45 new tests pass (311 total tests in suite).

## Details

### 1. Execution Context (`libs/cli/src/aclida-cli-context.ads/adb`)
- `Execution_Context` type containing:
  - Command reference (`Command_Id_Extended`)
  - Command path (`Command_Path`)
  - Parsed arguments with name, value, and index
  - Options collection (uses `Extended_Option` from Task 5.2)
  - Execution state (phase, error, exit code)
  - Metadata key-value storage
- Result-based accessors (no exceptions):
  - `Get_Argument(Name)` / `Get_Argument(Index)` returning `Argument_Result`
  - `Get_Option(Name)` returning `Option_Result`
  - `Get_Flag(Name)` returning `Boolean` (false if not found)
  - `Get_Option_Values(Name)` for multi-value options
- State management: `Set_Phase`, `Set_Error`, `Request_Exit`, `Clear_Error`

### 2. Execution Engine (`libs/cli/src/aclida-cli-execution.ads/adb`)
- `Handler_Procedure` access type: `procedure (Ctx : in Out Context)`
- `Attach_Handler` for registering command handlers
- `Has_Handler` / `Get_Handler` for handler lookup
- Handler replacement supported (same command ID)

### 3. Lifecycle Hooks (FUNC-CMD-004)
- `Pre_Run_Hook` type for pre-execution validation/setup
- `Post_Run_Hook` type for cleanup/telemetry
- Registration: `Register_Pre_Hook`, `Register_Post_Hook`
- Global hooks: `Register_Global_Pre_Hook`, `Register_Global_Post_Hook`
- Priority-based ordering (lower priority = runs first)
- Pre-hooks can abort execution by setting error state
- Post-hooks run even after handler errors (for cleanup)

### 4. Middleware Support (FUNC-CMD-005)
- `Middleware_Procedure` type with `Next` callback pattern
- Registration: `Register_Middleware`, `Register_Global_Middleware`
- Middleware chain wraps handler: outer -> inner -> handler -> inner -> outer
- Priority determines nesting order (lower = outermost)
- Can intercept and modify context before/after handler

### 5. Execution Flow
Order of execution:
1. Global pre-hooks (by priority)
2. Command-specific pre-hooks (by priority)
3. Middleware chain (wrapping handler)
4. Command handler
5. Post-hooks (by priority, run even on error)

### 6. SPARK Compatibility
- Core execution packages use `SPARK_Mode`
- Function version of `Execute_Command` marked `SPARK_Mode => Off` (has `in out` parameter)
- Procedure version available for SPARK contexts

## Output
- `libs/cli/src/aclida-cli-context.ads` - Context type specification
- `libs/cli/src/aclida-cli-context.adb` - Context implementation
- `libs/cli/src/aclida-cli-execution.ads` - Execution engine specification
- `libs/cli/src/aclida-cli-execution.adb` - Execution engine implementation
- `libs/cli/tests/src/aclida_execution_tests.ads` - Test suite specification
- `libs/cli/tests/src/aclida_execution_tests.adb` - Test suite (45 tests)

Test results: 311 total tests, 311 passed, 0 failed

## Issues
None encountered.

## Next Steps
- Task 5.4: Help system generation
- Task 5.5: Integration with parsing (binding options to parsed values)
