-------------------------------------------------------------------------------
--  Flags Demo Example - Flag Types and Patterns with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates FLAG patterns with the captured-handle API
--  (FUNC-HCAA-001, FUNC-HCAA-003, ADR-0015):
--    - Negatable flags: --[no-]verbose, --[no-]debug (default behavior)
--    - Non-negatable flags: --force (No_Negation => True)
--    - Hidden default flags: --quiet (Hide_Default_Value => True)
--    - Short-only flags: -S (no long name)
--    - Automatic --help and --version from Root_Command
--
--  All Flag_Access handles are declared in Flags_Demo_Handler (the handler
--  package).  This procedure registers them with Add_Flag and then calls
--  Root.Run.  The handler reads their state after parsing without any
--  Ctx.Get_Flag call.
--
--  Usage:
--    flags_demo                      -> Show all flags as disabled
--    flags_demo --verbose            -> Enable verbose mode
--    flags_demo --no-verbose         -> Explicitly disable verbose
--    flags_demo --debug --force      -> Enable multiple flags
--    flags_demo -S                   -> Enable short-only flag
--    flags_demo --help               -> Shows help with flag descriptions
--    flags_demo --version            -> Shows version
--
--  Key API Features Demonstrated:
--    - Flag_Access handles declared in handler package (shared access)
--    - New_Flag with negation support (default)
--    - New_Flag with No_Negation => True
--    - New_Flag with Hide_Default_Value => True
--    - New_Flag with Short_Name only (no Long_Name)
--    - Add_Flag to register flags on Root_Command
--    - Args.Get_Flag (Handle) to read flag values in handler (no Ctx.Get_Flag)
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Flags_Demo_Handler;

procedure Flags_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handler renames Flags_Demo_Handler;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("flags_demo"),
        Description => To_String_Type ("Demonstrates flag types and patterns"),
        Handler     => Handler.Handle_Flags'Access);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Flags
   --
   --  The Flag_Access handles are defined in Flags_Demo_Handler.  We pass
   --  them directly to Add_Flag.  After parsing, the handler reads their
   --  Is_Set state without any Ctx lookup.
   ---------------------------------------------------------------------------
   Root.Add_Flag (App, Handler.Verbose_Flag);
   Root.Add_Flag (App, Handler.Debug_Flag);
   Root.Add_Flag (App, Handler.Force_Flag);
   Root.Add_Flag (App, Handler.Quiet_Flag);
   Root.Add_Flag (App, Handler.Short_Only_Flag);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Flags_Demo;
