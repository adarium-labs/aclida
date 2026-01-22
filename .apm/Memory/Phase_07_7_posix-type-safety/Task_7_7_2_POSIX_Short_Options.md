---
agent: Agent_Parsing
task_ref: Task 7.7.2
status: Completed
ad_hoc_delegation: false
compatibility_issues: false
important_findings: true
---

# Task Log: Task 7.7.2 - Implement POSIX-Compliant Short Option Parsing

## Summary
Implemented full POSIX short option syntax per Utility Conventions (https://pubs.opengroup.org/onlinepubs/9799919799/), enabling:
- `-p1234` (option with attached value, no space)
- `-vp1234` (flags then option with value)
- `-abc` (multiple combined flags)
- `-abcovalue` (flags followed by option with attached value)

## Details

### Problem Identified
The existing lexer used `All_Option_Letters` heuristic which worked for `-p1234` (digits trigger attached value) but failed for `-ftext` (all letters treated as combined flags, not option+value).

### Solution: Option-Aware Tokenization
Created a new tokenization path that uses option definitions to correctly distinguish flags from options:

1. **New Types** (`aclida-cli-parsing-lexer.ads` lines 199-236):
   ```ada
   type Lexer_Option_Def is record
      Short_Name     : Character;  --  Short option character
      Requires_Value : Boolean;    --  True if option expects a value
   end record;

   type Lexer_Option_Def_Array is array (Positive range <>) of Lexer_Option_Def;

   function Tokenize_Args_With_Options
     (Args : String_Vectors.Vector; Option_Defs : Lexer_Option_Def_Array)
     return Tokenize_Result;
   ```

2. **Processing Logic** (`aclida-cli-parsing-lexer.adb` lines 302-395):
   `Process_Short_Options_With_Defs` scans each character in combined short options:
   - If character's option requires a value, remainder becomes the value
   - Otherwise, emit as Short_Option token and continue

3. **Parser Integration** (`aclida-cli-commands-root_command.adb` lines 774-835):
   Modified `Run()` to build `Lexer_Option_Def_Array` before tokenization, enabling correct POSIX-compliant parsing.

## Important Finding
The heuristic-based approach (`All_Option_Letters`) cannot correctly handle all POSIX patterns. Option-aware tokenization (using registered option definitions) is required for full POSIX compliance, particularly for distinguishing `-ftext` (option f with value "text") from combined flags.

## Output
- Modified files:
  - `libs/cli/src/aclida-cli-parsing-lexer.ads` - Added types and function declarations
  - `libs/cli/src/aclida-cli-parsing-lexer.adb` - Added implementations
  - `libs/cli/src/aclida-cli-commands-root_command.adb` - Updated tokenization flow
  - `libs/cli/src/aclida-cli-context.ads` - Fixed SPARK_Mode aspect placement
  - `libs/cli/src/aclida-cli-context.adb` - Added SPARK_Mode to procedure body
  - `libs/cli/tests/src/aclida_cli_parsing_lexer_tests.ads` - Added 7 test declarations
  - `libs/cli/tests/src/aclida_cli_parsing_lexer_tests.adb` - Added 7 test implementations
  - `libs/cli/examples/options_demo/src/options_demo.adb` - Updated documentation

- All 7 new POSIX tests pass:
  - Test_Option_Aware_Numeric_Value
  - Test_Option_Aware_Letter_Value
  - Test_Option_Aware_Flag_Then_Option
  - Test_Option_Aware_Multi_Flag_Then_Option
  - Test_Option_Aware_All_Flags
  - Test_Option_Aware_Missing_Value
  - Test_Option_Aware_No_Defs_Fallback

## Issues
Minor SPARK_Mode aspect placement errors were fixed during implementation (cannot apply SPARK_Mode to individual type declarations within a package).

## Next Steps
None - all POSIX short option patterns now work correctly with both examples (flags_demo and options_demo).
