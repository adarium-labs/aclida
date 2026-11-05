# How To: Declare Exit Codes

This guide shows how to document the exit statuses of a command and make the
run return them. Types, overloads and the reserved set are in the
[Exit Codes reference](../reference/api-exit-codes.md).

## Problem

You want `--help` (and the man page) to list the exit statuses of your
program, your handler to return its own status, and a policy hook to reject
a run with the framework's hook-rejection status.

## Steps

1. Install the conventional bundle with `Root.Set_Exit_Code_Style` (here
   `Style_Plain`: 0, 1, 2, 3, 4).
2. Declare each application code with `Root.Add_Exit_Code (App, Code,
   Description)`. Use a code outside the reserved set 2, 3, 4, 64, 78; the
   plain form rejects a reserved code by precondition.
3. For a code you only know at run time, use the form with a `Status` out
   parameter: it never fails and reports `Rejected_Reserved` or
   `Rejected_Capacity` instead.
4. In the handler, return your status with
   `Aclida.CLI.Context.Set_Exit_Code (Context, Code)`.
5. In a hook, return `Hook_Error` (after `Set_Error` for the message) to
   reject the run.
6. Pass the result of `Root.Run` to `Ada.Command_Line.Set_Exit_Status`.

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
         Result := Aclida.CLI.Hooks.Hook_Types.Hook_Error;
      else
         Result := Aclida.CLI.Hooks.Hook_Types.Hook_Continue;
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

The crate is set up as in [Use Aclida in an Alire Crate](use-aclida-in-a-crate.md).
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

- [Exit Codes reference](../reference/api-exit-codes.md)
- [Generate Man Pages](man-pages.md): the `EXIT STATUS` section
