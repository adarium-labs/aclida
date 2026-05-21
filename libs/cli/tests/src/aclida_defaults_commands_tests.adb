--------------------------------------------------------------------------------
--  Aclida_Defaults_Commands_Tests - Unit Tests for Command Defaults (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-050) Command hierarchy capacity constants
--    @relation(FUNC-CONF-051) Built-in flag names and descriptions
--    @relation(FUNC-CONF-052) Exit code constants

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.Defaults.Commands;
with Aclida.CLI.Commands.Root_Command;
with Ada.Command_Line;
with String_Types; use String_Types;

package body Aclida_Defaults_Commands_Tests is

   use AUnit.Assertions;
   use Ada.Command_Line;
   package DCmd renames Aclida.Defaults.Commands;

   ---------------------------------------------------------------------------
   --  Test Cases - Command Hierarchy Capacity Constants  @relation(FUNC-CONF-050)
   ---------------------------------------------------------------------------

   procedure Test_Default_Max_Commands (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Default_Max_Commands = 256, "Default_Max_Commands should be 256");
   end Test_Default_Max_Commands;

   procedure Test_Default_Max_Aliases (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Default_Max_Aliases = 8, "Default_Max_Aliases should be 8");
   end Test_Default_Max_Aliases;

   procedure Test_Default_Max_Subcommands (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Default_Max_Subcommands = 64, "Default_Max_Subcommands should be 64");
   end Test_Default_Max_Subcommands;

   procedure Test_Default_Max_Path_Depth (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Default_Max_Path_Depth = 16, "Default_Max_Path_Depth should be 16");
   end Test_Default_Max_Path_Depth;

   procedure Test_Default_Max_Option_Aliases (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Default_Max_Option_Aliases = 4, "Default_Max_Option_Aliases should be 4");
   end Test_Default_Max_Option_Aliases;

   procedure Test_Default_Max_Stored_Values (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Default_Max_Stored_Values = 64, "Default_Max_Stored_Values should be 64");
   end Test_Default_Max_Stored_Values;

   procedure Test_Default_Max_Extended_Options (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Default_Max_Extended_Options = 64, "Default_Max_Extended_Options should be 64");
   end Test_Default_Max_Extended_Options;

   ---------------------------------------------------------------------------
   --  Test Cases - Built-In Flag Names and Descriptions  @relation(FUNC-CONF-051)
   ---------------------------------------------------------------------------

   procedure Test_Builtin_Help_Long (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DCmd.Builtin_Help_Long) = "help", "Builtin_Help_Long should be 'help'");
   end Test_Builtin_Help_Long;

   procedure Test_Builtin_Help_Description (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DCmd.Builtin_Help_Description) = "Display this help message and exit",
         "Builtin_Help_Description should be 'Display this help message and exit'");
   end Test_Builtin_Help_Description;

   procedure Test_Builtin_Version_Long (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DCmd.Builtin_Version_Long) = "version", "Builtin_Version_Long should be 'version'");
   end Test_Builtin_Version_Long;

   procedure Test_Builtin_Version_Description (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DCmd.Builtin_Version_Description) = "Display version information and exit",
         "Builtin_Version_Description should be 'Display version information and exit'");
   end Test_Builtin_Version_Description;

   ---------------------------------------------------------------------------
   --  Test Cases - Exit Code Constants  @relation(FUNC-CONF-052)
   ---------------------------------------------------------------------------

   procedure Test_Exit_Success (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Exit_Success = Ada.Command_Line.Success, "Exit_Success should equal Ada.Command_Line.Success (0)");
   end Test_Exit_Success;

   procedure Test_Exit_Failure (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Exit_Failure = Ada.Command_Line.Failure, "Exit_Failure should equal Ada.Command_Line.Failure (1)");
   end Test_Exit_Failure;

   procedure Test_Exit_Usage_Error (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Exit_Usage_Error = 2, "Exit_Usage_Error should be 2");
   end Test_Exit_Usage_Error;

   procedure Test_Exit_Internal (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DCmd.Exit_Internal = 3, "Exit_Internal should be 3");
   end Test_Exit_Internal;

   --  Verify that Defaults.Commands exit codes match the canonical source
   procedure Test_Exit_Codes_Match_Canonical (T : in out Commands_Defaults_Test) is
      pragma Unreferenced (T);
      package RC renames Aclida.CLI.Commands.Root_Command;
   begin
      --  Per FUNC-CONF-052, these SHALL be renames of the existing constants
      Assert
        (DCmd.Exit_Success = RC.Exit_Success, "Defaults.Commands.Exit_Success should match Root_Command.Exit_Success");
      Assert
        (DCmd.Exit_Failure = RC.Exit_Failure, "Defaults.Commands.Exit_Failure should match Root_Command.Exit_Failure");
      Assert
        (DCmd.Exit_Usage_Error = RC.Exit_Usage_Error,
         "Defaults.Commands.Exit_Usage_Error should match Root_Command.Exit_Usage_Error");
      Assert
        (DCmd.Exit_Internal = RC.Exit_Internal,
         "Defaults.Commands.Exit_Internal should match Root_Command.Exit_Internal");
   end Test_Exit_Codes_Match_Canonical;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Commands_Defaults_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Command hierarchy capacity constants (FUNC-CONF-050)
      S.Add_Test (Caller.Create ("Test_Default_Max_Commands", Test_Default_Max_Commands'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Aliases", Test_Default_Max_Aliases'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Subcommands", Test_Default_Max_Subcommands'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Path_Depth", Test_Default_Max_Path_Depth'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Option_Aliases", Test_Default_Max_Option_Aliases'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Stored_Values", Test_Default_Max_Stored_Values'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Extended_Options", Test_Default_Max_Extended_Options'Access));

      --  Built-in flag names and descriptions (FUNC-CONF-051)
      S.Add_Test (Caller.Create ("Test_Builtin_Help_Long", Test_Builtin_Help_Long'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Help_Description", Test_Builtin_Help_Description'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Version_Long", Test_Builtin_Version_Long'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Version_Description", Test_Builtin_Version_Description'Access));

      --  Exit code constants (FUNC-CONF-052)
      S.Add_Test (Caller.Create ("Test_Exit_Success", Test_Exit_Success'Access));
      S.Add_Test (Caller.Create ("Test_Exit_Failure", Test_Exit_Failure'Access));
      S.Add_Test (Caller.Create ("Test_Exit_Usage_Error", Test_Exit_Usage_Error'Access));
      S.Add_Test (Caller.Create ("Test_Exit_Internal", Test_Exit_Internal'Access));
      S.Add_Test (Caller.Create ("Test_Exit_Codes_Match_Canonical", Test_Exit_Codes_Match_Canonical'Access));

      return S;
   end Suite;

end Aclida_Defaults_Commands_Tests;
