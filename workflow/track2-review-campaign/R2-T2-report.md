# R2-T2 report — real tests for the typed env-var statements R2c-G left uncovered

Worker: R2-T2. Worktree `~/.paseo/worktrees/17iq30tk/track2-r2-t2`, branch
`track2/r2-t2`, from `track2/r2-retag` at `4e0ff68`. Packet:
`workflow/track2-review-campaign/R2-T2-packet.md` (GOAL, INPUTS, RULES 1–7,
GATE 1–6).

## Outcome

Six statements received real, passing tests through the public API and its
`Run` binding phase / rendered help: `llr_17_env.1`, `.5`, `.6`, `.9`, `.14`,
`.23`. Three statements revealed genuine **code defects** and their failing
tests were kept out of the commit (Rule 3): `llr_17_env.21`, `.22`, `.24`.
`llr_17_env.15` stays uncovered by design (its real evidence is the config-v2
file `aclida_parse_diagnostics_tests.adb:564`; the retag comes with the
config-v2 pass) and `llr_20_shell.32` stays uncovered (A39 feature).

`gmake trace-check` therefore lists **five** `E-TRACE-UNCOVERED`
(`llr_17_env.15`, `.21`, `.22`, `.24`, `llr_20_shell.32`): the two expected
ones plus the three defect statements whose honest tests fail against the
current code. No library, requirement or config-v2 file was touched.

## CODE DEFECT 1 — `llr_17_env.21`: the env-section left column has no `<NAME>`/`[TYPE]` placeholder

The statement requires each `Section_Environment_Variables` `Definition_Entry`
to render "the environment variable name followed by its type/value placeholder
in the left column (`<NAME>` for a required entity, `[TYPE]` for an optional
one)". The builder writes only `E.Left_Column := Args.Get_Env_Name (A)`
(`libs/cli/src/aclida-cli-help-builder.adb:1308`) and the renderer styles that
raw text as the command-name column; the required/optional status is emitted as
the `(required)`/`(optional)` arity annotation in the *right* column instead.
The tech spec (`docs/tech-specs/typed-env-vars.md:342`) states the same
left-column contract (`NAME <PLACEHOLDER>`). Failing test, verbatim:

```ada
   --  llr_17_env.21: the section entry's left column is the name followed by
   --  its placeholder (<NAME> required, [TYPE] optional).
   procedure Test_Env_Section_Left_Column_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.21
      pragma Unreferenced (T);
      App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Req : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => +ENV_REQ, Description => +"Required var", Arity_In => Args.Required_Single_Arity);
      Opt : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => +ENV_OPT, Description => +"Optional var", Default => 7);
   begin
      RC.Add_Environment_Variable (App, Req);
      RC.Add_Environment_Variable (App, Opt);
      RC.Set_Env_Section_In_Help (App, True);
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert
           (Has (Text, ENV_REQ & " <" & ENV_REQ & ">"),
            "llr_17_env.21: a required entity's left column SHALL be 'NAME <NAME>': " & Text);
         Assert
           (Has (Text, ENV_OPT & " [INTEGER]"),
            "llr_17_env.21: an optional entity's left column SHALL be 'NAME [TYPE]': " & Text);
      end;
   end Test_Env_Section_Left_Column_Placeholder;
```

Runtime failure, verbatim (help text included in the assertion message):

```
FAIL Standalone env-var statement coverage (FUNC-ENV-001/004/005/008/011) : Env section entry placeholder in the left column (FUNC-ENV-010)
    llr_17_env.21: a required entity's left column SHALL be 'NAME <NAME>': app

Usage: app [OPTIONS]

Options:
  -h, --help     Display this help message and exit
  -V, --version  Display version information and exit

Environment variables:
  ACLIDA_R2T2_REQ  Required var  (required)  Allowed: [1 .. 65535]
  ACLIDA_R2T2_OPT  Optional var  (optional)  [default: 7]  Allowed: [1 .. 65535]
```

The left column is the bare name; no `<...>`/`[...]` placeholder token.

## CODE DEFECT 2 — `llr_17_env.22`: the option-bound reserved category does not render first

The statement requires the opt-in that additionally lists option-bound variables
"in a reserved category that renders first by default". The builder creates that
group in pass 1 with the hardcoded title `"Options"` and priority `0`
(`aclida-cli-help-builder.adb:1240-1252`), before the standalone pass-2 groups.
`Sort_Groups_In_Place` moves the *untitled* uncategorised group to index 1 and
then orders titled groups by `(Display_Priority, Title)`, so the reserved
`"Options"` group sorts after the untitled standalone group and after any
category whose title precedes `"Options"`. Failing test, verbatim:

