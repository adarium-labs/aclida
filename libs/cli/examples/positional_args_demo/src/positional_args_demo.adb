-------------------------------------------------------------------------------
--  Positional Arguments Demo - All Positional Argument Kinds with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates ALL positional argument kinds side by side,
--  using a file-converter command as a realistic scenario:
--
--    converter <input> <output> <format> [workers]
--
--  Argument kinds shown:
--
--  1. String positional argument (New_Argument):
--       converter input.txt ...
--     Value stored as String_Type; accessed via Get_Argument by name.
--     No automatic type conversion — the base for future constraints
--     (file-existence check, URL validation, regex, etc.).
--
--  2. String positional argument (New_Argument):
--       converter ... output.bin ...
--     Same pattern as above — two string args in sequence demonstrate
--     that position order matches registration order.
--
--  3. Typed enum positional argument (Constrained.Enumerations.Create_Argument):
--       converter ... text|binary|csv|json ...
--     The framework converts the token to Output_Format at parse time.
--     Invalid values (e.g., "yaml") produce a parse error listing allowed
--     values before the handler is called. Accessed via Get_Argument_Ref +
--     Format_Options.Get_Value — no manual string conversion in the handler.
--
--  4. Typed integer positional argument (Constrained.Integers.Create_Argument):
--       converter ... [1..16]
--     Optional (zero-or-one arity) with default 1. Range is validated at
--     parse time. Accessed via Get_Argument_Ref + Worker_Options.Get_Value.
--
--  Key API points:
--    - Positional args are registered via Root.Add_Option (same call as named
--      options — the framework distinguishes them by Is_Argument internally).
--    - Registration ORDER determines which token maps to which argument.
--    - String args: Get_Argument (Context, Name) -> Argument_Result
--    - Typed args:  Get_Argument_Ref (Context, Name) -> Argument_Access
--                   then Pkg.Get_Value (Ref) -> T  (type-safe, no parsing)
--
--  Usage:
--    converter                                  -> shows missing-args message
--    converter input.txt output.bin binary      -> all required, workers=1
--    converter input.txt output.json json 4     -> all four args
--    converter --help                           -> shows all positional args
--    converter input.txt output.txt BAD         -> enum validation error
--    converter input.txt output.txt csv 99      -> range validation error
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Positional_Args_Demo_Types;
with Positional_Args_Demo_Handler;

procedure Positional_Args_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Types renames Positional_Args_Demo_Types;
   package Handler renames Positional_Args_Demo_Handler;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("converter"),
        Description => To_String_Type ("File converter demonstrating positional argument kinds"),
        Handler     => Handler.Handle_Convert'Access);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   Root.Set_Long_Description
     (App,
      To_String_Type
        ("Demonstrates all three positional argument kinds:"
         & ASCII.LF
         & "  <input>   - String positional (New_Argument, required)"
         & ASCII.LF
         & "  <output>  - String positional (New_Argument, required)"
         & ASCII.LF
         & "  <format>  - Typed enum positional (Create_Argument, required)"
         & ASCII.LF
         & "  [workers] - Typed integer positional (Create_Argument, optional, default 1)"));

   ---------------------------------------------------------------------------
   --  Register Positional Arguments
   --
   --  Positional arguments are registered in the order they appear on the
   --  command line. The first non-option token maps to the first registered
   --  positional arg, the second to the second, and so on.
   --
   --  All four are registered via Add_Option — positional args use the same
   --  registration path as named options. The framework identifies them as
   --  positional at run time via Is_Argument.
   ---------------------------------------------------------------------------
   Root.Add_Option (App, Types.Input_Arg);    --  position 1: <input>
   Root.Add_Option (App, Types.Output_Arg);   --  position 2: <output>
   Root.Add_Option (App, Types.Format_Arg);   --  position 3: <format>
   Root.Add_Option (App, Types.Workers_Arg);  --  position 4: [workers]

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Positional_Args_Demo;
