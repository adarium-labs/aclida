# R2-T report — real tests for the statements R2 left without honest evidence (A37, A38, A40)

Worker: R2-T. Worktree `~/.paseo/worktrees/17iq30tk/track2-r2-t`, branch `track2/r2-t`,
from `track2/r2-retag` @ `bf625a8`. Packet:
`workflow/track2-review-campaign/R2-T-packet.md` (ITEMS 1–10, RULES 1–7, GATE 1–5).

## Outcome

`gmake trace-check` is down from the 11 statements of the packet to **exactly
`llr_20_shell.32`** (A39 — the application-registered-shell API does not exist yet;
left uncovered, not waived). No new library code. One **CODE DEFECT** found by item 9
(kept out of the commit, reported below).

## CODE DEFECT

Item 9 — `Split_By_Delimiter ("")` / `Parse_And_Validate` vs `llr_8_parse.49`
("splitting `""` into one empty value for a delimited option"). The statement-implied
test (kept out of this commit, as Rule 3 requires) is verbatim:

```ada
   procedure Test_Empty_Raw_Counts_One_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.49
      pragma Unreferenced (T);
      Values : Value_List;
      Result : Arity_Result;
   begin
      Result := Parse_And_Validate (Empty_String, Comma_Delimiter, One_Plus, Values);
      Assert
        (Value_Count (Values) = 1,
         "llr_8_parse.49: an empty raw value SHALL split to one empty value, got" & Value_Count (Values)'Image);
      Assert (To_Latin_1 (Get_Value (Values, 1)) = "", "llr_8_parse.49: the single value SHALL be empty");
      Assert (Result.Is_Valid, "llr_8_parse.49: one empty value SHALL satisfy a One_Or_More arity");
   end Test_Empty_Raw_Counts_One_Value;
```

Runtime failure, verbatim:

```
FAIL Delimiter Parsing Tests : Empty raw value counts as one value (030)
    llr_8_parse.49: an empty raw value SHALL split to one empty value, got 0
```

Cause: `Aclida.CLI.Arity.Split_By_Char` (called by `Split_By_Delimiter`) returns
`Empty_Value_List` for a zero-length input (`aclida-cli-arity.adb`, early `if Input_Len
= 0 then return Empty_Value_List;`), so `Parse_And_Validate (Empty_String, Comma,
One_Plus, Values)` yields `Value_Count = 0` and `Result.Is_Valid = False` instead of one
empty value. The user-facing option path (`Arguments.Split_Option_Value`) is not
affected; the defect is on the `Aclida.CLI.Arity` side, which `llr_8_parse.49` lists in
`implemented_by`. Not fixed (Rule 3 / Rule 1: no library change).

## Items

1. **`llr_3_hooks.7`** — kept the prior worker's
   `Test_On_Initialize_Runs_First_Once_Even_On_Invalid_Line`
   (`aclida_cli_hooks_tests.adb`, registered). It registers `On_Initialize` last and at
   the lowest priority, then runs four lines (valid `sub`, empty ``, unknown option
   `--bogus`, unknown word `nosuchcmd`) and asserts the order log begins
   `init, pre_parse`, that `init` appears exactly once, and that the run reaches the
   point the line implies. Detects: `On_Initialize` not running on empty/invalid lines,
   running more than once, or running after parsing. Kept unchanged; it builds and
   passes on all five backends.
2. **`llr_8_parse.7`** — kept `Test_Subcommand_Has_Priority_Over_Positional`
   (`aclida_delimiter_dispatch_tests.adb`): a root declaring both sub-command `x` and a
   positional, in command and hybrid modes; `x` selects the sub-command and is never
   bound to the positional; a non-matching word follows `llr_8_parse.27`. Detects: a
   positional winning over a same-named sub-command.
   Full tag audit of the file (ADDENDUM a): the dominant fault was "one acceptance
   clause tested, every sibling statement cited". Retagged narrow:
   - 15 routines dropped `llr_8_parse.7` (they do not create the conflict): the AST /
     delimiter / early-exit routines keep `llr_8_parse.8`, the two pure controls and the
     help/variadic controls became `none:` with a specific reason.
   - `Test_Delimiter_Operand_Without_Positional_Is_Unexpected`: `…26 …27 …28 …8` →
     `llr_8_parse.26 llr_8_parse.8` (it asserts the surplus error, never unknown-command,
     and is not a Permissive/Collector run).
   - `Test_Leaf_Sub_Extra_Is_Unexpected`, `Test_Direct_Surplus_Is_Unexpected`,
     `Test_Surplus_After_Delimiter_Reports_First_Only`,
     `Test_Unknown_Command_On_Builtins_Only_Root`, `Test_Unexpected_Msgid_Routed_Through_Callback`,
     `Test_Unexpected_Argument_Non_ASCII_Token` → `llr_8_parse.26` only (each asserts
     the strict surplus usage error; `Assert_Unexpected` also asserts no Unknown command).
   - `Test_Permissive_Mode_Ignores_Surplus`, `Test_Collector_Mode_Ignores_Surplus` →
     `llr_8_parse.28` only.
   - `Test_Command_Mode_Root_With_Positional_Reports_Unknown_Command` →
     `llr_8_parse.27 llr_8_parse.8`.
   - `Test_Hybrid_Root_With_Positional_Binds_Word`,
     `Test_Hybrid_Root_Without_Positional_Reports_Unknown_Command`,
     `Test_Nested_Group_Reports_Unknown_Command`, `Test_Nested_Group_Unknown_Word` →
     `llr_8_parse.27` only.
   - `Test_Help_Flag_Wins_Over_Surplus` and `Test_Variadic_Absorbs_All_Values` → `none:`
     (help early-exit precedence; variadic absorbs every token, so no surplus exists).
   No statement is left uncovered: `.26`, `.27`, `.28` and `.8` each keep several honest
   carriers. (The one remaining `.7` outside this file,
   `aclida_level_classification_tests.adb:178` on `Test_Direct_Mode_Sub_Command_Word`,
   does assert sub-command-over-positional and was kept.)