```ada
   --  llr_17_env.22: by default only standalone entities are listed and
   --  option-bound ones keep [env: NAME]; the opt-in reserved category
   --  renders first.
   procedure Test_Option_Bound_Reserved_Category_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.22
      pragma Unreferenced (T);
      App        : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Tok        : constant Args.Argument_Access :=
        Str_Args.Create_Option (Long_Name => +"token", Description => +"Inline token");
      Standalone : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable (Name => +ENV_STAND, Description => +"Standalone var");
   begin
      Args.Set_Env_Name (Tok.all, +ENV_TOK);
      RC.Add_Option (App, Tok);
      RC.Add_Environment_Variable (App, Standalone);
      RC.Set_Env_Section_In_Help (App, True);
      declare
         Text    : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
         Sec_At  : constant Natural := Ada.Strings.Fixed.Index (Text, "Environment variables:");
         Section : constant String := (if Sec_At > 0 then Text (Sec_At .. Text'Last) else "");
      begin
         Assert (Has (Text, "[env: " & ENV_TOK & "]"), "llr_17_env.22: the inline [env:] annotation SHALL stay");
         Assert (not Has (Section, ENV_TOK), "llr_17_env.22: option-bound vars SHALL NOT be listed by default");
         Assert (Has (Section, ENV_STAND), "llr_17_env.22: standalone entities SHALL be listed by default");
      end;

      RC.Set_Show_Option_Env_In_Env_Section (App, True);
      declare
         Text    : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
         Sec_At  : constant Natural := Ada.Strings.Fixed.Index (Text, "Environment variables:");
         Section : constant String := (if Sec_At > 0 then Text (Sec_At .. Text'Last) else "");
         Tok_At  : constant Natural := Ada.Strings.Fixed.Index (Section, ENV_TOK);
         Std_At  : constant Natural := Ada.Strings.Fixed.Index (Section, ENV_STAND);
      begin
         Assert (Has (Section, ENV_TOK), "llr_17_env.22: the opt-in SHALL list the option-bound variable");
         Assert (Has (Section, "--token"), "llr_17_env.22: the reserved entry SHALL point at the option");
         Assert
           (Tok_At > 0 and then Std_At > 0 and then Tok_At < Std_At,
            "llr_17_env.22: the reserved category SHALL render first: " & Section);
      end;
   end Test_Option_Bound_Reserved_Category_First;
```

Runtime failure, verbatim:

```
FAIL Standalone env-var statement coverage (FUNC-ENV-001/004/005/008/011) : Option-bound vars inline by default, reserved category first opt-in (FUNC-ENV-010)
    llr_17_env.22: the reserved category SHALL render first: Environment variables:
  ACLIDA_R2T2_STAND  Standalone var  (optional)  Allowed: [1 .. 65535]

  Options
    ACLIDA_R2T2_TOK  --token
```

