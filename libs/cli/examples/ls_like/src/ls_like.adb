-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Ls_Flags;
with Ls_Handler;

procedure Ls_Like is

   package Root renames Aclida.CLI.Commands.Root_Command;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("ls_like"),
        Description => To_String_Type ("An ls-like command in Ada"),
        Handler     => Ls_Handler'Access);

   Exit_Status : Root.Exit_Code;
begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Flags via Ls_Flags captured handles (FUNC-HCAA-001)
   --
   --  Ls_Flags.All_Flag and Ls_Flags.List_Flag are the same handle objects
   --  read by Ls_Handler — satisfying the registration-to-execution identity
   --  requirement (FUNC-HCAA-004).
   ---------------------------------------------------------------------------

   Root.Add_Flag (App, Ls_Flags.All_Flag);
   Root.Add_Flag (App, Ls_Flags.List_Flag);
   Root.Add_Option (App, Ls_Flags.Color_Option);
   Root.Add_Argument (App, Ls_Flags.Directories_Arg);

   --  Set direct mode: treat all positional args as arguments, not subcommands
   Root.Set_Direct_Mode (App);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));
end Ls_Like;