3. **`llr_8_parse.15`** — kept the prior worker's statement amendment and
   `Test_Global_Flags_Around_Nested_Sub_Commands`
   (`aclida_level_classification_tests.adb`). The amendment (A38) makes the statement
   explicit: a user root flag is global when inheritable, the built-in `--help` is
   global (before/after nested words), the built-in `--version` is ROOT-ONLY (not
   inheritable, not listed in a sub-command's help, always the root version, but kept in
   scope at every level per `llr_8_parse.41`), and a `meta.decision` cites A38. The test
   asserts a user global flag at three positions around `grp leaf`, `--help`/
   `-h` at three positions, the root-only `--version` at the root and after a
   sub-command, and that the sub-command help omits `--version` while the root help
   lists it. Detects: `--version` becoming inheritlisted, or `--help` ceasing to be
   global.
4. **`llr_21_command_ir_json_dump.10`** — `Test_Documented_Coverage_Gaps`
   (`aclida_command_serialization_tests.adb`). It dumps a current IR with one hook and
   one translatable option and re-validates the audit's documented gap dispositions:
   hooks emit `point`/`priority` and no `description`; translatable text is a plain
   string with no `{msgid, default}` object; no `@relation` id is representable. Detects:
   a gap opening (e.g. a hook gaining an identity/description) without the audit being
   re-validated.
5. **`llr_17_env.12`, `.13`, `.16`, `.25`** — new `Binding_Phase_Test` in
   `aclida_typed_env_vars_tests.adb`, exercising the binding phase through `Run` (the
   previous tests only called `Add_Value_From_String` directly):
   - `Test_Presence_Mode_Feeds_Synthesised_Value` (`.12`): a present presence-mode
     Boolean entity yields `Is_Set`, `Has_Value`, typed `Get_Value = True`,
     `Get_Value_Source = Environment`, exactly one value, and a passing `Validate`.
   - `Test_Presence_Mode_Synthesis_Matrix` (`.13`): `Presence_Means => True` and
     `=> False`, each with present non-empty, empty + `Allow_Empty_Env`, empty without
     it, and unset; asserts the synthesised value / nothing-synthesised (source not
     Environment) per the text.
   - `Test_Variadic_Env_Decodes_In_Order` (`.16`): a `One_Plus` integer entity bound
     from `11:22:33` decodes through `Decode_Multi_Value` and converts in order
     (11, 22, 33).
   - `Test_Variadic_Env_Error_Names_Variable` (`.16`): `11:not-a-number:33` gives a
     usage error whose stderr names the source variable.
   - `Test_Sensitive_Env_Value_Not_Logged` (`.25`): an invalid sensitive value is a
     usage error whose stderr does not contain the raw value, while the contrast
     non-sensitive entity's stderr does.
6. **`llr_6_execution_context_narrow.11`** — `Test_Migrated_Handler_Reads_The_Same_Values`
   (`aclida_execution_context_narrow_tests.adb`): a real `Root.Run` with a captured
   positional, option and flag; the handler reads the same values via the captured
   handles (`input.txt`, `8080`, flag set). Detects: a migrated handler seeing different
   argument/option/flag values for the same command line.
