-------------------------------------------------------------------------------
--  Custom Shell Example — Application-Registered Completion Shell Backend
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example is the usage reference for the extensible completion shell
--  backend API (llr_20_shell.32, ADR-0038): an application defines a
--  Shell_Backend descendant, registers it on its own root command before
--  running, and then gets the whole completion surface for free.
--
--  What it shows
--  -------------
--    - a toy Nushell-like backend (`nu`, alias `nushell`) implemented in
--      Custom_Shell_Handler;
--    - registration through Register_Shell_Backend before Run, with the
--      returned Aclida.Results Result_Type checked (failure would abort);
--    - `custom_shell completion` (no positional) lists the four built-ins
--      first, then the registered `nu` backend (llr_20_shell.45);
--    - `custom_shell completion nu` prints the backend's own script
--      (llr_20_shell.31/.41);
--    - `custom_shell completion nushell` accepts the alias
--      (llr_20_shell.46);
--    - `custom_shell completion csh` is rejected at parse time with the
--      registry-derived invalid-value diagnostic (llr_20_shell.46);
--    - `custom_shell completion nu --install` resolves the backend's install
--      path and reports the reload hint (llr_20_shell.48).
--
--  The backend object is library level and aliased (ADR-0015): the registry
--  keeps only a non-owning access value and the application keeps ownership.
--
--  Requirements: FUNC-SHELL-009
--  ADR: docs/adr/0038-application-registered-shell-backends.md
--
--  Usage:
--    alr build
--    ./bin/custom_shell                        # banner; registration succeeded
--    ./bin/custom_shell completion             # built-ins then nu
--    ./bin/custom_shell completion nu          # custom backend's script
--    ./bin/custom_shell completion nushell     # the alias
--    ./bin/custom_shell completion csh         # usage error (invalid value)
--    ./bin/custom_shell completion nu --install
--
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Text_IO;

with String_Types; use String_Types;

with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Completion.Shells.Registry;

with Custom_Shell_Handler;

procedure Custom_Shell is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Registry renames Aclida.CLI.Completion.Shells.Registry;
   package Handler renames Custom_Shell_Handler;
   package IO renames Ada.Text_IO;

   ---------------------------------------------------------------------------
   --  Root command with the custom backend registered at setup time
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("custom_shell"),
        Description => To_String_Type ("Register a Nushell-like completion shell backend"),
        Handler     => Handler.Handle_Root'Access);

   --  llr_20_shell.42/.43/.44: registration is a Result, not an exception.
   --  It must happen before the first Run; a name/alias collision or a late
   --  call returns a failure to handle here.
   Registration : constant Registry.Result_Type :=
     Root.Register_Shell_Backend (App, Handler.Nu_Access);

   Exit_Status : Root.Exit_Code := Root.Exit_Success;

begin
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   if Registry.Registry_Results.Is_Failure (Registration) then
      IO.Put_Line
        (IO.Standard_Error,
         "custom_shell: could not register the 'nu' shell backend (name/alias collision or late registration)");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Root.Exit_Failure));
      return;
   end if;

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Custom_Shell;
