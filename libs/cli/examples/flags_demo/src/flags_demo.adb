-------------------------------------------------------------------------------
--  Flags Demo Example - Flag Types and Patterns with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates FLAG patterns with the new API:
--    - Negatable flags: --[no-]verbose, --[no-]debug (default behavior)
--    - Non-negatable flags: --force (No_Negation => True)
--    - Hidden default flags: --quiet (Hide_Default_Value => True)
--    - Short-only flags: -S (no long name)
--    - Automatic --help and --version from Root_Command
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
--    - New_Flag with negation support (default)
--    - New_Flag with No_Negation => True
--    - New_Flag with Hide_Default_Value => True
--    - New_Flag with Short_Name only (no Long_Name)
--    - Add_Flag to register flags on Root_Command
--    - Get_Flag to access flag values in handler
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Flags_Demo_Handler;

procedure Flags_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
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

   ---------------------------------------------------------------------------
   --  Define Custom Flags
   ---------------------------------------------------------------------------

   --  Negatable flag: --verbose or --no-verbose
   --  Default: negation allowed (shows as --[no-]verbose in help)
   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   --  Negatable flag: --debug or --no-debug
   Debug_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("debug"),
        Short_Name  => 'd',
        Description => To_String_Type ("Enable debug mode"));

   --  Non-negatable flag: only --force (not --no-force)
   Force_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("force"),
        Short_Name  => 'f',
        Description => To_String_Type ("Force operation without confirmation"),
        No_Negation => True);

   --  Flag with hidden default value in help
   Quiet_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name          => To_String_Type ("quiet"),
        Short_Name         => 'q',
        Description        => To_String_Type ("Suppress non-essential output"),
        Hide_Default_Value => True);

   --  Short-only flag: only -S (no long name like --something)
   --  Useful for single-letter flags that don't need a long form.
   --  Looked up by single character: Get_Flag(Context, "S")
   Short_Only_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Short_Name  => 'S',
        Description => To_String_Type ("Enable special mode (short-only)"),
        No_Negation => True);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Custom Flags
   ---------------------------------------------------------------------------
   Root.Add_Flag (App, Verbose_Flag);
   Root.Add_Flag (App, Debug_Flag);
   Root.Add_Flag (App, Force_Flag);
   Root.Add_Flag (App, Quiet_Flag);
   Root.Add_Flag (App, Short_Only_Flag);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Flags_Demo;
