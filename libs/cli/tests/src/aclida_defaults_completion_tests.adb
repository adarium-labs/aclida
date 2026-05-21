--------------------------------------------------------------------------------
--  Aclida_Defaults_Completion_Tests - Unit Tests for Completion Defaults (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-030) Completion capacity constant

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.Defaults.Completion;

package body Aclida_Defaults_Completion_Tests is

   use AUnit.Assertions;
   package DC renames Aclida.Defaults.Completion;

   ---------------------------------------------------------------------------
   --  Test Cases - Completion Capacity Constants  @relation(FUNC-CONF-030)
   ---------------------------------------------------------------------------

   procedure Test_Default_Max_Completion_Items (T : in out Completion_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DC.Default_Max_Completion_Items = 256, "Default_Max_Completion_Items should be 256");
   end Test_Default_Max_Completion_Items;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Completion_Defaults_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Completion capacity constants (FUNC-CONF-030)
      S.Add_Test (Caller.Create ("Test_Default_Max_Completion_Items", Test_Default_Max_Completion_Items'Access));

      return S;
   end Suite;

end Aclida_Defaults_Completion_Tests;
