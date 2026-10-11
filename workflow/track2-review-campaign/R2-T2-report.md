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
