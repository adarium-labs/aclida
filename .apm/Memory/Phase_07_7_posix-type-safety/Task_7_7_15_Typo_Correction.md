# Task 7.7.15: Implement Typo Correction (FUNC-VAL-004)

## Overview
Integrated Levenshtein distance-based suggestions for misspelled commands and options into the CLI framework's error handling system.

## Implementation Summary

### Files Modified
- `libs/cli/src/aclida-cli-commands-root_command.adb` - Main integration point

### Changes Made

1. **Added Import and Package Rename**
   ```ada
   with Aclida.CLI.Suggestions;
   ...
   package Sug renames Aclida.CLI.Suggestions;
   ```

2. **Helper Function: Collect_Subcommand_Names**
   - Collects all valid subcommand names from registry for a given parent command
   - Returns `Sug.String_Array` for use with `Suggest_Command`

3. **Helper Function: Collect_Option_Names**
   - Collects all option names (both short and long forms) from root command
   - Returns `Sug.String_Array` for use with `Suggest_Option`

4. **Helper Function: Format_Suggestions**
   - Formats suggestion array into human-readable string
   - Single suggestion: `" Did you mean 'X'?"`
   - Multiple suggestions: `" Did you mean one of: X, Y, Z?"`
   - No suggestions: Returns empty string

5. **Integration Points**
   - `Resolution_Unknown_Cmd` error path: Suggests similar subcommands
   - `Handle_Help` unknown command error: Suggests similar commands for `help <unknown>`
   - Root-level unknown command detection (Step 6.5): Catches typos at root level
   - Parse error handling: Extracts option name from "Unknown option:" errors and suggests alternatives

## Testing Results
- All 601 existing tests pass
- Existing integration tests cover suggestion scenarios:
  - `Test_Unknown_Command_With_Suggestion`
  - `Test_Unknown_Option_With_Suggestion`

## Manual Test Examples
```bash
# Command typo with suggestion
$ git_like_app remoe
Error: Unknown command 'remoe'. Did you mean 'remote'?

# Option typo with suggestion
$ options_demo --prot
Error: Unknown option: prot. Did you mean '--port'?

# No close match
$ git_like_app foobar
Error: Unknown command 'foobar'.
```

## Dependencies
- Task 4.3: Distance Library Integration (provides `Aclida.CLI.Suggestions` package)
- Max distance: 3 (configurable in Suggestions package)
- Max suggestions: 3 (configurable in Suggestions package)

## Documentation Updated
- `docs/requirements/02-functional.sdoc`: FUNC-VAL-004 status changed from "Draft" to "Implemented"

## Notes
- The suggestion system gracefully handles edge cases (no matches, very short names, distant typos)
- Suggestions appear only when edit distance ≤ 3
- At most 3 suggestions shown, sorted by edit distance
