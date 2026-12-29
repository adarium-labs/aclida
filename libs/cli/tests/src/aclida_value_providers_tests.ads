-------------------------------------------------------------------------------
--  Aclida_Value_Providers_Tests - TDD Tests for Pluggable Value Providers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the pluggable Value_Provider interface and the
--  multi-value default accessors that feed the provider/default binding
--  pipeline (FUNC-SHELL-003 and FUNC-SHELL-002-C).
--
--  @description
--  Covers, against the public .ads contract only (no body inspection):
--    - Lookup_Result constructors and inspectors (Make_Found/Absent/Skipped/
--      Failed, Status, Is_*, Values, Is_Sensitive, Error).
--    - Command_Path operations (Empty_Path, Length, Segment, Append_Segment).
--    - Value_Vector operations (Empty_Values, Length, Element, Append).
--    - Register_Value_Provider registration ordering.
--    - Multi-value default accessors (Default_Count, Get_Default_Value) on
--      representative constrained types.
--    - Precedence / binding behaviour orchestrated by Run (EXPECTED-RED until
--      the Phase-6 binding phase is wired).
--
--  Requirements Verification:
--    @relation(FUNC-SHELL-003)   @relation(FUNC-SHELL-003-A)
--    @relation(FUNC-SHELL-003-B) @relation(FUNC-SHELL-003-C)
--    @relation(FUNC-SHELL-003-D) @relation(FUNC-SHELL-003-E)
--    @relation(FUNC-SHELL-003-F) @relation(FUNC-SHELL-002-C)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Value_Providers_Tests is

   type Value_Providers_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Lookup_Result Constructors & Inspectors (FUNC-SHELL-003-A/-D/-E)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-SHELL-003-A) @relation(FUNC-SHELL-003-E)
   procedure Test_Make_Found_Empty_Values (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A) @relation(FUNC-SHELL-003-E)
   procedure Test_Make_Found_Multi_Value (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-E)
   procedure Test_Make_Found_Sensitive_True (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-E)
   procedure Test_Make_Found_Sensitive_False (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Make_Absent_Status (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Make_Skipped_Status (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Inspectors_Mutually_Exclusive (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-D)
   procedure Test_Make_Failed_Error_Round_Trip (T : in out Value_Providers_Test);

   ---------------------------------------------------------------------------
   --  Command_Path (FUNC-SHELL-003-A)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Empty_Path_Length_Zero (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Append_Segment_Grows_Length (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Segment_Preserves_Order (T : in out Value_Providers_Test);

   ---------------------------------------------------------------------------
   --  Value_Vector (FUNC-SHELL-003-A)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Empty_Values_Length_Zero (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Append_Grows_Length (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Element_Preserves_Order (T : in out Value_Providers_Test);

   ---------------------------------------------------------------------------
   --  Register_Value_Provider Ordering (FUNC-SHELL-003-B)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-SHELL-003-B)
   procedure Test_Register_Three_Providers (T : in out Value_Providers_Test);

   --  Max_Value_Providers: the provider past the bound is refused, the count is unchanged.
   procedure Test_Value_Provider_Capacity (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-B)
   procedure Test_Stub_Provider_Name (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-A)
   procedure Test_Stub_Provider_Lookup_Found (T : in out Value_Providers_Test);

   ---------------------------------------------------------------------------
   --  Multi-Value Default Accessors (FUNC-SHELL-002-C / FUNC-SHELL-003)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-SHELL-002-C) @relation(FUNC-SHELL-003)
   procedure Test_String_Default_Count_And_Value (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-002-C) @relation(FUNC-SHELL-003)
   procedure Test_Integer_Default_Count_And_Value (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-002-C) @relation(FUNC-SHELL-003)
   procedure Test_Enumeration_Default_Count_And_Value (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-002-C) @relation(FUNC-SHELL-003)
   procedure Test_No_Default_Count_Zero (T : in out Value_Providers_Test);

   ---------------------------------------------------------------------------
   --  Precedence / Binding Behaviour
   --  EXPECTED-RED until the Phase-6 provider binding phase is wired.
   ---------------------------------------------------------------------------

   --  @relation(FUNC-SHELL-003-C)
   procedure Test_Provider_Value_When_Otherwise_Unset (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-C)
   procedure Test_Provider_Beats_Default (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-C)
   procedure Test_Skipped_And_Absent_Fall_Through (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-C)
   procedure Test_First_Found_Wins_No_Merge (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-D)
   procedure Test_Failed_Provider_Does_Not_Abort (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-C)
   procedure Test_CLI_Value_Beats_Provider (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-C)
   procedure Test_Environment_Value_Beats_Provider (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-F)
   procedure Test_Provider_Value_Conversion_Failure_Named (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-F)
   procedure Test_Provider_Value_Validator_Rejection_Named (T : in out Value_Providers_Test);

   --  @relation(FUNC-SHELL-003-F)
   procedure Test_Provider_Value_Validator_Acceptance (T : in out Value_Providers_Test);

   --  A-U5b-6.2: a provider value is an external input at the binding point.
   procedure Test_Provider_Utf8_Value_Kept_Exact (T : in out Value_Providers_Test);
   procedure Test_Provider_Name_UTF_8_Value (T : in out Value_Providers_Test);
   procedure Test_Provider_Oversized_Value_Rejected (T : in out Value_Providers_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Value_Providers_Tests;