The default-only and inline-`[env:]` clauses pass; the reserved group renders
*last*, not first. (The "repositioned or hidden" sub-clause has no backing API
either: the reserved group's priority is hardcoded and no hide switch exists.)

## CODE DEFECT 3 — `llr_17_env.24`: a sensitive entity's help shows the cleartext default

The statement requires a sensitive entity's help entry to show "only the
variable name, description, type placeholder and required/optional status … never
… a clear-text default value". `Build_Annotations` appends `Annot_Default_Value`
from `Args.Get_Default_Display (Arg)` without consulting `Is_Sensitive`
(`aclida-cli-help-builder.adb:520-530`), so a sensitive entity declared with a
typed `Default` leaks it; the tech spec
(`docs/tech-specs/typed-env-vars.md:347-349`) forbids exactly that. Failing
test, verbatim:

```ada
   --  llr_17_env.24: a sensitive entity's help entry shows only identity,
   --  never a cleartext default or the current value; a hidden entity is
   --  omitted.
   procedure Test_Sensitive_Help_Masks_Default_And_Hides (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.24
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Secret : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => +ENV_SENS_HELP, Description => +"Secret help var", Default => 42_424, Sensitive => True);
      Hidden : constant Args.Argument_Access :=
        Port_Ints.Create_Environment_Variable
          (Name => +ENV_HIDDEN, Description => +"Hidden help var", Hidden => True);
   begin
      RC.Add_Environment_Variable (App, Secret);
      RC.Add_Environment_Variable (App, Hidden);
      RC.Set_Env_Section_In_Help (App, True);
      Aclida_Integration_Support.Set_Env (ENV_SENS_HELP, "9999");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Success, "llr_17_env.24: the fixture run SHALL succeed: " & Run.Stderr);
      end;
      declare
         Text : constant String := To_UTF_8 (RC.Generate_Help (App, Width => 120));
      begin
         Assert (Has (Text, ENV_SENS_HELP), "llr_17_env.24: the sensitive name SHALL be shown");
         Assert (Has (Text, "Secret help var"), "llr_17_env.24: the description SHALL be shown");
         Assert (Has (Text, "(optional)"), "llr_17_env.24: the required/optional status SHALL be shown");
         Assert (not Has (Text, "[default: 42424]"), "llr_17_env.24: the cleartext default SHALL NOT be shown");
         Assert (not Has (Text, "9999"), "llr_17_env.24: the current environment value SHALL NOT be shown");
         Assert (not Has (Text, ENV_HIDDEN), "llr_17_env.24: a hidden entity SHALL be omitted");
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_HELP);
   end Test_Sensitive_Help_Masks_Default_And_Hides;
```

Runtime failure, verbatim:

```
FAIL Standalone env-var statement coverage (FUNC-ENV-001/004/005/008/011) : Sensitive help masks default/value, hidden entity omitted (FUNC-ENV-011)
    llr_17_env.24: the cleartext default SHALL NOT be shown
    at aclida_typed_env_vars_tests.adb:1872
```

The name/description/status clauses and the hidden-omission clause pass; the
rendered entry ends `Secret help var  (optional)  [default: 42424]  Allowed:
[1 .. 65535]  [sensitive]`, i.e. the cleartext default is exposed.

## Statements given real tests (all passing, committed)

All routines live in the new `Statement_Coverage_Test` case of
`libs/cli/tests/src/aclida_typed_env_vars_tests.adb`, registered in its
`Suite`. Each sets/clears its variables in `Set_Up`/`Tear_Down`
(`Aclida_Integration_Support.Restore_Env`).

| statement | routine (`--@covers`) | clause asserted | defect it catches |
|---|---|---|---|
| `llr_17_env.1` | `Test_Standalone_Entity_Dedicated_And_Bound` | entity is `Environment_Variable'Class` and not `Is_Option`/`Is_Flag`/`Is_Argument` (dedicated type, no CLI token); rendered under `Environment variables:`; after a real `Run` an unset variable reports `Value_Source.Default` with the typed default and a present one reports `Value_Source.Environment` with the typed value | the entity being accepted as a CLI option/flag/positional, the binding phase ignoring the variable, a CLI precedence path overriding the environment, or the section dropping the entity |
| `llr_17_env.5` | `Test_Empty_Env_Unset_Or_Allow_Empty` | empty env without default → `Is_Set` False + `Value_Source.Unset`; empty with a declared default → `Value_Source.Default` + the default value; empty with `Allow_Empty_Env` → `Is_Set` True + `Value_Source.Environment` + the empty raw string through conversion | treating `Empty` as `Present` by default, ignoring `Set_Allow_Empty_Env`, or dropping the empty opt-in value |
| `llr_17_env.6` | `Test_Boolean_Absence_Never_Environment_False` | unset Boolean without default → `Unset` with no value; unset with a default → `Default` + `False`; empty without opt-in → `Unset` / `Default`; a `False` value is never reported as `Environment` | synthesising `Environment`/`False` from absence or empty-without-opt-in (KI-028 point 3 regression) |
| `llr_17_env.9` | `Test_Mandatory_If_Rule_Over_Env_Entities` | a `Typed_Relationships.Requires (Source, Target)` registered with `Add_Constraint` makes `Target` mandatory only while `Source` is set: source-only → usage error, both → success, source absent → success, target alone → success | a bespoke arity variant replacing the compound mandatory-if rule, or the rule not being evaluated at validation time |
| `llr_17_env.14` | `Test_Non_Sensitive_Env_Error_Details` | a non-sensitive conversion failure is a usage error whose stderr contains the exact declared variable name, the raw failing value and the reason (`not an integer`) | omitting the variable name, the raw value or the rejection reason from the binding diagnostic |
| `llr_17_env.23` | `Test_Sensitive_Env_Error_Masks_Value` | a sensitive conversion failure is a usage error whose stderr omits the raw value but still names the variable and states the reason (`is not valid`) | leaking the raw sensitive value into the binding diagnostic while losing the variable/reason |

## Files changed

- `libs/cli/tests/src/aclida_typed_env_vars_tests.adb` — new
  `Statement_Coverage_Test` case (6 routines) + `Suite` registration; added
  `with Aclida.CLI.Validation.Typed_Relationships;` and
  `with Aclida_Occurrence_Test_Support;`.
- `workflow/track2-review-campaign/R2-T2-report.md` — this report.

No library, requirement, config-v2 test file, example or build file was touched.
`gmake format` was run and the only diff it produced was the hand-written
addition above (already committed after formatting).

## Raw gate counts

1. `cd libs/cli/tests && alr build` — Success, **0 errors**, no new warning in the
   touched file region (the remaining `-gnatyc` warnings are pre-existing lines
   `< 1460`).
2. `gmake test` — **exit 0**: cli **2086 / 2086** (0 failed / 0 errors; baseline
   2080 + 6 new), docgen 311 / 0 / 0, style 182 / 0 / 0, reflow 87 / 0 / 0,
   common 90 / 0 / 0, aclida_terminal 28 / 0 / 0.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` —
   **exit 0**: `ok uxstring`, `ok wide_wide_string` (2086 tests each, 0/0; help
   surface, string-regex and execution-context narrowing probes all pass).
4. `gmake trace-check` — `52 file(s): 5 error(s), 0 warning(s)`, all
   `E-TRACE-UNCOVERED`: `llr_17_env.15` (config-v2 retag), `llr_17_env.21`,
   `.22`, `.24` (the three defects above, tests kept out per Rule 3) and
   `llr_20_shell.32` (A39). The six tested statements no longer appear.
5. `gmake format` — clean; `git diff` before commit shows only the addition in
   (1). After commit, `gmake format && git diff --exit-code` exits 0.

---

## Follow-up (Terra review)

Terra (`R2-T2-review.json`) returned DO NOT SHIP with three MAJOR findings on
`llr_17_env.1`, `.5` and `.23`; the three PART-2 defects (`.21`, `.22`, `.24`)
stay as reported and are fixed later (A46, after config-v2). The review JSON is
committed with this work. All changes are tests only.

### Finding 1 — `llr_17_env.1`: no-CLI-token and handler-time captured handle

`Test_Standalone_Entity_Dedicated_And_Bound` (`aclida_typed_env_vars_tests.adb:1550`)
now registers an optional positional and a command handler (the library-level
spy `Captured_Handle_Handler` records `Is_Set`, `Get_Value` and
`Get_Value_Source` of the entity) and additionally asserts:

- a `--ACLIDA_R2T2_ONE=5555` token is rejected as a usage error — the entity is
  never an option/flag;
- a bare `5555` token binds the *positional* (`Extra`) and the entity's value
  still comes from the environment (`Is_Set`, typed `9090`, source
  `Environment`);
- the handler ran exactly once and read the same environment value/source
  through the captured handle during `Run`.

Mutation caught: the entity being matchable as a CLI token, a CLI token
overriding the environment, or the captured handle not being readable inside a
handler.

### Finding 2 — `llr_17_env.5`: the named `Set_Allow_Empty_Env` API

`Test_Empty_Env_Unset_Or_Allow_Empty` (`:1629`) now declares `By_Set` via
`Create_Environment_Variable` and opts it in with the statement's setter
`Args.Set_Allow_Empty_Env (By_Set.all, True)`; the factory
`Allow_Empty_Env => True` form is kept as the extra `By_Fact` check. Both are
asserted to be `Is_Set`, source `Environment`, `Has_Value`, with the empty raw
string bound. The empty-without-opt-in (Unset) and empty-with-default (Default)
clauses are unchanged.

### Finding 3 — `llr_17_env.23`: every raw-value surface

Surfaces enumerated with `find_referencing_symbols`/source search on the
sensitivity flag (`Arguments.Is_Sensitive`) and the env diagnostic builders
(`Root_Command.Env_Value_Error`, `Errors.Invalid_Env_Value_Error`,
`Command_Serialization.Emit_Environment_Entry`):

| surface | code path | test | result |
|---|---|---|---|
| standalone scalar conversion | `Env_Value_Error` via `Bind_Env_Entities` (root_command.adb:4634) | `Test_Sensitive_Env_Error_Masks_Value` (`:1815`) | masked |
| standalone variadic element conversion | `Env_Value_Error` via `Bind_Env_Entities` (root_command.adb:4623) | `Test_Sensitive_Variadic_Env_Masks_Value` (`:1843`) | masked |
| presence-mode Boolean conversion | `Env_Value_Error` (root_command.adb:4599) | — | synthesises `true`/`false`; the raw value is never an input, so no raw-value surface |
| option-bound env conversion | `Env_Value_Error` via `Bind_Source_Elements` (root_command.adb:4773) | `Test_Sensitive_Option_Env_Masks_Value` (`:1869`) | masked |
| constraint / relationship diagnostic | `Constraint_Diagnostic` (root_command.adb:3651) | `Test_Sensitive_Env_Constraint_Masks_Value` (`:1899`) | value-free (the diagnostic names arguments through `Custom_Args`; standalone env entities are not in that table, so they are not named — a separate observation, not a value leak) |
| registry dump / log | `Command_Serialization.Emit_Environment_Entry` | `Test_Sensitive_Env_Dump_Masks_Value` (`:1926`) | value-free (`__dump-registry` names and flags the entity, no current value) |
| public error constructor | `Errors.Invalid_Env_Value_Error (Sensitive => True)` | `Test_Sensitive_Env_Error_Constructor_Redacts` (`:1954`) | masks with `<redacted>` |
| standalone-env validator failure | `Arguments.Validate` is never invoked on standalone env entities (they are not in `Custom_Args`; the validation loop at root_command.adb:6546 iterates `Custom_Args` only) | — | path does not exist for standalone entities |
| logging / warning emitter | none in `libs/cli` (no Logger/Log/Warn unit) | — | no such surface |

### CODE DEFECT (new) — `llr_17_env.23`: a sensitive option-bound env value leaks through a failing validator's message

The option-bound validation diagnostic (root_command.adb:6546-6558) emits the
validator's message verbatim and `Point_At_Argument` adds only a source note; no
sensitive redaction is applied. With a sensitive option bound to an environment
variable and a validator whose failure message embeds the typed value (== the
raw string for a string option), the raw value appears in stderr. Failing test,
verbatim (kept out of the commit, per Rule 3):

```ada
   --  A failing validator whose message embeds the value it was given (the
   --  typed value, i.e. the raw string for a string entity/option).
   function Reject_Embedding_Value (Value : String_Type) return Aclida.CLI.Types.Validation_Result is
   begin
      return Aclida.CLI.Types.Validation_Failure (To_String_Type ("value '") & Value & To_String_Type ("' is rejected"));
   end Reject_Embedding_Value;

   --  llr_17_env.23 (validator): a validation failure triggered by a sensitive
   --  option bound to an environment variable must not echo the value, even
   --  though the validator's own message embeds it.
   procedure Test_Sensitive_Option_Env_Validator_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23
      pragma Unreferenced (T);
      App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Opt : constant Args.Argument_Access := Str_Args.Create_Option (Long_Name => +"token", Description => +"Token");
   begin
      Args.Set_Env_Name (Opt.all, +ENV_SENS_VAL);
      Args.Set_Sensitive (Opt.all, True);
      Str_Args.Add_Validator (Opt, Reject_Embedding_Value'Access);
      RC.Add_Option (App, Opt);
      Aclida_Integration_Support.Set_Env (ENV_SENS_VAL, SECRET_BAD);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "llr_17_env.23: the validator failure SHALL be a usage error");
         Assert
           (not Has (Run.Stderr, SECRET_BAD),
            "llr_17_env.23 (validator): the raw sensitive value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, ENV_SENS_VAL),
            "llr_17_env.23 (validator): the diagnostic SHALL name the variable, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_VAL);
   end Test_Sensitive_Option_Env_Validator_Masks_Value;
```

Runtime failure, verbatim:

```
FAIL Standalone env-var statement coverage (FUNC-ENV-001/004/005/008/011) : Sensitive option-bound env validator failure is masked (FUNC-ENV-011)
    llr_17_env.23 (validator): the raw sensitive value SHALL be omitted, stderr: error: value 'ACLIDA_R2T2_SECRET_BAD' is rejected
  = note: the value comes from the environment variable 'ACLIDA_R2T2_SENS_VAL'
```

Scope/spec: `llr_17_env.23` explicitly covers "the diagnostic of a ... validation
error"; the framework runs the validator and emits its message, so the raw value
must not surface. Fix scope (for A46): redact the sensitive entity's value in
the `"invalid-value"`/validation diagnostic path (or suppress value-bearing
validator text for sensitive entities), plus the retained regression test.

### Raw gate counts (follow-up)

1. `cd libs/cli/tests && alr build` — Success, **0 errors**, no new warning in
   the touched region.
2. `gmake test` — **exit 0**: cli **2091 / 2091** (0 failed / 0 errors; 2086 +
   5 new passing routines), docgen 311 / 0 / 0, style 182 / 0 / 0, reflow
   87 / 0 / 0, common 90 / 0 / 0, aclida_terminal 28 / 0 / 0.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` —
   **exit 0**: `ok uxstring`, `ok wide_wide_string`.
4. `gmake trace-check` — `52 file(s): 5 error(s), 0 warning(s)`:
   `llr_17_env.15`, `.21`, `.22`, `.24` and `llr_20_shell.32`, exactly as
   expected (the new validator path is kept out as the defect above; `.1/.5/.6`
   `.9/.14/.23` remain covered).
5. `gmake format && git diff --exit-code` — exit 0, no drift.

---

## Follow-up 2 (A47)

Terra's re-review (`R2-T2-rereview.json`, committed with this work) kept DO NOT
SHIP: the `.1`/`.5` repairs are accepted, but `llr_17_env.23` stayed
over-tagged. A47 requires every non-validator masking path to assert all three
of raw-value absence, the variable name as an exact token, and the specific
rejection reason as exact text; the registry dump is not a `.23` surface; and
the two validator routes are documented as kept-aside tests for the A48/A49 fix
batches. Tests only; no library or requirement change.

### `.23` routines after A47

| routine | path | tag | asserts |
|---|---|---|---|
| `Test_Sensitive_Env_Error_Masks_Value` | standalone scalar conversion (`Env_Value_Error`) | `llr_17_env.23` | raw value absent; **`'ACLIDA_R2T2_SENS_DIAG'`** exact token; **`is not valid`** reason |
| `Test_Sensitive_Variadic_Env_Masks_Value` | standalone variadic element (`Env_Value_Error`) | `llr_17_env.23` | raw element absent; **`'ACLIDA_R2T2_SENS_VAR'`** exact token; **`is not valid`** reason |
| `Test_Sensitive_Option_Env_Masks_Value` | option-bound env conversion (`Env_Value_Error`) | `llr_17_env.23` | raw value absent; **`'ACLIDA_R2T2_SENS_OPT'`** exact token; **`is not valid`** reason |
| `Test_Sensitive_Env_Error_Constructor_Redacts` | `Errors.Invalid_Env_Value_Error (Sensitive => True)` | `llr_17_env.23` | raw value absent; **`'ACLIDA_R2T2_SENS_DUMP'`** exact token; **`which is not of the type 'integer'`** reason; `<redacted>` marker |
| `Test_Sensitive_Env_Constraint_Masks_Value` | constraint / relationship diagnostic | `none: a constraint diagnostic carries neither the entity name nor a value-rejection reason; only raw-value absence can be checked here` | raw value absent (role-derived constraint messages do not name standalone env entities — they are absent from `Custom_Args` — and carry no rejection reason, so this is not `.23` evidence) |
| `Test_Sensitive_Env_Dump_Masks_Value` | registry dump (`Command_Serialization.Emit_Environment_Entry`) | `none: a registry dump is not an error message, diagnostic or log entry; it only guards the machine-readable dump against carrying the raw value` | raw value absent from `__dump-registry` (retagged: not a `.23` surface) |

### `.23` clauses covered now vs waiting

Covered now (non-validator paths, full name+reason+value-absence): standalone
scalar conversion, standalone variadic element conversion, option-bound
conversion, and the public `Invalid_Env_Value_Error` constructor.

Waiting for the fix batch:
- **A48** — a failing validator on a **sensitive option bound to an environment
  variable** must not publish the validator's text or the raw value; the decided
  behaviour is the generic `value of <VAR> rejected by validation` (name kept,
  generic reason, no validator text). Today the validator message is emitted
  verbatim and leaks the value.
- **A49** — a validator attached to a standalone `Environment_Variable` must run
  in the binding phase (`llr_17_env.26`). Today `Bind_Env_Entities` never calls
  `Args.Validate`, so the validator never runs and the run succeeds.
- The constraint/relationship diagnostic and the registry dump are **not**
  `.23` surfaces (no name/reason by design / not an error-diagnostic-log), so
  they carry no `.23` tag.

### Kept-aside test for A48 (ready for the fix batch)

Asserts the human-decided behaviour: name + generic reason present, raw value
and validator text absent.

```ada
   --  A failing validator whose message embeds the value it was given and a
   --  distinctive marker, so the test can tell whether the framework or the
   --  validator produced the text.
   function Reject_Embedding_Value (Value : String_Type) return Aclida.CLI.Types.Validation_Result is
   begin
      return
        Aclida.CLI.Types.Validation_Failure
          (To_String_Type ("REJECT-MARKER value '") & Value & To_String_Type ("' is rejected"));
   end Reject_Embedding_Value;

   --  KEPT ASIDE for the A48 fix batch (does not pass today: the raw value
   --  leaks and there is no generic "rejected by validation" wording).
   --  llr_17_env.23: a failing validator on a sensitive option bound to an
   --  environment variable SHALL show the generic source-aware rejection,
   --  naming the variable, and SHALL NOT echo the validator's text or the raw
   --  value.
   procedure Test_Sensitive_Option_Env_Validator_Masks_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23
      pragma Unreferenced (T);
      App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Opt : constant Args.Argument_Access := Str_Args.Create_Option (Long_Name => +"token", Description => +"Token");
   begin
      Args.Set_Env_Name (Opt.all, +ENV_SENS_VAL);
      Args.Set_Sensitive (Opt.all, True);
      Str_Args.Add_Validator (Opt, Reject_Embedding_Value'Access);
      RC.Add_Option (App, Opt);
      Aclida_Integration_Support.Set_Env (ENV_SENS_VAL, SECRET_BAD);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert (Run.Code = RC.Exit_Usage_Error, "llr_17_env.23: the validator failure SHALL be a usage error");
         Assert
           (not Has (Run.Stderr, SECRET_BAD),
            "llr_17_env.23 (validator): the raw sensitive value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (not Has (Run.Stderr, "REJECT-MARKER"),
            "llr_17_env.23 (validator): the validator's own text SHALL NOT be shown, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "value of " & ENV_SENS_VAL & " rejected by validation"),
            "llr_17_env.23 (validator): the generic A48 message SHALL name the variable and reason, stderr: "
            & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_VAL);
   end Test_Sensitive_Option_Env_Validator_Masks_Value;
```

### Kept-aside test for A49 (ready for the fix batch)

Asserts that a standalone `Environment_Variable`'s custom validator runs in the
binding phase (`llr_17_env.26`): a failure is a usage error naming the variable,
and a sensitive one yields the A48 generic message without the raw value.

```ada
   --  KEPT ASIDE for the A49 fix batch (does not pass today: Bind_Env_Entities
   --  never calls Args.Validate for standalone entities, so these validators
   --  are never run and the run succeeds).
   --  llr_17_env.26: a custom validator attached to a standalone
   --  Environment_Variable SHALL run in the binding phase; a failure SHALL be
   --  a usage error naming the variable (and, when sensitive, the A48 generic
   --  message without the raw value).
   procedure Test_Standalone_Env_Validator_Runs_In_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.26
      pragma Unreferenced (T);
      App    : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Plain  : constant Args.Argument_Access := Str_Args.Create_Environment_Variable (Name => +ENV_STAND_VALID);
      Secret : constant Args.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => +ENV_SENS_VALID, Sensitive => True);
   begin
      Str_Args.Add_Validator (Plain, Reject_Embedding_Value'Access);
      Str_Args.Add_Validator (Secret, Reject_Embedding_Value'Access);
      RC.Add_Environment_Variable (App, Plain);
      RC.Add_Environment_Variable (App, Secret);
      Aclida_Integration_Support.Set_Env (ENV_STAND_VALID, "plain-value");
      Aclida_Integration_Support.Clear_Env (ENV_SENS_VALID);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.26: a failing standalone validator SHALL be a usage error, got" & Run.Code'Image);
         Assert
           (Has (Run.Stderr, ENV_STAND_VALID),
            "llr_17_env.26: the failure SHALL name the standalone variable, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_STAND_VALID);

      Aclida_Integration_Support.Set_Env (ENV_SENS_VALID, SECRET_BAD);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.26: a failing sensitive standalone validator SHALL be a usage error, got" & Run.Code'Image);
         Assert
           (not Has (Run.Stderr, SECRET_BAD),
            "llr_17_env.26 (sensitive): the raw value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "value of " & ENV_SENS_VALID & " rejected by validation"),
            "llr_17_env.26 (sensitive): the A48 generic message SHALL name the variable and reason, stderr: "
            & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_VALID);
   end Test_Standalone_Env_Validator_Runs_In_Binding;
```

### Raw gate counts (A47)

1. `cd libs/cli/tests && alr build` — Success, 0 errors, no new warning in the
   touched region.
2. `gmake test` — exit 0: cli **2091 / 2091** (0 failed / 0 errors), docgen 311,
   style 182, reflow 87, common 90, aclida_terminal 28, all 0/0.
3. `run-all-backends.sh uxstring wide_wide_string` — exit 0, `ok` both.
4. `gmake trace-check` — `52 file(s): 5 error(s), 0 warning(s)`:
   `llr_17_env.15`, `.21`, `.22`, `.24` and `llr_20_shell.32` (`.23` still
   covered by the four full routines).
5. `gmake format && git diff --exit-code` — exit 0, no drift.

---

## Follow-up 3 (A51)

Terra's second re-review (`R2-T2-rereview2.json`, committed with this work)
accepted all four retained `llr_17_env.23` routines and both `none:` retags, and
judged the A48 kept-aside test ready. It found only the A49 kept-aside test not
ready: its sensitive half did not forbid the validator's distinctive marker (so
appending validator text to the generic A48 line would still pass), and its
plain half did not establish that the installed validator produced the failure.

The A49 test below **supersedes** the version in "Follow-up 2" (kept there for
history). It stays **out of the code** and is ready for the A49 fix batch.
Clause status is unchanged: the four `.23` routines cover the conversion and
constructor surfaces; the A48 option-bound validator diagnostic and the A49
standalone-validator binding path wait for their fixes; the constraint and dump
routines remain `none:`.

Differences from the Follow-up 2 version:

- the shared validator is a spy (`Validator_Calls`) and emits `REJECT-MARKER`;
- the sensitive half additionally asserts `not Has (Run.Stderr, "REJECT-MARKER")`
  alongside the exact A48 generic line `value of <VAR> rejected by validation`,
  so appending the validator text to the generic message fails the test;
- the plain half asserts the marker is present, the variable name as an exact
  quoted token, and `Validator_Calls = 1`, and separately proves the same value
  is accepted with no validator attached;
- `ENV_FREE_VALID` is declared inside the procedure, so no test-file constant is
  needed.

### Rewritten kept-aside test for A49 (verbatim, ready for the fix batch)

```ada
   --  A spy validator: counts its calls and embeds both the value and a
   --  distinctive marker in its failure text.
   Validator_Calls : Natural := 0;

   function Reject_With_Marker (Value : String_Type) return Aclida.CLI.Types.Validation_Result is
   begin
      Validator_Calls := Validator_Calls + 1;
      return
        Aclida.CLI.Types.Validation_Failure
          (To_String_Type ("REJECT-MARKER value '") & Value & To_String_Type ("' is rejected"));
   end Reject_With_Marker;

   --  KEPT ASIDE for the A49 fix batch (does not pass today: Bind_Env_Entities
   --  never calls Args.Validate for standalone entities, so these validators
   --  are never run and the run succeeds).
   --  llr_17_env.26: a custom validator attached to a standalone
   --  Environment_Variable SHALL run in the binding phase; a failure SHALL be
   --  a usage error naming the variable (and, when sensitive, the A48 generic
   --  message without the raw value or the validator's text).
   procedure Test_Standalone_Env_Validator_Runs_In_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.26
      pragma Unreferenced (T);
      ENV_STAND_VALID : constant String := "ACLIDA_R2T2_STAND_VALID";
      ENV_SENS_VALID  : constant String := "ACLIDA_R2T2_SENS_VALID";
      ENV_FREE_VALID  : constant String := "ACLIDA_R2T2_FREE_VALID";
      Plain_App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Sens_App  : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
      Plain     : constant Args.Argument_Access := Str_Args.Create_Environment_Variable (Name => +ENV_STAND_VALID);
      Secret    : constant Args.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => +ENV_SENS_VALID, Sensitive => True);
   begin
      Str_Args.Add_Validator (Plain, Reject_With_Marker'Access);
      Str_Args.Add_Validator (Secret, Reject_With_Marker'Access);
      RC.Add_Environment_Variable (Plain_App, Plain);
      RC.Add_Environment_Variable (Sens_App, Secret);

      --  Plain half: the installed validator is the cause (spy count = 1), its
      --  distinctive marker reaches the diagnostic, and the variable name is
      --  an exact quoted token.
      Aclida_Integration_Support.Set_Env (ENV_STAND_VALID, "plain-value");
      Validator_Calls := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (Plain_App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.26: a failing standalone validator SHALL be a usage error, got" & Run.Code'Image);
         Assert (Validator_Calls = 1, "llr_17_env.26: the installed validator SHALL run exactly once");
         Assert
           (Has (Run.Stderr, "REJECT-MARKER"),
            "llr_17_env.26: the validator's marker SHALL reach the diagnostic, stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "'" & ENV_STAND_VALID & "'"),
            "llr_17_env.26: the diagnostic SHALL name the variable as an exact token, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_STAND_VALID);

      --  The same value is accepted when no validator is attached: the failure
      --  is the validator's, not a value or binding flaw.
      declare
         Free_App : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"app");
         Free     : constant Args.Argument_Access := Str_Args.Create_Environment_Variable (Name => +ENV_FREE_VALID);
      begin
         RC.Add_Environment_Variable (Free_App, Free);
         Aclida_Integration_Support.Set_Env (ENV_FREE_VALID, "plain-value");
         declare
            Run : constant Aclida_Integration_Support.Captured_Run :=
              Aclida_Integration_Support.Run_Captured (Free_App, "");
         begin
            Assert
              (Run.Code = RC.Exit_Success,
               "llr_17_env.26: the same value SHALL be accepted without the validator, got" & Run.Code'Image);
         end;
         Aclida_Integration_Support.Clear_Env (ENV_FREE_VALID);
      end;

      --  Sensitive half: the exact A48 generic line, the name inside it, no raw
      --  value, and no validator text (appending REJECT-MARKER fails).
      Aclida_Integration_Support.Set_Env (ENV_SENS_VALID, SECRET_BAD);
      Validator_Calls := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (Sens_App, "");
      begin
         Assert
           (Run.Code = RC.Exit_Usage_Error,
            "llr_17_env.26: a failing sensitive standalone validator SHALL be a usage error, got" & Run.Code'Image);
         Assert (Validator_Calls = 1, "llr_17_env.26: the sensitive validator SHALL run exactly once");
         Assert
           (Has (Run.Stderr, "value of " & ENV_SENS_VALID & " rejected by validation"),
            "llr_17_env.26 (sensitive): the A48 generic line SHALL name the variable and reason, stderr: "
            & Run.Stderr);
         Assert
           (not Has (Run.Stderr, SECRET_BAD),
            "llr_17_env.26 (sensitive): the raw value SHALL be omitted, stderr: " & Run.Stderr);
         Assert
           (not Has (Run.Stderr, "REJECT-MARKER"),
            "llr_17_env.26 (sensitive): the validator's text SHALL NOT be appended, stderr: " & Run.Stderr);
      end;
      Aclida_Integration_Support.Clear_Env (ENV_SENS_VALID);
   end Test_Standalone_Env_Validator_Runs_In_Binding;
```
