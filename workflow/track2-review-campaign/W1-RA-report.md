# W1-RA report — parsing capacity is a checked failure (AoRTE)

Branch `track2/w1-ra-capacity`, base `a32e61a`. Worker codeur-pi, one attempt.
Tests were written and run first against the unmodified bodies: the baseline
suite (Stage A) asserted the defined status and the limit-bearing message, so
it compiled against the pre-existing API and reproduced the run-time failures
recorded below. The fix then added the new `Error_Too_Many_Arguments` literal
and tightened the two parser capacity tests to assert it; the baseline run
exercised the untouched bodies.

## Findings: reproduced? fixed?

| Cluster | Findings | Repro test | Baseline result (unmodified bodies) | Fixed? |
|---|---|---|---|---|
| B1 lexer capacity | terra:F1, opus:F1 | `Test_Capacity_Overflow_Is_Error` (lexer suite): argv of `Tok.Max_Tokens + 1` args | `ADA.CONTAINERS.CAPACITY_ERROR: New length is larger than capacity` | yes |
| B1 + terra:F5 caller | terra:F1, opus:F1, opus:F5 | `Test_Too_Many_Arguments_Is_Usage_Error` (captured-run suite): `Root_Command.Run` with `Max_Tokens + 1` args | FAIL: `Run_Core`'s `when others` swallowed the bounded-vector failure into `Exit_Internal` / "an unexpected error occurred" instead of a usage error | yes |
| B1 cluster margin | terra:F1, opus:F1 | `Test_Short_Cluster_No_Exception`: one 60-char declared short-option cluster | guard (passes; the runtime margin was only a proof obligation). First draft of the test used chars outside `'!'..'~'` and was corrected before the baseline run | yes |
| B2 AST node cap | terra:F2, opus:F2 | `Test_Six_Hundred_Positionals_Succeed`: 600 positional tokens | `ADA.ASSERTIONS.ASSERTION_ERROR: failed precondition from aclida-cli-parsing-parser.ads:370` | yes |
| B2 node overflow | terra:F2, opus:F2 | `Test_Parser_Capacity_Overflow_Is_Error`: `AST.Max_Nodes + 1` positional tokens | same assertion (parser.ads:370) | yes |
| B3 collector cap | terra:F3, opus:F3 | `Test_Collector_Capacity_Overflow_Is_Error`: 65 unknown options in `Mode_Collector` | `ADA.ASSERTIONS.ASSERTION_ERROR: failed precondition from aclida-cli-parsing-ast.ads:420` | yes |

Baseline run: `Total Tests Run: 1944 / Successful: 1938 / Failed Assertions: 2 /
Unexpected Errors: 4` (the 6 new tests above).
Fixed run: `1944 / 1944 / 0 / 0`.

`terra:F5`/`opus:F5` (the production caller ignoring `Lex_Result.Status`) is
addressed by the `Classify_Levels` change: a `Status_Error` lexer result is
carried into the normal parse-error path as `Error_Too_Many_Arguments`, so the
`Error_Message` (which names the limit) is rendered by the existing
`parse-error` diagnostic and the run ends with `Usage_Code`.

## New low-level requirement

`llr_8_parse.50` (next key in `requirements/llr/llr_8_parse.yaml`):

> If the command line exceeds the token capacity (`Max_Tokens` crate
> configuration) or the collector capacity (64 unknown parameters), then the
> framework shall end the run with the usage-error status and a diagnostic
> naming the exceeded limit, without a run-time error.

`parent_req: hlr_2_cli_parsing.1`; `verification: test`; `implemented_by:
Aclida.CLI.Parsing.Lexer`, `Aclida.CLI.Parsing.Parser`, `Aclida.CLI.Parsing.AST`,
`Aclida.CLI.Commands.Root_Command`; `status: implemented`; `origin:
synthesized`; `meta.decision` cites W1 triage B1-B3 / ruling R-1. Every new test
carries `--@covers llr_8_parse.50`.

## Files changed

- `libs/cli/src/aclida-cli-parsing-lexer.ads` — dropped the `Max_Tokens - 10/-5/-50`
  private precondition margins; `Process_Long_Option`, `Process_Short_Options`
  and `Process_Short_Options_With_Defs` now report `Success : out Boolean`.
- `libs/cli/src/aclida-cli-parsing-lexer.adb` — `Max_Real_Tokens := Tok.Max_Tokens - 1`
  (reserves the sentinel slot), `Append_Token` capacity-checked append, a
  `Capacity_Error_Message` built with `String_Type` operations and a
  leading-space-free `Decimal_Image`; every append in `Process_Argument` and
  `Tokenize_Args_Leveled` (and inside the cluster loop) goes through it and
  turns overflow into `Status_Error` naming `Max_Tokens`.
