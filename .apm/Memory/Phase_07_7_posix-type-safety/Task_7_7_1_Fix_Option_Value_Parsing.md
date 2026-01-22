---
agent: Agent_CLI
task_ref: Task 7.7.1
status: Completed
ad_hoc_delegation: false
compatibility_issues: false
important_findings: false
---

# Task Log: Task 7.7.1 - Fix Option Value Parsing in Root_Command

## Summary
Fixed space-separated option value parsing (`--port 1234`, `-p 1234`) which was incorrectly treating option values as flags, causing "true" to appear instead of the actual value.

## Details
1. **Root Cause Identified**: `Root_Command.Run()` used the basic `Parse()` function which doesn't know which options require values. For space-separated syntax, the parser produced:
   - `--port 1234` → `Node_Flag("port")` + `Argument("1234")` instead of `Node_Option("port", "1234")`

2. **Fix 1 - Use Parse_With_Options**: Modified `Root_Command.Run()` (Step 5) to:
   - Build `Option_Vector` from registered `Custom_Args`
   - Distinguish flags (`Requires_Value => False`) from options (`Requires_Value => True`)
   - Call `Parse_With_Options` instead of basic `Parse`

3. **Fix 2 - Short Option Name Resolution**: Modified Step 7.4 option processing to:
   - Resolve short option names (e.g., "p") to long names (e.g., "port") via Custom_Args lookup
   - Use `Make_Option` with both short and long names for proper context storage

## Output
- Modified file: `libs/cli/src/aclida-cli-commands-root_command.adb`
  - Lines 762-794: Build Option_Vector and call Parse_With_Options
  - Lines 980-1053: Short-to-long option name resolution for Node_Option processing

## Issues
None

## Next Steps
None - all option value syntaxes now work correctly:
- `--port 1234` (long, space-separated)
- `-p 1234` (short, space-separated)
- `--port=1234` (long, equals)
- `-p=1234` (short, equals)
- Mixed options and flags
