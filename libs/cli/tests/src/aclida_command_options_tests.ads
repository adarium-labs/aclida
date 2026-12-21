-------------------------------------------------------------------------------
--  Aclida_Command_Options_Tests - Unit Tests for Extended Options
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive test suite for the Aclida.CLI.Command.Options package.
--
--  @description
--  This package provides unit tests covering all extended option functionality:
--    - Option aliases (short and long forms)
--    - Special flags (standard, negatable, version, help)
--    - Multiple values support
--    - Global flag propagation
--    - Hidden options
--    - Option matching and resolution
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-008) @relation(FUNC-PARSE-009)
--    @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-011)
--    @relation(FUNC-PARSE-012) @relation(FUNC-PARSE-013)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Command_Options_Tests is

   --  Test fixture for command options tests
   type Options_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Creation
   ---------------------------------------------------------------------------

   --  Test creating standard flag
   procedure Test_Make_Flag (T : in out Options_Test);

   --  Test creating negatable flag
   procedure Test_Make_Negatable_Flag (T : in out Options_Test);

   --  Test negatable flag default value  @relation(FUNC-PARSE-010)
   procedure Test_Negatable_Flag_Default_Value (T : in out Options_Test);

   --  Test non-negatable flag  @relation(FUNC-PARSE-010)
   procedure Test_Non_Negatable_Flag (T : in out Options_Test);

   --  Test creating version flag
   procedure Test_Make_Version_Flag (T : in out Options_Test);

   --  Test creating help flag
   procedure Test_Make_Help_Flag (T : in out Options_Test);

   --  Test creating single-value option
   procedure Test_Make_Option (T : in out Options_Test);

   --  Test creating long-only option
   procedure Test_Make_Long_Option (T : in out Options_Test);

   --  Test creating multi-value option
   procedure Test_Make_Multi_Option (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Short-Only Options and Flags
   ---------------------------------------------------------------------------

   --  Extended_Options_Equal compares long names, then short names when both are short-only
   procedure Test_Extended_Options_Equal_Long (T : in out Options_Test);

   --  Is_Recorded accepts exactly the well-formed counted entries (ADR-0043 D2, D13)
   procedure Test_Is_Recorded_Entries (T : in out Options_Test);

   --  Consistent_Occurrence accepts exactly the constructible occurrence inputs (ADR-0043 D14)
   procedure Test_Consistent_Occurrence_Table (T : in out Options_Test);

   --  Classify_Occurrence and Make_Occurrence build entries that Is_Recorded accepts
   procedure Test_Make_Occurrence_Classified (T : in out Options_Test);

   --  Test creating short-only flag (no long name)
   procedure Test_Make_Short_Only_Flag (T : in out Options_Test);

   --  Test creating short-only option (no long name)
   procedure Test_Make_Short_Only_Option (T : in out Options_Test);

   --  Test creating short-only multi-value option
   procedure Test_Make_Short_Only_Multi_Option (T : in out Options_Test);

   --  Test that short-only flag does not match any long name
   procedure Test_Short_Only_No_Long_Match (T : in out Options_Test);

   --  Test that two short-only options are distinguished by short name
   procedure Test_Short_Only_Equality (T : in out Options_Test);

   --  Test find by name with short-only options
   procedure Test_Find_Short_Only_By_Name (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Option Aliases
   ---------------------------------------------------------------------------

   --  Test adding long aliases
   procedure Test_Add_Long_Alias (T : in out Options_Test);

   --  Test adding short aliases
   procedure Test_Add_Short_Alias (T : in out Options_Test);

   --  Test matching with long aliases
   procedure Test_Matches_Long_Alias (T : in out Options_Test);

   --  Test matching with short aliases
   procedure Test_Matches_Short_Alias (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Name Matching
   ---------------------------------------------------------------------------

   --  Test short name matching
   procedure Test_Matches_Short (T : in out Options_Test);

   --  Test long name matching (case-insensitive)
   procedure Test_Matches_Long_Case_Insensitive (T : in out Options_Test);

   --  Test negated form matching
   procedure Test_Matches_Negated (T : in out Options_Test);
   procedure Test_Matches_Negated_Exact_Values (T : in out Options_Test);

   --  Test match-any functionality
   procedure Test_Matches_Any (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Flag Values
   ---------------------------------------------------------------------------

   --  Test standard flag value
   procedure Test_Standard_Flag_Value (T : in out Options_Test);

   --  Test negatable flag default value
   procedure Test_Negatable_Flag_Default (T : in out Options_Test);

   --  Test negatable flag when set
   procedure Test_Negatable_Flag_Set (T : in out Options_Test);

   --  Test negatable flag when negated
   procedure Test_Negatable_Flag_Negated (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Option Values
   ---------------------------------------------------------------------------

   --  Test single option value
   procedure Test_Single_Option_Value (T : in out Options_Test);

   --  Test option default value
   procedure Test_Option_Default_Value (T : in out Options_Test);

   --  Test multiple option values
   procedure Test_Multiple_Option_Values (T : in out Options_Test);

   --  Test clear state
   procedure Test_Clear_State (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Option Properties
   ---------------------------------------------------------------------------

   --  Test option visibility
   procedure Test_Option_Visibility (T : in out Options_Test);

   --  Test option scope (local/global) @relation(FUNC-PARSE-013)
   procedure Test_Option_Scope (T : in out Options_Test);

   --  Test deprecated options
   procedure Test_Deprecated_Option (T : in out Options_Test);
   procedure Test_Deprecated_Option_Message (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Option Collection
   ---------------------------------------------------------------------------

   --  Test find by short name
   procedure Test_Find_By_Short (T : in out Options_Test);

   --  Test find by long name
   procedure Test_Find_By_Long (T : in out Options_Test);

   --  Test find by any name
   procedure Test_Find_By_Name (T : in out Options_Test);

   --  Test get global options @relation(FUNC-PARSE-013)
   procedure Test_Get_Global_Options (T : in out Options_Test);

   --  Test get visible options
   procedure Test_Get_Visible_Options (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Hierarchical Access
   ---------------------------------------------------------------------------

   --  Test local option lookup
   procedure Test_Get_Local_Option (T : in out Options_Test);

   --  Test option chain retrieval
   procedure Test_Get_Option_Chain (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Conversion
   ---------------------------------------------------------------------------

   --  Test conversion to basic Option_Def
   procedure Test_To_Basic_Option (T : in out Options_Test);

   --  Test conversion of option vector
   procedure Test_To_Basic_Options (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Global and Persistent Flags (FUNC-PARSE-013)
   ---------------------------------------------------------------------------

   --  Test creating a flag with global scope @relation(FUNC-PARSE-013)
   procedure Test_Make_Global_Flag (T : in out Options_Test);

   --  Test creating a flag with default (local) scope @relation(FUNC-PARSE-013)
   procedure Test_Make_Local_Flag (T : in out Options_Test);

   --  Test filtering global options from mixed collection @relation(FUNC-PARSE-013)
   procedure Test_Get_Global_Options_Mixed (T : in out Options_Test);

   --  Test creating an option with global scope @relation(FUNC-PARSE-013)
   procedure Test_Make_Global_Option (T : in out Options_Test);

   --  Test global flag propagation via hierarchical access @relation(FUNC-PARSE-013)
   procedure Test_Global_Flag_Propagation (T : in out Options_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for command options tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Command_Options_Tests;