7. **`llr_6_execution_context_narrow.4` (A40)** — negative compile probe
   `libs/cli/tests/probe_execution_context/execution_context_negative_get_option.adb`
   (project `execution_context_negative.gpr`) calling the removed two-argument
   `Get_Option (Ctx, Name)`; it must be rejected with the precise marker `missing
   argument for parameter "Strategy" in call to "Get_Option"`. `scripts/check_execution_context.sh`
   runs it on every backend, wired into `run-all-backends.sh` after the AUnit run. The
   trace tag sits on the companion AUnit routine
   `Test_Removed_Name_Accessor_Probe_And_Captured_Path`, which states the probe exists
   and exercises the retained strategized `Get_Option` path positively.
8. **`llr_7_exit_codes.12`** — `Test_Render_Exit_Section_Narrow_Pinned`
   (`aclida_exit_code_tests.adb`): builds the exit-code root at width 40 and asserts the
   exact pinned bytes of the section (`Exit status:` then `  0  Success` … `  4  Rejected
   by a hook`, one LF each). Since `run-all-backends.sh` runs the same binary on all five
   backends, byte equality here is the cross-backend determinism requirement. Detects:
   any order or wrapping change on any backend.
9. **`llr_8_parse.49`** — see **CODE DEFECT** above; the failing test is kept out of the
   commit, and `.49` stays covered by the existing option-path routines.
10. **`llr_20_shell.34`** — amended the statement to describe the detection it is
    `implemented_by` (`Shells.Detect`), consistent with the single-positional rule
    already in the text: version variables in fixed priority order (Zsh, Bash, Fish,
    PowerShell), then edition markers, then the `$SHELL` basename (case-insensitive,
    `.exe` stripped), then weak hints; below-minimum version → unsupported, unknown
    `$SHELL` → unrecognized, no signal → not detected; detection never overrides an
    explicit positional. Added `meta.decision` "R2c ruling: statement did not describe
    its implemented detection". Retagged the nine `Test_Detect_*` routines in
    `aclida_completion_tests.adb` from `none:` to `llr_20_shell.34` (each verifies a
    clause of the new text), including the packet-named `Test_Detect_Via_Zsh_Version`
    and `Test_Detect_Via_Bash_Version`.

## Files changed

Code/tests: `aclida_cli_hooks_tests.adb`, `aclida_delimiter_dispatch_tests.adb`,
`aclida_level_classification_tests.adb`, `aclida_command_serialization_tests.adb`,
`aclida_typed_env_vars_tests.adb`, `aclida_execution_context_narrow_tests.adb`,
`aclida_exit_code_tests.adb`, `aclida_completion_tests.adb`; new
`probe_execution_context/` and `scripts/check_execution_context.sh`; `scripts/run-all-backends.sh`.
Requirements: `requirements/llr/llr_8_parse.yaml`, `requirements/llr/llr_20_shell.yaml`,
and the regenerated `docs/requirements-migration-map.md`. None of the nine config-v2
files and none of the 23 excluded files (ADDENDUM b) were touched.

## Raw gate counts

1. `cd libs/cli/tests && alr build` — Success, 0 errors.
2. `gmake test` — exit 0: cli **2079** / 0 failed / 0 errors; docgen 311 / 0 / 0;
   style 182 / 0 / 0; reflow 87 / 0 / 0; common 90 / 0 / 0; aclida_terminal 28 / 0 / 0.
3. `libs/cli/tests/scripts/run-all-backends.sh` — exit 0, `ok` on standard,
   wide_string, wide_wide_string, vss, uxstring (2079 tests each, 0/0); help-surface,
   string-regex and the new execution-context narrowing probes all pass on every
   backend.
4. `gmake trace-check` — `52 file(s): 1 error(s), 0 warning(s)`, the single error being
   `llr_20_shell.32` (A39, deliberately uncovered). `gmake validate-reqs` — exit 0,
   0 errors (1 pre-existing `W-RS3` warning on `llr_1_cmd.17`), migration 0 violations.

## Follow-up (Terra review)

Terra (`R2-T-review.json`) found one P2: `Test_Documented_Coverage_Gaps`
(`aclida_command_serialization_tests.adb`) was tagged for all of
`llr_21_command_ir_json_dump.10` but did not assert two of the dispositions the
statement lists — (a) the emitted hook COMMAND SCOPE and (b) the custom-validator
disposition (only a count, no identity). Both are now asserted on the dumped IR;
the single full-statement tag is honest again.

Assertions added to `Test_Documented_Coverage_Gaps`:

- (a) Hook command scope. The fixture now adds a **global** hook (`No_Command`,
  emits `"global": true`) and a **command-scoped** hook on a real `serve`
  sub-command (emits `"command": "serve"`, its command path). Asserts both scope
  markers are present, alongside the existing point/priority/no-description checks.
  Catches: the emitter dropping or mis-scoping a hook's command scope.
- (b) Custom-validator disposition. The fixture attaches a custom instance
  validator to the dumped option; the test slices the option's `"validators"`
  object and asserts `"count": 1` and that no `name`/`identity` member exists.
  Catches: a validator identity (name/id) being emitted, or the count being lost.

