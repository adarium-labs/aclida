# How To: Validate User Input

This guide shows how to check the values a user gives and the combinations of
arguments, so that a handler only runs on valid input.

## Problem

You want the framework to reject a bad value or a bad combination of
arguments with a clear message, before your handler runs.

## Solution

Aclida validates in three layers, all after parsing and before the handler:

1. **Types.** A typed factory (`Aclida.CLI.Types.Constrained.Integers`,
   `Enumerations`, `Floats`, ...) converts the text and checks the range of
   the Ada type. Constrained strings also check length, character set,
   prefix and suffix.
2. **Value validators.** A function attached to one argument with
   `Add_Validator` checks one value.
3. **Rules.** A `Typed_Rule`, built from captured handles and registered with
   `Root.Add_Constraint`, checks the presence and the values of several
   arguments together.

A failing type check, value validator, or rule of severity error or fatal is
a usage error: the run prints the diagnostics on standard error and returns
`2` (`Exit_Usage_Error`, or `64` under `Style_Sysexits`); the handler does
not run. A rule marked `As_Warning` does not block: when only warnings fail,
the run prints them as `warning:` diagnostics, then runs the handler, and the
exit status is the handler's (llr_9_val.16).

### Value Validators

A validator returns an `Aclida.CLI.Types.Validation_Result`
(`Validation_Success`, or `Validation_Failure (Message)`). It never raises:
failures are result values (Track 2 A34; `Validate` on an argument returns the
same type).

```ada
--  In the constrained generic instance (here Integers (T => Port_Number))
type Validator_Function is access function (Value : T) return Validation_Result;
procedure Add_Validator (Arg : Argument_Access; Validator : not null Validator_Function);
```

The `Strings` instance takes `access function (Value : String_Type)`. The
message of a failure is application text: it is shown as the error message
and goes through the translation seam.

`Aclida.CLI.Validation` also has reusable string checks (`Not_Empty`,
`Not_Blank`, `Max_Length`, `Min_Length`, `Alphanumeric_Only`,
`Letters_Only`, `Digits_Only`, `Matches_Pattern`) and a `Validator_Chain`
(`Create_Chain`, `Add_String_Validator`, `Validate_All`,
`Validate_First_Failure`) that bundles several of them for application code
and unit tests. A chain is not attached to an argument: arguments take
validators through `Add_Validator`.

### Relationship Rules

`Aclida.CLI.Validation.Typed_Relationships` builds the common rules from
handles (`Argument_Access_Array` is an array of `Argument_Access`; widen a
`Flag_Access` with `Aclida.CLI.Arguments.To_Argument_Access`):

| Helper | Rule |
|--------|------|
| `Mutually_Exclusive (Args)` | at most one of them |
| `At_Least_One (Args)` | one or more of them |
| `Exactly_One (Args)` | exactly one of them |
| `Co_Occurring (Args)` | all of them or none |
| `Requires (Source, Target)`, `Requires (Source, Targets)` | when `Source` is present, the targets must be present |
| `Implies (Source, Target)` | alias of the single-target `Requires` |
| `Conflicts (Arg1, Arg2)` | not both |

Each constrained generic adds value-driven helpers that test the value of one
argument and require or forbid others, for example
`When_Value_Requires`, `When_Value_Forbids`, `When_Less_Than_Forbids`,
`When_In_Range_Requires` (numbers), `When_Starts_With_Requires`,
`When_Length_Greater_Than_Forbids` (strings). Fragment from
`libs/cli/examples/relationships_demo/src/relationships_demo.adb`:

```ada
Root.Add_Constraint
  (App,
   Types.Age_Options.When_Less_Than_Forbids (Types.Age_Option, 18, [Args.Argument_Access (Handler.Nightclub_Flag)]));
```