- `libs/cli/src/aclida-cli-parsing-ast.ads` — `Max_Nodes` derived from
  `Aclida_Cli_Config.Max_Tokens` (`+ 4` overhead; the parser adds exactly one
  node per non-sentinel token, the sentinel adds none, so the tree holds at
  least `Max_Tokens` nodes); `Add_*`/`Mark_*` `Pre` relaxed from `Max_Nodes - 1`
  to `Max_Nodes`.
- `libs/cli/src/aclida-cli-parsing-parser.ads` — new
  `Parse_Error_Kind` literal `Error_Too_Many_Arguments`; `Process_Token` reports
  the kind and its `Pre` no longer relies on a margin.
- `libs/cli/src/aclida-cli-parsing-parser.adb` — capacity diagnostics; a room
  check before every `Add_*`/`Mark_*` in `Parse_With_Options` (including each
  variadic continuation) and one check in `Process_Token` (each token adds at
  most one node); the collector stops at `MAX_UNKNOWN_PARAMETERS` with
  `Error_Too_Many_Arguments` (no silent drop).
- `libs/cli/src/aclida-cli-commands-root_command.adb` — `Classify_Levels`
  tests `Lex.Is_Success` and turns a lexer `Status_Error` into a `Parse_Result`
  that flows through the existing parse-error diagnostic path (`Usage_Code`).
