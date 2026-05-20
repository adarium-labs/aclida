-------------------------------------------------------------------------------
--  Completion Demo Example - Shell Completion Configuration with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates shell completion from an application author's
--  perspective:
--    - Built-in "completion <shell>" script generation on the root command
--    - Value_Hint metadata for shell-native path completion
--    - Custom Completion_Provider callbacks for dynamic suggestions
--    - Subcommands with completion-aware options
--
--  Usage:
--    completion_demo completion bash
--    completion_demo generate --output ./completion_demo.sh --format json
--    completion_demo inspect --config-dir ~/.config/completion_demo
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Completion_Demo_Handler;

procedure Completion_Demo is

   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handler renames Completion_Demo_Handler;

   use String_Types;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("completion_demo"),
        Description => To_String_Type ("Demonstrates shell completion configuration"),
        Handler     => Handler.Handle_Root'Access);

   Generate_Cmd : Cmd.Command :=
     Cmd.Make_Command (To_String_Type ("generate"), To_String_Type ("Show completion-aware output options"));

   Inspect_Cmd : Cmd.Command :=
     Cmd.Make_Command (To_String_Type ("inspect"), To_String_Type ("Show completion-aware directory options"));

   Generate_Id : Cmd.Command_Id;
   Inspect_Id  : Cmd.Command_Id;
   Exit_Status : Root.Exit_Code;

begin
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   Handler.Register_Constraints;

   Root.Add_Subcommand (App, Generate_Cmd, Generate_Id, Handler.Handle_Generate'Access);
   Root.Add_Subcommand (App, Inspect_Cmd, Inspect_Id, Handler.Handle_Inspect'Access);

   --  Register captured handles on the appropriate subcommands.
   --  Completion metadata (Value_Hint, Completion_Provider) is already
   --  embedded in the handles declared in Completion_Demo_Handler.
   Root.Add_Option (App, Generate_Id, Handler.Output_Option);
   Root.Add_Option (App, Generate_Id, Handler.Format_Option);
   Root.Add_Option (App, Inspect_Id, Handler.Config_Dir_Option);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Completion_Demo;
