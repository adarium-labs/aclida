# How To: Validate User Input

This guide shows how to check the values a user gives and the combinations of
arguments, so that a handler only runs on valid input.

## Problem

You want the framework to reject a bad value or a bad combination of
arguments with a clear message, before your handler runs.

## Steps

The fragments come from the complete example below. The full catalogue of
validators, rules and evaluation rules is in the
[Validation API reference](../reference/api-validation.md).

1. **Give every value its Ada type.** Declare the argument with the typed
   factory of a constrained generic; the parser checks the range of the type:

   ```ada
   type Port_Number is range 1 .. 65_535;
   package Ports is new
     Aclida.CLI.Types.Constrained.Integers (T => Port_Number);
   ```

2. **Attach a value validator** for a check the type cannot express. The
   function returns `Validation_Success` or `Validation_Failure (Message)`:

   ```ada
   A.Ports.Add_Validator (A.Port_Opt, A.Unprivileged'Access);
   ```

3. **Declare the rules between arguments** with the relationship helpers and
   `Add_Constraint`:

   ```ada
   Root.Add_Constraint (App, Rel.Mutually_Exclusive ([Json, Yaml]));
   Root.Add_Constraint (App, Rel.Exactly_One ([Prod, Staging]));
   ```

4. **Choose how a rule fails.** A rule is an error by default: every failure
   is collected and reported together. Wrap it in `Rules.As_Fatal` to stop the
   evaluation at that rule, in `Rules.As_Warning` to report it without
   blocking the handler, and give it a message with `Rules.With_Message`:

   ```ada
   Root.Add_Constraint
     (App,
      Rules.As_Fatal
        (Rules.With_Message
           (Rel.Conflicts (Prod, Json),
            To_String_Type ("a production deployment cannot use '--json'"))));
   ```

5. **Declare secrets sensitive** (`Sensitive => True` on the factory), so
   their values never appear in a diagnostic.

6. **Run the program** and check each outcome (below): a valid run, a
   validator failure, a masked sensitive value, two collected rule failures,
   and a fatal rule that stops the evaluation.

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
      if Code_Point_Length (Value) < 8 then  --  characters, not bytes (Length counts bytes on standard)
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

The crate is set up as in [Use Aclida in an Alire Crate](use-aclida-in-a-crate.md).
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
error: the value of '--token' does not pass validation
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

## Mistakes in a Declaration

A declaration that breaks a rule of the option value surface (for example
delimiters with a single-value arity) fails its factory precondition before
the program runs. The rules are listed under "Declaration Checks" in the
[Validation API reference](../reference/api-validation.md).

## See Also

- [`libs/cli/examples/validation_app`](../../../libs/cli/examples/validation_app/):
  typed validators and enumeration representations
- [`libs/cli/examples/relationships_demo`](../../../libs/cli/examples/relationships_demo/):
  every relationship helper and the condition/effect API
- [Command API](../reference/api-command.md): `Add_Constraint`
- [ADR-0030](../../adr/0030-diagnostic-value-and-rendering.md),
  [ADR-0034](../../adr/0034-command-scoped-constraints.md)
- [Validation API reference](../reference/api-validation.md): every validator, helper, modifier and evaluation rule
