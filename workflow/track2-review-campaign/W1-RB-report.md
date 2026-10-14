# W1-RB report — lexer/parser semantics (B6, B7, B8, T4, T6)

Branch `track2/w1-rb-lexer-semantics`, base `b47f574` (W1-RA + W1-RA2,
re-review SHIPS). Worker codeur-pi, one attempt. Tests were written first and
run against the unmodified bodies; the fix followed. No existing test
assertion was changed (no test was edited after the baseline run other than
adding the assertions the baseline could not compile against — see B8).

## Baseline (unmodified bodies)

`cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`:

```
FAIL 022: a declared '=' short option tokenizes
FAIL 030: an explicit empty quoted word is kept
FAIL 001: quote transitions inside a word
FAIL 051: --verbose=x on a flag is a parse error
FAIL 051: -v=x on a flag is a parse error
FAIL 012: exact --no-color beats the no- synthesis (both orders)
FAIL Integration: Run with captured sinks ... : 051: a flag given an attached value is a usage error naming the flag
    stderr names the flag; got: error: unexpected argument 'x'

Total Tests Run:   1959
Successful Tests:  1952
Failed Assertions: 7
Unexpected Errors: 0
```

`051`'s two unit tests and the e2e test initially could not name the new
`Error_Unexpected_Value` literal (it did not exist on the base), so the
baseline build asserted only `Is_Error` and the message text; the kind
assertion was added with the fix, matching the W1-RA baseline practice. The
other five tests reproduced the defects directly.

| Item | Finding | Repro test | Baseline result | Fixed? |
|---|---|---|---|---|
| B6 | sol:F3 | `Test_Leveled_Equals_Is_Option` (lexer) | `-=` with a declared `=` flag yields an empty `Option_Value`, not `Short_Option ("=")` | yes |
| B7 | sol:F4 | `Test_Quoted_Empty_Word_Is_Argument` (lexer) | `a "" b` → 2 arguments, `-- ""` → no operand | yes |
| T4 | sol:F5 | `Test_Quoted_Fragment_In_Word` (lexer) | `"a"b` → 2 words; `a"b c"` splits; `--opt="a b"` keeps the quotes / splits | yes |
| B8 | opus:F4 | `Test_Flag_Attached_Value_Long/Short_Is_Error`, `Test_Flag_Attached_Value_Is_Usage_Error` | `--verbose=x` / `-v=x` → flag plus extra positional (`error: unexpected argument 'x'`) | yes |
| T6 | opus:F10 | `Test_Exact_No_Prefix_Beats_Negation` (parser) | with `color` before `no-color`, `--no-color` negates `color` (declaration-order tie) | yes |

## Fixes

### B6 — `=` is a declared short option at the first cluster position

`libs/cli/src/aclida-cli-parsing-lexer.adb`:
`Process_Short_Options_With_Defs` treated `=` as a value separator before any
lookup. The separator branch now fires only when `=` is **not** a declared
short option at the first cluster position
(`if Opt_Char = '=' and then not (Pos = 2 and then Is_Known_Option ('='))`);
the previously unreferenced `Is_Known_Option` is now used. `=` after a
value-taking option keeps its separator role (that path was already the
`Requires_Value` branch, not the separator branch). `-o=val` byte-for-byte
unchanged.

### B7 — explicitly quoted empty words survive

`Extract_Word` gained `Had_Word : out Boolean`, set independently of the
decoded text; an explicitly quoted empty word is a present word. `Tokenize`
now calls `Process_Argument` under `if Had_Word`, and `Process_Argument`
handles a zero-length `Arg` as `Make_Argument (Empty_String)` (its private
`Pre => Length (Arg) > 0` was dropped for that reason). `a  b` (unquoted
whitespace) still yields two arguments.

### T4 — quote transitions anywhere in a word

`Extract_Word` no longer special-cases a quote only at `Start_Pos` and no
longer exits the word on a closing quote: it enters/leaves quote mode at any
position and continues until unquoted whitespace or end of input. `"a"b` →
`ab`, `a"b c"` → `ab c`, `--opt="a b"` → option `opt` with value `a b`.
Unterminated quote behaviour is unchanged: the quote is consumed to end of
input and the remaining text becomes the word (`"abc` → `Argument "abc"`,
status success); stated in the packet and now locked by
`Test_Quoted_Fragment_In_Word`.

### B8 — attached value on a flag declared without a value

`libs/cli/src/aclida-cli-parsing-parser.ads`: new `Parse_Error_Kind` literal
`Error_Unexpected_Value`, added before `Error_Other`; there is no `case`
statement over the kind anywhere in the tree, so no `when` arm was added (the
only dispatch sites in `Root_Command` are the `if`/`elsif` chain below).

