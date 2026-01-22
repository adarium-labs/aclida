# Task 7.5.5: Add ++ Variadic Separator

## Metadata
```yaml
task_id: "Task 7.5.5"
task_title: "Add ++ Variadic Separator"
agent: "Agent_Parsing"
status: completed
started: 2025-12-28
completed: 2025-12-28
important_findings: false
compatibility_issues: false
ad_hoc_delegation: false
```

## Summary

Implemented support for the `++` delimiter to mark end of variadic argument values, allowing variadic arguments/options at any position by explicitly marking where their values end.

## Details

### Step 1: Token Type (Tokens Package)
- Added `Variadic_Sep` to `Token_Kind` enumeration in `aclida-cli-parsing-tokens.ads`
- Added `Make_Variadic_Sep` constructor function returning `"++"` token
- Added `Is_Variadic_Sep` query function
- Updated package documentation

### Step 2: Lexer Recognition
- Added `Is_Variadic_Sep_String` function in `aclida-cli-parsing-lexer.ads`
- Updated `Process_Argument` in lexer body to recognize `++` and emit `Variadic_Sep` token
- Key difference from `--`: The `++` does NOT change lexer state, allowing normal parsing to continue after it

### Step 3: Parser/AST Handling
- Added `Node_Variadic_Sep` to `AST_Node_Kind` enumeration
- Added `Has_Variadic_Sep` field to `Parse_Tree` record
- Added `Make_Variadic_Sep_Node` function
- Added `Mark_Variadic_Sep` procedure
- Updated parser's `Process_Token` to call `Mark_Variadic_Sep` when encountering `Variadic_Sep` token

### Step 4: Help Text
- Added global `++` usage hint in `Build_Usage` function (USAGE section)
- Hint appears when command has options or accepts arguments
- Mentions both positional arguments and options

### Step 5: Tests
- Added 6 lexer tests for variadic separator tokenization
- Added 4 parser tests for AST handling
- All 437 tests pass

## Output

### Files Created/Modified

**Modified:**
- `libs/cli/src/aclida-cli-parsing-tokens.ads` - Token type, constructor, query function
- `libs/cli/src/aclida-cli-parsing-lexer.ads` - `Is_Variadic_Sep_String` function, documentation
- `libs/cli/src/aclida-cli-parsing-lexer.adb` - `++` recognition in `Process_Argument`
- `libs/cli/src/aclida-cli-parsing-ast.ads` - Node kind, parse tree field, procedures
- `libs/cli/src/aclida-cli-parsing-ast.adb` - `Mark_Variadic_Sep`, `Empty_Tree`, `Nodes_Equal`
- `libs/cli/src/aclida-cli-parsing-parser.ads` - Documentation updates
- `libs/cli/src/aclida-cli-parsing-parser.adb` - `Process_Token` case for `Variadic_Sep`
- `libs/cli/src/aclida-cli-help.adb` - Global `++` usage hint in `Build_Usage`
- `libs/cli/tests/src/aclida_cli_parsing_lexer_tests.ads` - 6 new test declarations
- `libs/cli/tests/src/aclida_cli_parsing_lexer_tests.adb` - 6 new test implementations
- `libs/cli/tests/src/aclida_cli_parsing_parser_tests.ads` - 4 new test declarations
- `libs/cli/tests/src/aclida_cli_parsing_parser_tests.adb` - 4 new test implementations

## Issues

None encountered.

## Next Steps

- The semantic interpretation of `++` (which variadic argument/option gets terminated) will be handled at the command execution/binding layer
- Consider adding documentation/examples in user-facing docs
