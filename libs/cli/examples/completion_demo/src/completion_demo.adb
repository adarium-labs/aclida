-------------------------------------------------------------------------------
--  Completion Demo Example - Shell Completion Configuration with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates shell completion from an application author's
--  perspective, with an emphasis on the shell-completion polish features:
--
--    - FUNC-SHELL-016: built-in "completion <shell>" script generation with the
--      single positional shell selector. When omitted, the shell is
--      auto-detected from $SHELL (exit 1 if it cannot be determined);
--      --install writes the script to the per-shell XDG path.
--    - FUNC-SHELL-014: a Repeatable option (--tag) stays in TAB suggestions
--      after it has been used; a non-repeatable option/flag is dropped once
--      already matched on the command line.
--    - FUNC-SHELL-015: in the nested chain "project build", options inherited
--      from the ancestor command "project" (--project-dir) are offered
--      alongside the deepest command's own options.
--    - FUNC-SHELL-020: delimited and optional values in "project build":
--      "--tag quick,s<TAB>" completes the field after the last delimiter
--      (quick,slow); a bare "--color" never takes the next word, while
--      "--color=<TAB>" offers always, never, auto.
--    - Value_Hint metadata for shell-native path completion
--    - Custom Completion_Provider callbacks for dynamic suggestions
--
--  Usage:
--    completion_demo completion bash                 # positional shell selector
--    completion_demo completion zsh                  # positional shell selector
--    completion_demo completion                      # shell auto-detected from $SHELL
--    completion_demo generate --output ./completion_demo.sh --format json
--    completion_demo inspect --config-dir ~/.config/completion_demo
--    completion_demo project build                   # nested chain (FUNC-SHELL-015)
--    completion_demo project build --tag quick,slow --color=never
--    completion_demo __complete -- project build --tag quick,s   # quick,slow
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

   --  FUNC-SHELL-015: "project" is an ancestor command holding an inheritable
   --  option (--project-dir); "build" is its nested leaf.
   Project_Cmd : Cmd.Command :=
     Cmd.Make_Command (To_String_Type ("project"), To_String_Type ("Namespace for the nested completion chain"));
   Build_Cmd   : Cmd.Command :=
     Cmd.Make_Command (To_String_Type ("build"), To_String_Type ("Nested leaf inheriting --project-dir"));

   Generate_Id : Cmd.Command_Id;
   Inspect_Id  : Cmd.Command_Id;
   Project_Id  : Cmd.Command_Id;
   Build_Id    : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   Handler.Register_Constraints;

   Root.Add_Subcommand (App, Generate_Cmd, Generate_Id, Handler.Handle_Generate'Access);
   Root.Add_Subcommand (App, Inspect_Cmd, Inspect_Id, Handler.Handle_Inspect'Access);

   --  FUNC-SHELL-014/015: register the repeatable --tag option on the nested
   --  leaf 'build', and the inheritable --project-dir option on the ancestor
   --  'project'. Registering on the ancestor makes it appear in the nested
   --  subcommand's completion candidates (FUNC-SHELL-015).
   Root.Add_Subcommand (App, Project_Cmd, Project_Id, Handler.Handle_Project'Access);
   Root.Add_Subcommand (App, Project_Id, Build_Cmd, Build_Id, Handler.Handle_Project_Build'Access);

   Root.Add_Option (App, Project_Id, Handler.Project_Dir_Option);
   Root.Add_Option (App, Build_Id, Handler.Tag_Option);
   Root.Add_Option (App, Build_Id, Handler.Color_Option);

   --  Register captured handles on the appropriate subcommands.
   --  Completion metadata (Value_Hint, Completion_Provider) is already
   --  embedded in the handles declared in Completion_Demo_Handler.
   Root.Add_Option (App, Generate_Id, Handler.Output_Option);
   Root.Add_Option (App, Generate_Id, Handler.Format_Option);
   Root.Add_Option (App, Inspect_Id, Handler.Config_Dir_Option);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Completion_Demo;
