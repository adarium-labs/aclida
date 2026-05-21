-------------------------------------------------------------------------------
--  Positional Arguments Demo - All Positional Argument Kinds with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates ALL positional argument kinds side by side:
--
--    converter convert <input> <output> <format> [workers]
--    converter archive   <output> <sources...>
--
--  Argument kinds shown:
--
--  1. Typed string positional argument (Create_Argument):
--       converter convert input.txt ...
--     Value stored as String_Type; accessed via the captured Argument_Access
--     handle (Types.Input_Arg.Is_Set / Args.Get_Value (Types.Input_Arg)).
--
--  2. Typed string positional argument (Create_Argument):
--       converter convert ... output.bin ...
--     Same captured-handle pattern — two string args in sequence demonstrate
--     that position order matches registration order.
--
--  3. Typed enum positional argument (Constrained.Enumerations.Create_Argument):
--       converter convert ... text|binary|csv|json ...
--     The framework converts the token to Output_Format at parse time.
--     Invalid values (e.g., "yaml") produce a parse error listing allowed
--     values before the handler is called.
--
--  4. Typed integer positional argument (Constrained.Integers.Create_Argument):
--       converter convert ... [1..16]
--     Optional (zero-or-one arity) with default 1. Range is validated at
--     parse time.
--
--  5. Required variadic positional argument (Constrained.Strings.Create_Argument
--     with Arity => Ari.One_Plus):
--       converter archive <output> <source>...
--     The "archive" subcommand demonstrates a single required output arg
--     and a required variadic source arg (1..infinity).
--     In help this renders as <sources…> (U+2026 ellipsis indicator).
--     Handler accesses all values via Strings.Get_Values (Archive_Sources_Arg).
--
--  Usage:
--    converter convert input.txt output.bin binary      -> all required, workers=1
--    converter convert input.txt output.json json 4     -> all four args
--    converter convert --help                           -> shows convert help
--    converter archive output.tar file1.txt file2.txt   -> variadic subcommand
--    converter archive --help                           -> shows archive help
--    converter --help                                   -> shows root help
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Positional_Args_Demo_Types;
with Positional_Args_Demo_Handler;

procedure Positional_Args_Demo is

   package Cmd renames Aclida.CLI.Command;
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
         Handler     => Handler.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  Subcommand Definitions
   ---------------------------------------------------------------------------

   Convert_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("convert"),
        To_String_Type ("Convert a file to a different format"));

   Archive_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("archive"),
        To_String_Type ("Create an archive from source files"));

   Convert_Id : Cmd.Command_Id;
   Archive_Id : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Convert Subcommand with Its Positional Arguments
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Convert_Cmd, Convert_Id, Handler.Handle_Convert'Access);
   Root.Add_Option (App, Convert_Id, Types.Input_Arg);    --  position 1: <input>
   Root.Add_Option (App, Convert_Id, Types.Output_Arg);   --  position 2: <output>
   Root.Add_Option (App, Convert_Id, Types.Format_Arg);   --  position 3: <format>
   Root.Add_Option (App, Convert_Id, Types.Workers_Arg);  --  position 4: [workers]

   ---------------------------------------------------------------------------
   --  Register Archive Subcommand with Its Positional Arguments
   --
   --  The archive subcommand demonstrates a required variadic positional
   --  argument (Ari.One_Plus = 1..infinity). In help output the sources
   --  argument renders as <sources…> (U+2026 ellipsis indicator).
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Archive_Cmd, Archive_Id, Handler.Handle_Archive'Access);
   Root.Add_Option (App, Archive_Id, Types.Archive_Output_Arg);   --  position 1: <output>
   Root.Add_Option (App, Archive_Id, Types.Archive_Sources_Arg);  --  position 2+: <sources...>

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Positional_Args_Demo;
