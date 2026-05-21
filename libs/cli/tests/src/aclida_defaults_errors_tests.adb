--------------------------------------------------------------------------------
--  Aclida_Defaults_Errors_Tests - Unit Tests for Error Defaults (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-020) Error message template constants
--    @relation(FUNC-CONF-021) Suggestion threshold constants
--    @relation(FUNC-CONF-061) Re-exported capacity constants
--    @relation(FUNC-CONF-003) Runtime override record

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.Defaults.Errors;
with String_Types; use String_Types;

package body Aclida_Defaults_Errors_Tests is

   use AUnit.Assertions;
   package DE renames Aclida.Defaults.Errors;

   ---------------------------------------------------------------------------
   --  Test Cases - Error Message Templates  @relation(FUNC-CONF-020)
   ---------------------------------------------------------------------------

   procedure Test_Msg_Unknown_Command (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DE.Msg_Unknown_Command) = "Unknown command: ",
         "Msg_Unknown_Command should be 'Unknown command: '");
   end Test_Msg_Unknown_Command;

   procedure Test_Msg_Unknown_Option (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DE.Msg_Unknown_Option) = "Unknown option: ", "Msg_Unknown_Option should be 'Unknown option: '");
   end Test_Msg_Unknown_Option;

   procedure Test_Msg_Missing_Required (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DE.Msg_Missing_Required) = "Missing required: ",
         "Msg_Missing_Required should be 'Missing required: '");
   end Test_Msg_Missing_Required;

   procedure Test_Msg_Invalid_Value (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DE.Msg_Invalid_Value) = "Invalid value: ", "Msg_Invalid_Value should be 'Invalid value: '");
   end Test_Msg_Invalid_Value;

   procedure Test_Msg_Relationship_Violation (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DE.Msg_Relationship_Violation) = "Relationship violation: ",
         "Msg_Relationship_Violation should be 'Relationship violation: '");
   end Test_Msg_Relationship_Violation;

   ---------------------------------------------------------------------------
   --  Test Cases - Suggestion Threshold Constants  @relation(FUNC-CONF-021)
   ---------------------------------------------------------------------------

   procedure Test_Default_Max_Levenshtein_Distance (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Levenshtein_Distance = 3, "Default_Max_Levenshtein_Distance should be 3");
   end Test_Default_Max_Levenshtein_Distance;

   procedure Test_Default_Max_Suggestions (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Suggestions = 3, "Default_Max_Suggestions should be 3");
   end Test_Default_Max_Suggestions;

   procedure Test_Default_Max_Error_Length (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Error_Length = 2048, "Default_Max_Error_Length should be 2048");
   end Test_Default_Max_Error_Length;

   procedure Test_Default_Max_Substitutions (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Substitutions = 8, "Default_Max_Substitutions should be 8");
   end Test_Default_Max_Substitutions;

   procedure Test_Default_Max_String_Length (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_String_Length = 256, "Default_Max_String_Length should be 256");
   end Test_Default_Max_String_Length;

   ---------------------------------------------------------------------------
   --  Test Cases - Re-exported Capacity Constants  @relation(FUNC-CONF-061)
   ---------------------------------------------------------------------------

   procedure Test_Default_Max_Chain_Validators (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Chain_Validators = 16, "Default_Max_Chain_Validators should be 16");
   end Test_Default_Max_Chain_Validators;

   procedure Test_Default_Max_Collected_Errors (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Collected_Errors = 32, "Default_Max_Collected_Errors should be 32");
   end Test_Default_Max_Collected_Errors;

   procedure Test_Default_Max_Metadata (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Metadata = 16, "Default_Max_Metadata should be 16");
   end Test_Default_Max_Metadata;

   procedure Test_Default_Max_Options_Context (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Options_Context = 64, "Default_Max_Options_Context should be 64");
   end Test_Default_Max_Options_Context;

   procedure Test_Default_Max_Hooks (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Hooks = 16, "Default_Max_Hooks should be 16");
   end Test_Default_Max_Hooks;

   procedure Test_Default_Max_Middleware (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Middleware = 16, "Default_Max_Middleware should be 16");
   end Test_Default_Max_Middleware;

   procedure Test_Default_Max_Handlers (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DE.Default_Max_Handlers = 256, "Default_Max_Handlers should be 256");
   end Test_Default_Max_Handlers;

   ---------------------------------------------------------------------------
   --  Test Cases - Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   procedure Test_Error_Defaults_Record_Construction (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
      --  Construct a custom record with overridden threshold values
      Custom : constant DE.Error_Defaults :=
        (Max_Levenshtein_Distance => 5,
         Max_Suggestions          => 10,
         Max_Error_Length         => 4096,
         Max_Substitutions        => 16,
         Max_String_Length        => 512);
   begin
      Assert (Custom.Max_Levenshtein_Distance = 5, "Custom Max_Levenshtein_Distance should be 5");
      Assert (Custom.Max_Suggestions = 10, "Custom Max_Suggestions should be 10");
      Assert (Custom.Max_Error_Length = 4096, "Custom Max_Error_Length should be 4096");
      Assert (Custom.Max_Substitutions = 16, "Custom Max_Substitutions should be 16");
      Assert (Custom.Max_String_Length = 512, "Custom Max_String_Length should be 512");
   end Test_Error_Defaults_Record_Construction;

   procedure Test_Default_Error_Config_Matches_Constants (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      --  Verify that Default_Error_Config fields match the package-level constants
      Assert
        (DE.Default_Error_Config.Max_Levenshtein_Distance = DE.Default_Max_Levenshtein_Distance,
         "Default_Error_Config.Max_Levenshtein_Distance should match constant");
      Assert
        (DE.Default_Error_Config.Max_Suggestions = DE.Default_Max_Suggestions,
         "Default_Error_Config.Max_Suggestions should match constant");
      Assert
        (DE.Default_Error_Config.Max_Error_Length = DE.Default_Max_Error_Length,
         "Default_Error_Config.Max_Error_Length should match constant");
      Assert
        (DE.Default_Error_Config.Max_Substitutions = DE.Default_Max_Substitutions,
         "Default_Error_Config.Max_Substitutions should match constant");
      Assert
        (DE.Default_Error_Config.Max_String_Length = DE.Default_Max_String_Length,
         "Default_Error_Config.Max_String_Length should match constant");
   end Test_Default_Error_Config_Matches_Constants;

   procedure Test_Error_Defaults_Custom_Values (T : in out Error_Defaults_Test) is
      pragma Unreferenced (T);
      --  Construct a record overriding only some values, keeping defaults for rest
      Custom : constant DE.Error_Defaults :=
        (Max_Levenshtein_Distance => 10,
         Max_Suggestions          => DE.Default_Max_Suggestions,
         Max_Error_Length         => DE.Default_Max_Error_Length,
         Max_Substitutions        => DE.Default_Max_Substitutions,
         Max_String_Length        => DE.Default_Max_String_Length);
   begin
      --  Verify custom override takes effect
      Assert (Custom.Max_Levenshtein_Distance = 10, "Custom Max_Levenshtein_Distance should be 10");
      --  Verify defaults are preserved where not overridden
      Assert (Custom.Max_Suggestions = 3, "Custom Max_Suggestions should retain default 3");
      Assert (Custom.Max_Error_Length = 2048, "Custom Max_Error_Length should retain default 2048");
   end Test_Error_Defaults_Custom_Values;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Error_Defaults_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Error message templates (FUNC-CONF-020)
      S.Add_Test (Caller.Create ("Test_Msg_Unknown_Command", Test_Msg_Unknown_Command'Access));
      S.Add_Test (Caller.Create ("Test_Msg_Unknown_Option", Test_Msg_Unknown_Option'Access));
      S.Add_Test (Caller.Create ("Test_Msg_Missing_Required", Test_Msg_Missing_Required'Access));
      S.Add_Test (Caller.Create ("Test_Msg_Invalid_Value", Test_Msg_Invalid_Value'Access));
      S.Add_Test (Caller.Create ("Test_Msg_Relationship_Violation", Test_Msg_Relationship_Violation'Access));

      --  Suggestion threshold constants (FUNC-CONF-021)
      S.Add_Test
        (Caller.Create ("Test_Default_Max_Levenshtein_Distance", Test_Default_Max_Levenshtein_Distance'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Suggestions", Test_Default_Max_Suggestions'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Error_Length", Test_Default_Max_Error_Length'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Substitutions", Test_Default_Max_Substitutions'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_String_Length", Test_Default_Max_String_Length'Access));

      --  Re-exported capacity constants (FUNC-CONF-061)
      S.Add_Test (Caller.Create ("Test_Default_Max_Chain_Validators", Test_Default_Max_Chain_Validators'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Collected_Errors", Test_Default_Max_Collected_Errors'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Metadata", Test_Default_Max_Metadata'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Options_Context", Test_Default_Max_Options_Context'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Hooks", Test_Default_Max_Hooks'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Middleware", Test_Default_Max_Middleware'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Handlers", Test_Default_Max_Handlers'Access));

      --  Runtime override record (FUNC-CONF-003)
      S.Add_Test
        (Caller.Create ("Test_Error_Defaults_Record_Construction", Test_Error_Defaults_Record_Construction'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Default_Error_Config_Matches_Constants", Test_Default_Error_Config_Matches_Constants'Access));
      S.Add_Test (Caller.Create ("Test_Error_Defaults_Custom_Values", Test_Error_Defaults_Custom_Values'Access));

      return S;
   end Suite;

end Aclida_Defaults_Errors_Tests;