A rule that no helper covers is a condition and an effect
(`Aclida.CLI.Validation.Typed_Rules.Rule (Cond, Eff)`). Conditions come from
`Aclida.CLI.Validation.Concrete_Conditions` (`Present`, `Absent`, `Always`,
`Never`, `Make_And_Condition`, `Make_Or_Condition`, `Make_Not_Condition`),
effects from `Aclida.CLI.Validation.Concrete_Effects` (`Must_Have`,
`Must_Not_Have`, `Must_Have_One`, `Must_Have_Exactly_One`,
`Fail_With_Message`, `Make_And_Effect`, `Make_Or_Effect`). Fragment from
`libs/cli/examples/relationships_demo/src/relationships_demo_vcar.adb`
(`CC`, `CE` and `TR` rename those two packages and `Typed_Rules`):

```ada
Ssl_Present_Cond : constant CC.Condition_Interface_Ref := CC.Present (Ssl_Flag);
Ssl_Requires_Cert_And_Key : constant CE.Effect_Interface_Ref := CE.Must_Have ([Cert_Flag, Key_Flag]);
Ssl_Rule : constant TR.Typed_Rule := TR.Rule (Cond => Ssl_Present_Cond, Eff => Ssl_Requires_Cert_And_Key);
...
Root.Add_Constraint (App, Ssl_Rule);
```

A rule takes these modifiers (`Aclida.CLI.Validation.Typed_Rules`):

- `With_Message (R, Msg)` replaces the generated message.
- `With_Id (R, Id)` names the rule for debugging.
- `As_Warning (R)` reports the failure without blocking the handler.
- `As_Fatal (R)` stops the evaluation at this rule when it fails.

`Root.Add_Constraint (Root, Rule)` makes the rule global.
`Root.Add_Constraint (Root, Command_Id, Rule, Inheritable)` scopes it to a
command and, by default, its descendants (ADR-0034).

### Collected by Default, Stopped by a Fatal Rule

The rules are evaluated in the order they were added, and **every** failure
is collected and reported together (ADR-0030, llr_9_val.17). The evaluation
stops early only at a blocking failure: a rule marked `As_Fatal`, or a rule
whose value-dependent condition read an argument whose value failed
conversion. The failures collected before it are reported with it; the rules
after it are not evaluated.

A warning rule never stops the evaluation and never blocks the handler. With
the complete example below plus this registration (fragment):

```ada
Root.Add_Constraint (App, Rules.As_Warning (Rel.Conflicts (Staging, Yaml)));
```

a run that breaks only that rule prints the warning, runs the handler and
exits with 0 (checked with `bbt --exact_match`):

```text
$ ./bin/validate_input --staging --yaml; echo "exit: $?"
warning: options '--staging', '--yaml' cannot be used together
  |
  | deploy --staging --yaml
  |        --------- ^^^^^^
  |        |
  |        cannot be used with this
deploying on port 8080
exit: 0
```

### Sensitive Values

Declare a secret with `Sensitive => True` on its factory. The value is then
kept out of every diagnostic: the quoted command line shows `***` in place of
the value, with the spans kept. A validator failure on a sensitive argument
does not show the validator's message, which could repeat the value; the run
prints a generic message instead (see the example below). The known limits
are listed under KI-041 in [Known Issues](../../known-issues.md).

## Complete Example

`src/validate_input_args.ads`:

```ada
with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Validate_Input_Args is

   package Args renames Aclida.CLI.Arguments;

   type Port_Number is range 1 .. 65_535;
   package Ports is new
     Aclida.CLI.Types.Constrained.Integers (T => Port_Number);
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   --  Typed option: the parser checks the range 1 .. 65_535.
   Port_Opt : constant Args.Argument_Access :=
     Ports.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Description => To_String_Type ("Port to listen on"),
        Default     => 8080);

   --  Sensitive option: its value never appears in a diagnostic.
   Token_Opt : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("token"),
        Description => To_String_Type ("Deployment token"),
        Sensitive   => True);

   Json_Flag    : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("json"), No_Negation => True);
   Yaml_Flag    : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("yaml"), No_Negation => True);
   Prod_Flag    : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("prod"), No_Negation => True);
   Staging_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("staging"), No_Negation => True);

   --  Value validators, attached with Add_Validator.
   function Unprivileged
     (Value : Port_Number) return Aclida.CLI.Types.Validation_Result;
   function Long_Enough
     (Value : String_Type) return Aclida.CLI.Types.Validation_Result;

   procedure Deploy (Context : in out Aclida.CLI.Context.Execution_Context);

end Validate_Input_Args;
```

