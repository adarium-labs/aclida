# W1-RD report — parsing error channel unification (T1 + T2) + T3 partial

Branch `track2/w1-rd-error-channel`, base `f150f5c` (W1-RA + W1-RA2 + RB, all
re-reviews SHIPS). Worker codeur-pi, one attempt. Packet
`workflow/track2-review-campaign/W1-RD-packet.md` (commit `0853d79`).

## Goal

The lexer and the parser report failures through one error shape that cannot
be built incoherently, every advertised error state is reachable (or gone),
the two tokenizing pipelines agree on short-option clusters, and the internal
state types are no longer public API.

## Final types (one error channel)

`Aclida.CLI.Parsing` (the parent; not `pragma Pure` any more because
`Parse_Diagnostic` holds `String_Type`):

```ada
type Parse_Error_Kind is
  (Error_Unknown_Option, Error_Missing_Value,
   Error_Too_Many_Arguments, Error_Unexpected_Value);

type Parse_Diagnostic is record
   Kind     : Parse_Error_Kind;
   Message  : String_Type;
   Token    : String_Type := Empty_String;
   Is_Long  : Boolean := False;
   Loc      : Source_Loc := No_Loc;
   Position : Natural := 0;
end record;
```

- `Error_None` and `Error_Other` are gone (no producer); every remaining
  literal has one: the lexer's capacity overflow and the parser's node and
  collector overflows emit `Error_Too_Many_Arguments`; `Parse_With_Options`
  emits `Error_Unknown_Option`, `Error_Missing_Value` and
  `Error_Unexpected_Value`.
- `Tokenize_Result (Status : Tokenize_Status := Status_Success)` carries
  `Error : Parse_Diagnostic` in the `Status_Error` variant (tokens always).
- `Parse_Result (Status : Parse_Status := Parse_Success)` carries
  `Error : Parse_Diagnostic` in the `Parse_Error` variant (tree always).
  `Parse_Incomplete` is deleted.
- Both packages keep `Is_Success`, gain `Is_Error` and
  `Error_Of (... ) return Parse_Diagnostic with Pre => Is_Error (...)`, so a
  diagnostic is read only on the failure path. `Parser` re-exports the type
  names as subtypes (`Parse_Error_Kind`, `Parse_Diagnostic`).
- `Parse_String` forwards the lexer diagnostic (`Lex.Error_Of`) into the same
  parser error shape; `Root_Command` emits every parse error from
  `Par.Error_Of (Parse_Result)`.

## State encapsulation and deletions

`Lexer_State`, `Lexer_Context` and `Parser_State`, `Parser_Context` moved to
the private parts; both `Initial_Context` constants live in the private part.
`Quote_Kind` is deleted (its only user was `Current_Quote`).

| Deleted | Evidence (grep over `libs/`, production + tests) |
|---|---|
| `Process_Quoted_String` (spec + body) | only its declaration and body matched; no caller |
| `Is_Flag_Like_Char` (body) | only `All_Short_Option_Chars` used it; that helper now calls `Is_Valid_Short_Option_Char` (the declaration-aware predicate), so it has no caller |
| `type Quote_Kind` | only the `Current_Quote` field named it |
| `Lexer_Context` fields `Current_Quote`, `Escape_Next`, `Short_Opt_Index`, `Current_Arg` | no read or write anywhere |
| `Parser_Context` fields `Pending_Option`, `Has_Pending` | no read or write anywhere |
| `Parse_Status` literal `Parse_Incomplete` | no producer; the parser never needs more input |
| `Parser_State` literal `State_Error` | no producer; a failure is a returned result, not a state |
| `Parse_Error_Kind` literals `Error_None`, `Error_Other` | `grep Error_None`/`Error_Other` finds no producer |

`Tokenize_Args` / `Tokenize_Args_With_Options` / `Tokenize` / `Parse` /
`Parse_String` are kept (human A1 (3): do not delete the string pipeline).
Merging the two pipelines is a **post-release design decision** (human
A1 (3)); this batch only makes their cluster rule agree.

## Changed assertions (each with the reason)

The cluster rule changed intentionally (packet SPEC §4): the declaration-free
string pipeline treats every valid short-option character of a cluster as a
short option, matching `Tokenize_Args_With_Options` for flags; only `=`
separates an attached value.

