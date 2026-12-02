-------------------------------------------------------------------------------
--  Raw Argv Demo - Main
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  The smallest program that shows the raw argv octets of a value reaching a
--  handler (U0 T4 and T5): one positional constrained-string argument, direct
--  mode, the handler prints Get_Raw_Value and Get_Value as hex.
--
--  Usage:
--    raw_argv_demo caf<E9>.txt   -> raw: 63 61 66 E9 2E 74 78 74
--                                   text: 63 61 66 EF BF BD 2E 74 78 74
--    raw_argv_demo café.txt      -> raw = text (C3 A9 both)

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Raw_Argv_Demo_Handler;

procedure Raw_Argv_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handler renames Raw_Argv_Demo_Handler;

   use String_Types;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("raw_argv_demo"),
        Description => To_String_Type ("Shows the raw argv octets and the text of a file name"),
        Handler     => Handler.Handle_Show'Access);

   Exit_Status : Root.Exit_Code;

begin
   Root.Set_Version (App, To_String_Type ("0.1.0-dev"));

   --  Direct mode: the positional token is the value, not a subcommand name.
   Root.Set_Direct_Mode (App);
   Root.Add_Argument (App, Handler.Path_Arg);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Raw_Argv_Demo;
