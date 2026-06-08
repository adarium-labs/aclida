-------------------------------------------------------------------------------
--  Value Provider (.env) Example - main
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Builds a root command with --host, --port and a sensitive --db-pass,
--  registers a Dotenv_Provider over an inline `.env` document, and runs the
--  application.  The handler (Dotenv_App.Handle_Show) prints each resolved
--  value together with the Value_Source it came from.
--
--  Precedence (FUNC-SHELL-003-C):  CLI > Environment > dotenv > Default
--  so `--host db.local` on the command line wins over the .env HOST entry.
--
--  The option handles and the value provider live at LIBRARY level (in
--  Dotenv_App), as required by the captured-handle pattern (ADR-0015): the
--  framework stores them, so locals here would fail an accessibility check.
--
--  @relation(FUNC-SHELL-003-B) @relation(FUNC-SHELL-003-C)
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types; use String_Types;
with Aclida.CLI.Commands.Root_Command;

with Dotenv_App;

procedure Value_Provider_Dotenv is

   package Root renames Aclida.CLI.Commands.Root_Command;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("value_provider_dotenv"),
        Description => To_String_Type ("Resolve options from a pluggable .env value provider"),
        Handler     => Dotenv_App.Handle_Show'Access);

   Exit_Status : Root.Exit_Code;

begin
   Root.Set_Version (App, To_String_Type ("0.1.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   --  Register the three options on the root command.
   Root.Add_Option (App, Dotenv_App.Host_Opt);
   Root.Add_Option (App, Dotenv_App.Port_Opt);
   Root.Add_Option (App, Dotenv_App.Db_Pass_Opt);

   --  Register the value provider.  It fills the Configuration_Provider slot
   --  and is consulted for options left unresolved after CLI + environment.
   --  @relation(FUNC-SHELL-003-B)
   Root.Register_Value_Provider (App.all, Dotenv_App.Provider_Ref);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));
end Value_Provider_Dotenv;
