-------------------------------------------------------------------------------
--  Test_Category_Descriptions - Tests for FUNC-HELP-012 Category Descriptions @relation(FUNC-HELP-012)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HELP-012)

--  @summary
--  TDD test suite for category descriptions in help output.
--
--  @description
--  This package provides unit tests covering:
--    - Category with no description (backward compatibility)
--    - Category with short description on same line as header
--    - Category with long description on next line, indented
--    - Category with multi-line description (contains LF)
--    - Option category descriptions (independent from command categories)
--    - Get_Command_Category_Description returns Empty_String when not set
--    - Set_Category convenience API with Description parameter

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Test_Category_Descriptions is

   --  Test fixture for category description tests
   type Category_Description_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Backward Compatibility
   ---------------------------------------------------------------------------

   --  Test that a category with no description renders exactly as before
   procedure Test_No_Description_Backward_Compat (T : in out Category_Description_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Short Description
   ---------------------------------------------------------------------------

   --  Test that a short description appears on the same line as the header
   procedure Test_Short_Description_Same_Line (T : in out Category_Description_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Long Description
   ---------------------------------------------------------------------------

   --  Test that a long description (>120 chars combined) appears on next line
   procedure Test_Long_Description_Next_Line (T : in out Category_Description_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Multi-Line Description
   ---------------------------------------------------------------------------

   --  Test that a description containing LF renders on next line(s) indented
   procedure Test_Multiline_Description (T : in out Category_Description_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Option Category Description
   ---------------------------------------------------------------------------

   --  Test that option category descriptions work independently
   procedure Test_Option_Category_Description (T : in out Category_Description_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Get Returns Empty_String When Not Set
   ---------------------------------------------------------------------------

   --  Test that Get_Command_Category_Description returns Empty_String
   --  for a category that has no description set
   procedure Test_Get_Returns_Empty_When_Not_Set (T : in out Category_Description_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Set_Category Convenience API
   ---------------------------------------------------------------------------

   --  Test that Set_Category with Description parameter stores the description
   procedure Test_Set_Category_Convenience (T : in out Category_Description_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for category description tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Test_Category_Descriptions;