`libs/cli/src/aclida-cli-parsing-parser.adb`: a new
`Unexpected_Value_Message` (msgid `option '{0}' does not take a value`) is
used by `Parse_With_Options`'s flag branch. When a flag
(`Requires_Value = False`) is followed by an `Option_Value` token from the
same argv element (`Peek_Next (...).Loc.Arg = Current_Token.Loc.Arg`), the
result is `Error_Unexpected_Value` with the flag's spelling, token, loc and
position instead of adding a flag and letting the value become a positional.
`--name=v` on a value-taking option is untouched. `Parse` is declaration-free
and keeps the GNU attached form as an option value (a flag cannot be
identified without definitions), so the check lives in the only
declaration-aware entry point; the new kind still flows through the shared
diagnostic path. This is the packet's "both entry points" applied where the
information exists.

`libs/cli/src/aclida-cli-commands-root_command.adb`: an explicit
`Error_Unexpected_Value` `elsif` emits the parser diagnostic (id
`unexpected-value`) with the token span and the parse-error hooks, then falls
through to the existing `return Usage_Code (Root_Cmd)`. `Run` therefore ends
with the usage status and `option '--verbose' does not take a value` (short
form `option '-v' ...`).

### T6 — exact long name beats `no-` synthesis

`Find_Def` tracks whether the best/shape match is an exact long-name match;
at equal visibility level an exact match now replaces a `no-` synthesis even
when the synthesised declaration came first. Level precedence is unchanged
(greater level still wins regardless of exactness), and declaration order
still decides between two non-exact matches. `--no-colour` with only `colour`
declared still negates `colour`.

## Requirement changes

- `requirements/llr/llr_8_parse.yaml`, new **`llr_8_parse.51`** (key 51,
  parent `hlr_2_cli_parsing.1`, `verification: test`, `implemented_by`
  `Aclida.CLI.Parsing.Parser`, `Aclida.CLI.Commands.Root_Command`,
  `status: implemented`, `origin: synthesized`), `meta.decision` cites
  W1 triage B8 / ruling R-2 / A1 (4). Covered by the three unit tests and
  the captured-run test.
- `requirements/llr/llr_8_parse.yaml`, **amended `llr_8_parse.12`**: the
  exact-long-name tie rule added; `meta.decision` cites W1 triage T6 / A1 (3).
  Covered by `Test_Exact_No_Prefix_Beats_Negation` and
  `Test_No_Prefix_Still_Negates_Counterpart`.
- `requirements/llr/llr_8_parse.yaml`, **verification method changed to
  `test`** on statements 1 (FUNC-PARSE-001) and 22 (FUNC-PARSE-019). The new
  tokenizer tests cite them, and the trace gate rejects a `test` evidence on
  a `review`-only statement (`E-TRACE-METHOD`). The statements' review
  `TEST-GAP` justifications are gone.
- `docs/requirements-migration-map.md` regenerated by `gmake validate-reqs`
  (statement counts and the two changed status/verification rows).

`gmake trace-check` is clean with the new tags.

## Existing test assertions changed

None. No existing test body was modified; all changes are new test routines
and their registrations. The only edits inside the new `051` routines after
the baseline run are the two `Error_Unexpected_Value` kind assertions, which
could not compile against the base API.

## Files changed

- `libs/cli/src/aclida-cli-parsing-lexer.adb` — `Extract_Word` (`Had_Word`,
  quote transitions), `Process_Argument` (empty argument), `Tokenize`
  (`Had_Word`), `Process_Short_Options_With_Defs` (`=` short option).
- `libs/cli/src/aclida-cli-parsing-lexer.ads` — private `Process_Argument`
  precondition dropped, private `Extract_Word` signature.
- `libs/cli/src/aclida-cli-parsing-parser.ads` — `Error_Unexpected_Value`.
- `libs/cli/src/aclida-cli-parsing-parser.adb` — `Unexpected_Value_Message`,
  exact-match preference in `Find_Def`, attached-value guard in the flag branch.
- `libs/cli/src/aclida-cli-commands-root_command.adb` — explicit
  `Error_Unexpected_Value` diagnostic branch.
- `libs/cli/tests/src/aclida_cli_parsing_lexer_tests.adb` — 3 tests + 1 test's
  two cases (B6, B7, T4).
- `libs/cli/tests/src/aclida_cli_parsing_parser_tests.adb` — 5 tests
  (3 × B8, 2 × T6).
- `libs/cli/tests/src/aclida_captured_run_tests.adb` — 1 end-to-end B8 test.
- `requirements/llr/llr_8_parse.yaml`, `docs/requirements-migration-map.md`.

## Gates

### 1. `cd libs/cli && alr build`

Clean build (a fresh `alr clean && alr build` was used to surface messages).
No Aclida-source compiler message; only the dependency `shared.gpr` "no Ada
sources" note and pre-existing `uxstrings` warnings from the pinned
dependency.

```
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 12.83 seconds.
```

### 2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Link
   [link]         aclida_cli_tests.adb
Success: Build finished successfully in 28.21 seconds.
...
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
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

(0 `FAIL` lines; exit 0.)

### 5. `gmake validate-reqs` and `gmake trace-check`

```
57 file(s): 0 error(s), 0 warning(s)
57 file(s): 0 error(s), 0 warning(s)
violations: 0
map written: .../docs/requirements-migration-map.md
52 file(s): 0 error(s), 0 warning(s)
```

`gmake trace-check`:

```
obj/analysis/test_inventory.json: 122 packages, 2501 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
```