`src/validate_input_args.adb`:

```ada
with Ada.Text_IO;

package body Validate_Input_Args is

   package Types renames Aclida.CLI.Types;

   function Unprivileged
     (Value : Port_Number) return Types.Validation_Result is
   begin
      if Value <= 1024 then
         return Types.Validation_Failure
           (To_String_Type ("the port must be above 1024"));
      end if;
      return Types.Validation_Success;
   end Unprivileged;

   function Long_Enough
     (Value : String_Type) return Types.Validation_Result is
   begin
      if Length (Value) < 8 then
         return Types.Validation_Failure
           (To_String_Type ("the token is too short"));
      end if;
      return Types.Validation_Success;
   end Long_Enough;

   procedure Deploy (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Ada.Text_IO.Put_Line
        ("deploying on port" & Port_Number'Image (Ports.Get_Value (Port_Opt)));
   end Deploy;

end Validate_Input_Args;
```

`src/validate_input.adb`:

```ada
with Ada.Command_Line;

with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;
with Validate_Input_Args;
with String_Types; use String_Types;

procedure Validate_Input is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Rel renames Aclida.CLI.Validation.Typed_Relationships;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package A renames Validate_Input_Args;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("deploy"),
        Description => To_String_Type ("Validation demo"),
        Handler     => A.Deploy'Access);

   Json : constant Args.Argument_Access :=
     Args.To_Argument_Access (A.Json_Flag);
   Yaml : constant Args.Argument_Access :=
     Args.To_Argument_Access (A.Yaml_Flag);
   Prod : constant Args.Argument_Access :=
     Args.To_Argument_Access (A.Prod_Flag);
   Staging : constant Args.Argument_Access :=
     Args.To_Argument_Access (A.Staging_Flag);

   Status : Root.Exit_Code;

begin
   Root.Add_Option (App, A.Port_Opt);
   Root.Add_Option (App, A.Token_Opt);
   Root.Add_Flag (App, A.Json_Flag);
   Root.Add_Flag (App, A.Yaml_Flag);
   Root.Add_Flag (App, A.Prod_Flag);
   Root.Add_Flag (App, A.Staging_Flag);

   --  Value validators.
   A.Ports.Add_Validator (A.Port_Opt, A.Unprivileged'Access);
   A.Strings.Add_Validator (A.Token_Opt, A.Long_Enough'Access);

   --  Rules are evaluated in this order.  A fatal rule stops the evaluation.
   Root.Add_Constraint
     (App,
      Rules.As_Fatal
        (Rules.With_Message
           (Rel.Conflicts (Prod, Json),
            To_String_Type ("a production deployment cannot use '--json'"))));
   Root.Add_Constraint (App, Rel.Mutually_Exclusive ([Json, Yaml]));
   Root.Add_Constraint (App, Rel.Exactly_One ([Prod, Staging]));

   Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Status));
end Validate_Input;
```

The crate is set up as in the [tutorial](../tutorials/01-getting-started.md).
Output (checked with `bbt --exact_match`):

Valid input:

```text
$ ./bin/validate_input --staging; echo "exit: $?"
deploying on port 8080
exit: 0
```

A value validator:

```text
$ ./bin/validate_input --staging --port 80; echo "exit: $?"
error: the port must be above 1024
  |
  | deploy --staging --port 80
  |                  ------ ^^
exit: 2
```

