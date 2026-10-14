# Exit Codes Reference

An application documents the exit statuses of each command, and the framework
lists them in the `Exit status:` section of the help, in the `EXIT STATUS`
section of the man page and in the Command IR dump. A declaration is
documentation: the status a run returns comes from the handler
(`Set_Exit_Code`, `Request_Exit`) or from the framework (usage error,
internal error, hook rejection). The framework does not check that the two
match.

Specification: [exit-code declaration tech spec](../../tech-specs/exit-code-declaration.md)
(section 16 for the reserved codes); requirements
[`llr_7_exit_codes`](../../../requirements/llr/llr_7_exit_codes.yaml).

## Types

```ada
--  Aclida.Defaults (re-exported by Aclida.CLI.Commands.Root_Command)
subtype Exit_Code is String_Types.Command_Line.Exit_Status;
Exit_Success       : constant Exit_Code := String_Types.Command_Line.Success;   --  0
Exit_Failure       : constant Exit_Code := String_Types.Command_Line.Failure;   --  1
Exit_Usage_Error   : constant Exit_Code := 2;
Exit_Internal      : constant Exit_Code := 3;
Exit_Hook_Rejected : constant Exit_Code := 4;

function Is_Reserved_Exit_Code (Code : Exit_Code) return Boolean;   --  2, 3, 4, 64, 78

--  Aclida.CLI.Command
type Exit_Code_Style is (Style_None, Style_Plain, Style_Sysexits);
type Exit_Code_Declaration_Status is (Declared, Rejected_Reserved, Rejected_Capacity);
type Exit_Code_Entry is record
   Code        : Exit_Code;
   Description : String_Type;
   From_Style  : Boolean := False;   --  installed by Set_Exit_Code_Style
end record;
type Exit_Code_Entry_Array is array (Natural range <>) of Exit_Code_Entry;
```

## Statuses the Framework Returns

| Status | Name | When |
|--------|------|------|
| `0` | `Exit_Success` | the handler completed without setting a status |
| `2` | `Exit_Usage_Error` | a parse or validation error (`64`, `EX_USAGE`, under `Style_Sysexits`) |
| `3` | `Exit_Internal` | an internal error, under every style |
| `4` | `Exit_Hook_Rejected` | a hook rejected the run (`78`, `EX_CONFIG`, under `Style_Sysexits`) |

A hook rejection ends the run (llr_3_hooks.14) when a hook returns
`Hook_Error` at `On_Initialize`, `On_Pre_Handler` or `On_Post_Handler`, or
returns `Hook_Short_Circuit` or `Hook_Error` at `On_Pre_Parse`,
`On_Post_Parse` or `On_Validation_Success`. The rejection status is distinct
from the usage-error status, and the run always prints a diagnostic first.
The style that applies is the one of the resolved command once the command
path is known, else the one of the root.

## Reserved Codes

The codes the framework emits for its own reasons are **reserved** under every
style: `2`, `3`, `4`, `64` and `78`. An application cannot declare them.
`0`, `1` and `70` stay declarable.

## Declaring Codes

```ada
procedure Add_Exit_Code (Root : Root_Command_Access; Code : Exit_Code; Description : String_Type)
with Pre => not Aclida.Defaults.Is_Reserved_Exit_Code (Code);

procedure Add_Exit_Code
  (Root        : Root_Command_Access;
   Code        : Exit_Code;
   Description : String_Type;
   Status      : out Aclida.CLI.Command.Exit_Code_Declaration_Status);

procedure Add_Exit_Code
  (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Code : Exit_Code; Description : String_Type)
with Pre => not Aclida.Defaults.Is_Reserved_Exit_Code (Code);

procedure Add_Exit_Code
  (Root        : Root_Command_Access;
   Id          : Aclida.CLI.Command.Command_Id;
   Code        : Exit_Code;
   Description : String_Type;
   Status      : out Aclida.CLI.Command.Exit_Code_Declaration_Status);
```

- The form without `Status` carries a caller-proved precondition: declaring a
  reserved code is a programming error (an `Assertion_Error` at run time with
  assertions on, a proof obligation under SPARK).
- The form with `Status` never fails. A reserved code changes nothing and
  reports `Rejected_Reserved`. A new code on a full table
  (`Max_Exit_Codes` crate configuration variable, default 24) changes nothing
  and reports `Rejected_Capacity`. Any other code is stored and reports
  `Declared`. Use it for codes the application does not know at compile time.
- Redeclaring a code replaces its description.
- The `Id` forms declare on a sub-command. Codes are per command: a command
  does not inherit the codes of its ancestors.

## Conventional Bundles