| Test | Before | After | Why the strength is kept |
|---|---|---|---|
| `Test_Short_Option_With_Attached_Value` → `Test_Short_Option_Cluster_Digits` (lexer .ads/.adb) | `-ooutput.txt` → `[Short o, Value "output.txt"]` | `-n5` → `[Short n, Short 5]` | The `=`-attached value is still asserted by `Test_Short_Option_With_Equals_Value` (`-o=output.txt`); the new test pins the canonical `-n5` rule |
| `Test_Short_Option_With_Value` (parser) | `-ooutput.txt` | `-o=output.txt` | Same three assertions (1 option, handle `o`, value `output.txt`) |
| `Test_Mixed_Options_And_Args` (parser) | `-ooutput.txt` | `-o=output.txt` | Same counts and value assertion |
| `Test_Complex_Command` (parser) | `-n3` | `-n=3` | Same counts (1 flag, 2 options, 2 args) |
| `Test_Parse_String_Complex` (parser) | `-ooutput.txt` | `-o=output.txt` | Same counts |
| `Test_Git_Style_Command` (POSIX) | `-ofile.txt` | `-o=file.txt` | Same flag/option assertions |
| Capacity / collector / flag error assertions (parser) | `Result.Error_Kind`, `Result.Error_Message` | `Error_Kind (Result)`, `Error_Message (Result)` helpers over `Par.Error_Of` | Same predicates and messages; only the access path changed with the variant |
| Parser message identity tests (i18n) | `Result.Error_Message` (6 sites) | `Par.Error_Of (Result).Message` | Same exact-message golden assertions |
| `Test_Capacity_Overflow_Is_Error` (lexer) | `Status_Error` + `Result.Error_Message` | adds `Is_Error (Result)` and uses `Error_Of (Result).Message` | Strengthened by the extra `Is_Error` assertion |

No test was deleted or skipped. Test count is unchanged: 1959.

## Requirement changes

None. `grep -n "n5"` shows no LLR statement describing the declaration-free
short cluster, so no requirement was amended. `gmake validate-reqs` and
`gmake trace-check` are green (below); the parsing `@relation` tags and
`--@covers` are unchanged.

## Files changed

- `libs/cli/src/aclida-cli-parsing.ads` — `Parse_Error_Kind`,
  `Parse_Diagnostic`; `pragma Pure` removed.
- `libs/cli/src/aclida-cli-parsing-lexer.ads` / `.adb` — discriminated
  `Tokenize_Result`, `Error_Of`, private state types, cluster rule,
  deletions.
- `libs/cli/src/aclida-cli-parsing-parser.ads` / `.adb` — discriminated
  `Parse_Result`, `Error_Of`, private state types, diagnostic construction.
- `libs/cli/src/aclida-cli-parsing-tokens.ads`,
  `libs/cli/src/aclida-cli-parsing-ast.ads` — redundant `with`/`use` of
  `String_Types` removed (the parent's `use` is visible to the children).
- `libs/cli/src/aclida-cli-commands-root_command.adb` — lexer/parser
  diagnostics through `Error_Of`.
- tests: `aclida_cli_parsing_lexer_tests.{ads,adb}`,
  `aclida_cli_parsing_parser_tests.adb`, `aclida_posix_compliance_tests.adb`,
  `aclida_i18n_tests.adb`.
- `docs/adr/0030-diagnostic-value-and-rendering.md` — dated amendment.

## Gates

### 1. `cd libs/cli && alr build` and `alr build --release`

No Aclida-source compiler message; only the dependency `shared.gpr` "no
sources of language Ada" note that is present on the base too.

```
### GATE 1a
Build Libraries
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 9.33 seconds.

### GATE 1b
Build Libraries
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 18.81 seconds.
```

### 2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Success: Build finished successfully in 29.60 seconds.

Total Tests Run:   1959
Successful Tests:  1959
Failed Assertions: 0
Unexpected Errors: 0
```

### 3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Total Tests Run:   1959
Successful Tests:  1959
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1959 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

### 4. `TERM=dumb tools/run_e2e.sh`

```
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

28 `ok` lines, 0 `FAIL`, exit 0.

### 5. `libs/docgen` and parsing examples

`libs/docgen` builds; the only `libs/cli/examples/*` that `with`s a parsing
unit is `libs/cli/examples/advanced_parsing` (grep over `examples/`):

```
Building aclida_docgen ... Success: Build finished successfully in 0.84 seconds.
Building advanced_parsing ... Success: Build finished successfully in 0.82 seconds.
```

### 6. `gmake validate-reqs` and `gmake trace-check`

```
violations: 0
52 file(s): 0 error(s), 0 warning(s)
```

`trace-check`:

```
obj/analysis/code_inventory.json: 107 packages, 0 checks from 6 inventories
obj/analysis/test_inventory.json: 122 packages, 2501 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
```

## Verdict

All six gates pass; 1959/1959 tests on `standard` and on `uxstring` and
`wide_wide_string`; 28/28 e2e scenarios. Ready for re-review.