The same on the sensitive `--token`: the value is masked and the validator's
message is replaced:

```text
$ ./bin/validate_input --staging --token abc; echo "exit: $?"
error: value of --token rejected by validation
  |
  | deploy --staging --token ***
  |                  ------- ^^^
exit: 2
```

Two failing rules, both reported:

```text
$ ./bin/validate_input --json --yaml; echo "exit: $?"
error: options '--json', '--yaml' cannot be used together
  |
  | deploy --json --yaml
  |        ------ ^^^^^^
  |        |
  |        cannot be used with this

error: one of '--prod', '--staging' is required
  |
  | deploy --json --yaml
  |                     ^ add one of them here
  = help: add one of '--prod', '--staging'
exit: 2
```

The fatal rule fails first: the evaluation stops, and the two later rules are
not reported:

```text
$ ./bin/validate_input --prod --json --yaml; echo "exit: $?"
error: a production deployment cannot use '--json'
  |
  | deploy --prod --json --yaml
  |        ------ ^^^^^^
  |        |
  |        cannot be used with this
exit: 2
```

## Declaration Checks on Option Values

Some mistakes in an option declaration are caught before the program runs
(ADR-0031). They concern the arity of one occurrence, delimiters and default
hints. Fragment (not a complete program):

```ada
package Args renames Aclida.CLI.Arguments;
package Strings is new Aclida.CLI.Types.Constrained.Strings;

Tag : constant Args.Argument_Access :=
  Strings.Create_Option
    (Long_Name    => To_String_Type ("tag"),
     Arity_In     => Args.One_Plus,          --  no "with Aclida.CLI.Arity" needed
     Delimiters   => ",;",                   --  a literal: --tag a,b;c
     Default_Hint => "all tags");            --  shown as [default: all tags]
```

- **Option arities.** An option occurrence takes at least one value.
  `Optional`, `Any_Count` and `At_Most` exist only for positional
  arguments, so `Arity_In => Aclida.CLI.Arity.Optional` on an option does not
  compile. GNAT reports `expected type "Option_Arity"` / `found type
  "Arity"`. For `--color` / `--color=never`, declare the option with
  `Create_Optional_Value_Option` instead. `Args.Exactly`, `Args.At_Least`,
  `Args.In_Range` and `Args.One_Plus` are the option arities.
- **Delimiters.** `Delimiters => ",;"` takes a string literal: the first
  character is canonical, the others are alternatives. Text known only at run
  time goes through `Args.Delimiters (S)`. A delimited option needs an arity
  maximum greater than 1, usually `Arity_In => Args.One_Plus`.
- **Default hints.** `Default_Hint => "<title> <version>"` also takes a
  literal (`Args.Hint (S)` for runtime text). It is display-only and is
  always the last parameter of the factory.
- **Rule violations.** A declaration that breaks a rule (delimiters with a
  single-value arity, `Word_Capture => Args.Variadic` without delimiters,
  `Required => True` with a default or a default hint, and so on) fails the
  factory precondition with an `Assertion_Error` whose message names the rule
  and the fix, for example:

  ```text
  Create_Option: Delimiters need an arity maximum > 1 (use Arity_In => Args.One_Plus)
  ```

  Under SPARK, the same preconditions are proof obligations of the caller.

## See Also

- [`libs/cli/examples/validation_app`](../../../libs/cli/examples/validation_app/):
  typed validators and enumeration representations
- [`libs/cli/examples/relationships_demo`](../../../libs/cli/examples/relationships_demo/):
  every relationship helper and the condition/effect API
- [Command API](../reference/api-command.md): `Add_Constraint`
- [ADR-0030](../../adr/0030-diagnostic-value-and-rendering.md),
  [ADR-0034](../../adr/0034-command-scoped-constraints.md)
- Types Reference (planned) - Built-in type validators
- Tutorial: Validation (planned) - Step-by-step guide