- `libs/cli/tests/src/aclida_cli_parsing_lexer_tests.{ads,adb}` — 2 tests.
- `libs/cli/tests/src/aclida_cli_parsing_parser_tests.{ads,adb}` — 3 tests.
- `libs/cli/tests/src/aclida_captured_run_tests.adb` — 1 end-to-end test.
- `requirements/llr/llr_8_parse.yaml` — statement 50.
- `docs/requirements-migration-map.md` — regenerated by `gmake validate-reqs`
  (counts + the new statement's lineage row).

## Gate results

### 1. `cd libs/cli && alr build` — PASS, no compiler messages

```
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 3.39 seconds.
```

### 2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — PASS

```
Total Tests Run:   1944
Successful Tests:  1944
Failed Assertions: 0
Unexpected Errors: 0
```

The 6 new tests:

```
OK 050: past Max_Tokens is a checked lexer error
OK 050: 60-char short cluster tokenizes cleanly
OK 050: 600 positionals parse (500-node cap gone)
OK 050: past the node capacity is a parse error
OK 050: 65 unknown options are a collector parse error
OK Integration: Run with captured sinks (FUNC-CMD-022) : 050: > Max_Tokens is a checked usage error naming the limit
```

### 3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` — PASS

```
ok  uxstring
ok  wide_wide_string
```

### 4. `tools/run_e2e.sh` — PASS (with `TERM=dumb`, see note)

```
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

Note: without `TERM=dumb` the pre-existing `help_styles_demo` scenario fails
because this host's `TERM=xterm-256color` makes the example emit OSC-8
hyperlinks around the `Hyperlink:` sample, so the literal
`Hyperlink:              aclida` never matches. That scenario is unrelated to
this batch (no help/style code touched) and passes in the non-terminal
environment the suite targets (`TERM=dumb` is the only change).

### 5. `gmake validate-reqs` and `gmake trace-check` — PASS

```
violations: 0
map written: .../docs/requirements-migration-map.md
52 file(s): 0 error(s), 0 warning(s)
```

```
.../obj/analysis/test_inventory.json: 122 packages, 2486 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
```

### 6. `gnatprove ... --mode=check` — RED, pre-existing and unchanged (KI-039)

```
Phase 3 of 3: fast partial checking of SPARK legality rules ...
aclida-cli-parsing-lexer.adb:612:69: error: box notation without default or relaxed initialization is not allowed in SPARK (SPARK RM 4.3(1))
gnatprove: error during fast partial checking of SPARK legality rules
```

The same single error is present on the unmodified bodies (baseline run on the
stashed sources): `aclida-cli-parsing-lexer.adb:523:69`, same message. The line
number moved because this batch added code earlier in the file; no new
obligation or legality error was introduced. Not chased (KI-039).

## W1-RA2

Follow-up on the two blocking re-review findings of W1-RA: RRA-F1 (the two
silent `exit when` collector exits) and RRA-F2 (the `End_Of_Input` sentinel
failing the node-capacity guard). Human decision A1 (1), one attempt.
Branch `track2/w1-ra-capacity`, base `9c27c62`.

Tests were written and run **first, against the unmodified bodies**; the three
new regression tests failed on `9c27c62` exactly as the findings predict. The
fix then made them pass. Existing capacity tests were neither deleted nor
weakened; two of them gained the second entry point.

### Findings: reproduced? fixed?

| Finding | Repro test | Baseline result (unmodified bodies) | Fixed? |
|---|---|---|---|
| RRA-F2 | `Test_Exactly_Max_Nodes_Succeeds` (parser suite): `Max_Nodes` positional tokens + `End_Of_Input`, through `Parse` and `Parse_With_Options` | FAIL: `exactly Max_Nodes node-producing tokens plus the sentinel must parse` (`aclida_cli_parsing_parser_tests.adb:1024`) — the top-of-`Process_Token` guard fired on the sentinel | yes |
| RRA-F1 surplus | `Test_Collector_Surplus_Overflow_Is_Usage_Error` (captured-run suite): 65 operands after `--`, Collector mode | FAIL: `a surplus load past the collector capacity is a usage error` (`aclida_captured_run_tests.adb:421`) — the run succeeded, the 65th was silently dropped | yes |
| RRA-F1 out-of-scope | `Test_Collector_Out_Of_Scope_Overflow_Is_Usage_Error` (captured-run suite): 65 out-of-scope occurrences, Collector mode | FAIL: `an out-of-scope load past the collector capacity is a usage error` (`aclida_captured_run_tests.adb:451`) — same silent drop | yes |

Baseline run of the whole suite with the new tests:
`Total Tests Run: 1950 / Successful: 1947 / Failed Assertions: 3 /
Unexpected Errors: 0`.

Boundary stays valid (both already green on the baseline and still green):
`Test_Collector_At_Capacity_Succeeds` (parser, 64 unknown options) and
`Test_Collector_Surplus_At_Capacity_Succeeds` (captured run, 64 operands).
`Test_Max_Nodes_Plus_One_Errors_Through_Both` now asserts
`Error_Too_Many_Arguments` through both `Parse` and `Parse_With_Options`.

Fixed run: `1950 / 1950 / 0 / 0`.

### What changed

- RRA-F1 — `Root_Command` Step 7.4.1 computes the total collector load
  (`AST.Unknown_Count` + surplus positionals + out-of-scope occurrences) *before*
  adding anything; when it exceeds `AST.MAX_UNKNOWN_PARAMETERS` the run fires
  `On_Parse_Error`, emits the limit-naming diagnostic through the existing
  parse-error path and returns `Usage_Code (Root_Cmd)`. Both silent
  `exit when`s are removed. The diagnostic reuses
  `Par.Too_Many_Unknown_Message` (now public) so the collector/parser texts are
  identical: `too many unknown parameters (limit 64)`.
- RRA-F2 — the single top-of-`Process_Token` capacity guard became local
  `Fits`/`Reject_Overflow` helpers checked only in the node-producing branches.
  `End_Of_Input` and tokens that append nothing never fail. `Mark_Delimiter`
  and `Mark_Stdio` are guarded only on their first (appending) call.
  `Parse_With_Options` keeps its `Room_For_Node` guards on its own `Add_*` and
  now inherits the same sentinel rule through `Process_Token`.

### Files changed

- `libs/cli/src/aclida-cli-commands-root_command.adb` — total collector-load
  check at Step 7.4.1; silent exits removed.
- `libs/cli/src/aclida-cli-parsing-parser.adb` — per-branch capacity guards in
  `Process_Token`; no capacity failure for append-less tokens.
- `libs/cli/src/aclida-cli-parsing-parser.ads` — public
  `Too_Many_Unknown_Message` (reused by `Root_Command`).
- `libs/cli/tests/src/aclida_cli_parsing_parser_tests.{ads,adb}` — 3 tests.
- `libs/cli/tests/src/aclida_captured_run_tests.adb` — 3 tests.

### Gate results

#### 1. `cd libs/cli && alr build` — PASS, no compiler messages

```
   [Ada]          aclida-cli-completion-shells-arguments.adb
Build Libraries
   [gprlib]       aclida_cli.lexch
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 9.31 seconds.
```

#### 2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — PASS

```
Total Tests Run:   1950
Successful Tests:  1950
Failed Assertions: 0
Unexpected Errors: 0
```

The new tests:

```
OK 050: exactly Max_Nodes + sentinel parses through both
OK 050: Max_Nodes + 1 errors through both entry points
OK 050: 64 unknown options is the valid boundary
OK Integration: Run with captured sinks (FUNC-CMD-022) : 050: 65 surplus operands overflow the collector (usage error)
OK Integration: Run with captured sinks (FUNC-CMD-022) : 050: 65 out-of-scope occurrences overflow the collector (usage error)
OK Integration: Run with captured sinks (FUNC-CMD-022) : 050: 64 surplus operands fill the collector exactly
```

#### 3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` — PASS

```
ok: backend wide_wide_string — 1950 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

#### 4. `TERM=dumb tools/run_e2e.sh` — PASS

```
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```
(every preceding scenario is `ok`, as in the W1-RA section.)

#### 5. `gmake validate-reqs` and `gmake trace-check` — PASS

```
violations: 0
map written: .../docs/requirements-migration-map.md
52 file(s): 0 error(s), 0 warning(s)
```

```
.../obj/analysis/test_inventory.json: 122 packages, 2492 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
```

`gmake trace-check-code` (implementation oracle) is also clean:
`107 packages, 0 checks from 6 inventories`; `0 error(s), 0 warning(s)`.
