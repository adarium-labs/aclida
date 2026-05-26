-------------------------------------------------------------------------------
--  Command Prerequisites Example - Login-gated command execution
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates the most common prerequisite use case:
--  "You must be logged in before you can publish."
--
--  Commands:
--    prerequisites_example login       -- creates a session file
--    prerequisites_example publish     -- requires the session file
--    prerequisites_example logout      -- removes the session file
--
--  The publish command has exactly ONE prerequisite: a session file must exist.
--  If you run publish without login first, the prerequisite fails with a
--  clear error message and the handler never runs.
--
--  Demonstrated requirements:
--    FUNC-CMD-016 - declarative prerequisite registration
--    FUNC-CMD-017 - built-in file-existence prerequisite
--    FUNC-CMD-018 - short-circuit failure (stops before handler)
--    FUNC-CMD-019 - custom failure message ("You must login first")
--
--  Usage:
--    cd libs/cli/examples/prerequisites && alr build
--    ./bin/prerequisites_example publish
--      -> Error: You must login first
--    ./bin/prerequisites_example login
--      -> Created session at /tmp/aclida_session.txt
--    ./bin/prerequisites_example publish
--      -> Publishing artifact...
--    ./bin/prerequisites_example logout
--      -> Removed session
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types; use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Prerequisites;

with Prerequisites_Example_Support;

procedure Prerequisites_Example is

   package Cmd  renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Pre  renames Aclida.CLI.Prerequisites;
   package Demo renames Prerequisites_Example_Support;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("prerequisites_example"),
        Description => To_String_Type ("Demonstrate login-gated command execution"));

   Login_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("login"),
        To_String_Type ("Create a session so you can publish"));

   Publish_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("publish"),
        To_String_Type ("Publish an artifact (requires login first)"));

   Logout_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("logout"),
        To_String_Type ("Remove your session"));

   Login_Id   : Cmd.Command_Id;
   Publish_Id : Cmd.Command_Id;
   Logout_Id  : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

    --  The publish command requires a session file.
    --  Prerequisites MUST be added before the command is registered.
    --  @relation(FUNC-CMD-016) @relation(FUNC-CMD-017) @relation(FUNC-CMD-019)
    Cmd.Add_Prerequisite
      (Publish_Cmd,
       Pre.Require_File
         (Path    => To_String_Type (Demo.Session_File_Path),
          Message => To_String_Type ("You must login first")));

    --  Register subcommands (after prerequisites are attached)
    Root.Add_Subcommand (App, Login_Cmd, Login_Id, Demo.Handle_Login'Access);
    Root.Add_Subcommand (App, Publish_Cmd, Publish_Id, Demo.Handle_Publish'Access);
    Root.Add_Subcommand (App, Logout_Cmd, Logout_Id, Demo.Handle_Logout'Access);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Prerequisites_Example;
