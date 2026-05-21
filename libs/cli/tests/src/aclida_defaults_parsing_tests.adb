--------------------------------------------------------------------------------
--  Aclida_Defaults_Parsing_Tests - Unit Tests for Parsing Defaults (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-040) Parsing capacity constants

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.Defaults.Parsing;

package body Aclida_Defaults_Parsing_Tests is

   use AUnit.Assertions;
   package DP renames Aclida.Defaults.Parsing;

   ---------------------------------------------------------------------------
   --  Test Cases - Parsing Capacity Constants  @relation(FUNC-CONF-040)
   ---------------------------------------------------------------------------

   procedure Test_Default_Max_Tokens (T : in out Parsing_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DP.Default_Max_Tokens = 1000, "Default_Max_Tokens should be 1000");
   end Test_Default_Max_Tokens;

   procedure Test_Default_Max_Option_Defs (T : in out Parsing_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DP.Default_Max_Option_Defs = 100, "Default_Max_Option_Defs should be 100");
   end Test_Default_Max_Option_Defs;

   procedure Test_Default_Max_Options (T : in out Parsing_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DP.Default_Max_Options = 100, "Default_Max_Options should be 100");
   end Test_Default_Max_Options;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Parsing_Defaults_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Parsing capacity constants (FUNC-CONF-040)
      S.Add_Test (Caller.Create ("Test_Default_Max_Tokens", Test_Default_Max_Tokens'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Option_Defs", Test_Default_Max_Option_Defs'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Options", Test_Default_Max_Options'Access));

      return S;
   end Suite;

end Aclida_Defaults_Parsing_Tests;