No assertion failed against the current code, so no new CODE DEFECT; the
`llr_8_parse.49` defect above is left untouched for the human.

Gates after the fix:

1. `cd libs/cli/tests && alr build` — Success, 0 errors.
2. `gmake test` — exit 0: cli **2079** / 0 / 0; docgen 311 / 0 / 0; style 182 / 0 / 0;
   reflow 87 / 0 / 0; common 90 / 0 / 0; aclida_terminal 28 / 0 / 0.
3. `gmake trace-check` — `52 file(s): 1 error(s), 0 warning(s)` (only `llr_20_shell.32`, A39).

## Follow-up 2 (A44/A45)

### A45 — strict validator check (`Test_Documented_Coverage_Gaps`)

The re-review (`R2-T-rereview.json`) showed the no-identity check searched only
for the spellings `name` and `identity`, so an emitter emitting
`"id": "Sample_Validator"` would still pass. The validator block now parses the
option's `validators` object and pins its **whole member set** to the schema
`llr_21_command_ir_json_dump.22` fixes — `{"count":1,"typeValidator":false}` —
after stripping all JSON-insignificant whitespace:

- `Assert (Val_At > 0, …)` — if `validators` is absent the routine FAILS with an
  assertion message. The object's brace and the `Normalised` slice are only
  computed inside `if Val_At > 0` / `if Open_At > 0` guards, so absence never
  raises `Constraint_Error` while slicing `Text (0 ..)`.
- `Assert (Object = "{""count"":1,""typeValidator"":false}", …)` — catches ANY
  extra member as an identity leak (`id`, `name`, `identity`, `kind`, …) and a
  wrong or missing count.

Mutations caught: (1) dropping/zeroing the count; (2) adding any member beyond
`count`/`typeValidator` (e.g. `"id": "Sample_Validator"`); (3) omitting the
`validators` object altogether. Note on the exact wording: `.10` cites
`.22`, and `.22` mandates `validators {count, typeValidator}`, so a literal
"exactly one member" check would contradict `.22`; the implemented check admits
exactly the two documented members and rejects every other one.

### A44 — `Split_By_Char` / `Split_By_Delimiter` / `Parse_And_Validate` fix

`llr_8_parse.49`: `""` must split into ONE empty value for a delimited option.

Library diff (`libs/cli/src/aclida-cli-arity.adb`, comment in `.ads`):

- `Split_By_Char`: the `if Input_Len = 0 then return Empty_Value_List;` branch
  now appends one `Empty_String` and returns a one-value list.
- `Split_By_Delimiter`: the `No_Delimiter` branch no longer guards on
  `Length (Input) > 0`; it appends the whole (possibly empty) input as one value.
- `.ads` comments for both functions now state the one-empty-value rule; no
  SPARK/Post contract had to change (`Empty_Value_List` and the `SPARK_Mode =>
  Off` on `Parse_And_Validate` are untouched). `Delimited_Field_Count` /
  `Delimited_Field` already documented `""` as one empty field and are unchanged.

Callers (Serena reference lookup returned nothing for these Ada symbols, so the
fallback grep covered `libs/`): no production caller outside `aclida-cli-arity`
itself — `Parse_And_Validate` is the only internal caller, and it is not called
from the library. The only external callers are in
`aclida_arity_tests.adb`.

Existing test that contradicted the statement: **`Test_Empty_Input`** asserted
`Split_By_Delimiter ("", Comma) = 0` values (tagged `none:` acknowledging the
conflict). Its expectation is corrected to exactly one empty value and it is
retagged `--@covers llr_8_parse.49`. The kept-aside
`Test_Empty_Raw_Counts_One_Value` (`Parse_And_Validate ("", Comma, One_Plus)` →
one empty value and a valid arity) is added and registered. No other test
assumed zero values for `""`.

### Gates after A44/A45 (formatted state)

1. `cd libs/cli && alr build` — Success, 0 compiler messages.
2. `cd libs/cli && alr build --release` — Success, 0 compiler messages.
3. `cd libs/cli/tests && alr build` — Success.
4. `gmake test` — exit 0: cli **2080** / 0 / 0 (+1 new routine); docgen 311 / 0 / 0;
   style 182 / 0 / 0; reflow 87 / 0 / 0; common 90 / 0 / 0; aclida_terminal 28 / 0 / 0.
5. `libs/cli/tests/scripts/run-all-backends.sh` — exit 0; `ok` on standard,
   wide_string, wide_wide_string, vss, uxstring (2080 each, 0/0), all probes pass.
6. `gmake trace-check` — `52 file(s): 1 error(s), 0 warning(s)` (only
   `llr_20_shell.32`, A39).
7. `gmake format` then `git diff --exit-code` — format is idempotent on the
   committed state (no residual diff).