```ada
procedure Set_Exit_Code_Style (Root : Root_Command_Access; Style : Aclida.CLI.Command.Exit_Code_Style);
procedure Set_Exit_Code_Style
  (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Style : Aclida.CLI.Command.Exit_Code_Style);
function Get_Exit_Code_Style (Root : Root_Command_Access) return Aclida.CLI.Command.Exit_Code_Style;
function Get_Exit_Codes (Root : Root_Command_Access) return Aclida.CLI.Command.Exit_Code_Entry_Array;
```

- `Style_Plain` installs `0`, `1`, `2`, `3` and `4` with their conventional
  descriptions.
- `Style_Sysexits` installs the BSD sysexits codes `64` .. `78`.
- `Style_None` (the initial state) removes the bundle entries; the help then
  lists only the explicitly declared codes.

`Set_Exit_Code_Style` is the only writer of the reserved entries, and the
framework picks its own usage-error and hook-rejection statuses from the
installed style. `Get_Exit_Codes` returns the entries in ascending code
order; the `Id` overloads read a sub-command.

## Complete Example

`src/exit_codes_handles.ads`:

```ada
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Hooks;
with String_Types; use String_Types;

package Exit_Codes_Handles is

   package Args renames Aclida.CLI.Arguments;

   Fail_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("fail"),
        Description => To_String_Type ("Fail with status 69"),
        No_Negation => True);

   Reject_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("reject"),
        Description => To_String_Type ("Make the policy hook reject the run"),
        No_Negation => True);

   --  What the never-failing Add_Exit_Code reported for code 2.
   Reserved_Status : Aclida.CLI.Command.Exit_Code_Declaration_Status;

   procedure Handle (Context : in out Aclida.CLI.Context.Execution_Context);

   procedure Policy_Hook
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result);

end Exit_Codes_Handles;
```

`src/exit_codes_handles.adb`:

```ada
with Ada.Text_IO;

package body Exit_Codes_Handles is

   procedure Handle (Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      if Args.Get_Flag (Fail_Flag) then
         Ada.Text_IO.Put_Line ("service unavailable");
         Aclida.CLI.Context.Set_Exit_Code (Context, 69);
      else
         Ada.Text_IO.Put_Line
           ("declaring code 2 reported "
            & Aclida.CLI.Command.Exit_Code_Declaration_Status'Image
                (Reserved_Status));
      end if;
   end Handle;

   procedure Policy_Hook
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      if Args.Get_Flag (Reject_Flag) then
         Aclida.CLI.Context.Set_Error
           (Context, To_String_Type ("the policy hook rejected the run"));
         Result := Aclida.CLI.Hooks.Hook_Error;
      else
         Result := Aclida.CLI.Hooks.Hook_Continue;
      end if;
   end Policy_Hook;

end Exit_Codes_Handles;
```

`src/exit_codes.adb`:

```ada
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Hooks;
with Exit_Codes_Handles;
with String_Types; use String_Types;

procedure Exit_Codes is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handles renames Exit_Codes_Handles;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("svc"),
        Description => To_String_Type ("Exit code demo"),
        Handler     => Handles.Handle'Access);

   Status : Root.Exit_Code;

begin
   Root.Add_Flag (App, Handles.Fail_Flag);
   Root.Add_Flag (App, Handles.Reject_Flag);

   --  The conventional plain bundle: 0, 1, 2, 3 and 4.
   Root.Set_Exit_Code_Style (App, Aclida.CLI.Command.Style_Plain);

   --  An application code (the precondition rejects a reserved one).
   Root.Add_Exit_Code (App, 69, To_String_Type ("Service unavailable"));

   --  The never-failing form reports instead of failing.
   Root.Add_Exit_Code
     (App, 2, To_String_Type ("My usage error"), Handles.Reserved_Status);

   Root.Register_Global_Hook
     (App, Aclida.CLI.Hooks.On_Validation_Success, Handles.Policy_Hook'Access);

   Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Status));
end Exit_Codes;
```

The crate is set up as in the [tutorial](../tutorials/01-getting-started.md).
Output (checked with `bbt --exact_match`):

```text
$ ./bin/exit_codes; echo "exit: $?"
declaring code 2 reported REJECTED_RESERVED
exit: 0
$ ./bin/exit_codes --fail; echo "exit: $?"
service unavailable
exit: 69
$ ./bin/exit_codes --reject; echo "exit: $?"
error: the policy hook rejected the run
exit: 4
$ ./bin/exit_codes --bogus; echo "exit: $?"
error: unknown option '--bogus'
  |
  | svc --bogus
  |     ^^^^^^^
exit: 2
```

The `Exit status:` section of `./bin/exit_codes --help`:

```text
Exit status:
  0   Success
  1   General failure
  2   Usage error
  3   Internal error
  4   Rejected by a hook
  69  Service unavailable
```

## See Also

- [Command API](api-command.md)
- [Generate Man Pages](../how-to/man-pages.md): the `EXIT STATUS` section
- [Help API](api-help.md): `Section_Exit_Codes`
