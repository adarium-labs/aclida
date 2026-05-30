-------------------------------------------------------------------------------
--  Aclida_Env_Tests - AUnit Test Suite for Standalone Env Variable Features
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-ENV-001)
--    @relation(FUNC-ENV-002)
--    @relation(FUNC-ENV-005)
--    @relation(FUNC-ENV-008)
--    @relation(FUNC-ENV-013)
--    @relation(FUNC-CE-001)

--  @summary
--  TDD test suite for typed standalone environment variable entities and
--  enumeration alias registration (Phase 4a).
--
--  @description
--  Covers:
--    - FUNC-ENV-001: Factory handle round-trip for all constrained families.
--    - FUNC-ENV-002: Environment_Variable class membership and Get_Env_Name.
--    - FUNC-ENV-005: Arity-driven registration and mandatory-with-default Pre.
--    - FUNC-ENV-008: Error messages name the variable (deferred: no parse API).
--    - FUNC-ENV-013: Root_Command Add_Environment_Variable, count, and order.
--    - FUNC-CE-001: Alias registration, case-differing no-op, conflict Pre.
--
--  NOT covered here (Phase 4b):
--    FUNC-ENV-003/004/006/007/009/010/011/012 — binding flow, help, error
--    formatting, sensitive masking (require process-env harness or help-IR).

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Env_Tests is

   type Env_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  FUNC-ENV-001: Factory handle round-trip per constrained family
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-001)
   procedure Test_Integer_Env_Factory_Returns_Handle (T : in out Env_Test);

   --  @relation(FUNC-ENV-001)
   procedure Test_Float_Env_Factory_Returns_Handle (T : in out Env_Test);

   --  @relation(FUNC-ENV-001)
   procedure Test_Fixed_Point_Env_Factory_Returns_Handle (T : in out Env_Test);

   --  @relation(FUNC-ENV-001)
   procedure Test_Modular_Env_Factory_Returns_Handle (T : in out Env_Test);

   --  @relation(FUNC-ENV-001)
   procedure Test_Enumeration_Env_Factory_Returns_Handle (T : in out Env_Test);

   --  @relation(FUNC-ENV-001)
   procedure Test_String_Env_Factory_Returns_Handle (T : in out Env_Test);

   --  @relation(FUNC-ENV-001)
   procedure Test_Boolean_Value_Mode_Factory_Returns_Handle (T : in out Env_Test);

   --  @relation(FUNC-ENV-001)
   procedure Test_Boolean_Presence_Mode_Factory_Returns_Handle (T : in out Env_Test);

   ---------------------------------------------------------------------------
   --  FUNC-ENV-002: Class membership, Get_Env_Name, Is_Env_Explicit
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-002)
   procedure Test_Integer_Env_Var_Class_Membership (T : in out Env_Test);

   --  @relation(FUNC-ENV-002)
   procedure Test_String_Env_Var_Get_Env_Name (T : in out Env_Test);

   --  @relation(FUNC-ENV-002)
   procedure Test_Env_Var_Factory_Sets_Env_Explicit (T : in out Env_Test);

   ---------------------------------------------------------------------------
   --  FUNC-ENV-005: Arity-driven registration and precondition
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-005)
   procedure Test_Required_Single_Arity_Registration (T : in out Env_Test);

   --  @relation(FUNC-ENV-005)
   procedure Test_Optional_Single_Arity_Registration (T : in out Env_Test);

   --  @relation(FUNC-ENV-005)
   procedure Test_One_Or_More_Arity_Registration (T : in out Env_Test);

   --  @relation(FUNC-ENV-005)
   procedure Test_Zero_Or_More_Arity_Registration (T : in out Env_Test);

   --  @relation(FUNC-ENV-005)
   procedure Test_In_Range_Arity_Registration (T : in out Env_Test);

   --  @relation(FUNC-ENV-005)
   procedure Test_Mandatory_With_Default_Violates_Precondition (T : in out Env_Test);

   ---------------------------------------------------------------------------
   --  FUNC-ENV-008: Error messages name the variable
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-008)
   procedure Test_Parse_Error_Names_Variable (T : in out Env_Test);

   ---------------------------------------------------------------------------
   --  FUNC-ENV-013: Root_Command registration, count, and order
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-013)
   procedure Test_Add_Environment_Variable_Accepted (T : in out Env_Test);

   --  @relation(FUNC-ENV-013)
   procedure Test_Over_64_Entities_Registered_Without_Raise (T : in out Env_Test);

   --  @relation(FUNC-ENV-013)
   procedure Test_Entity_Registration_Order_Preserved (T : in out Env_Test);

   ---------------------------------------------------------------------------
   --  FUNC-CE-001: Enumeration alias registration
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CE-001)
   procedure Test_Alias_Registration_Accepted (T : in out Env_Test);

   --  @relation(FUNC-CE-001)
   procedure Test_Case_Differing_Alias_Same_Value_Is_No_Op (T : in out Env_Test);

   --  @relation(FUNC-CE-001)
   procedure Test_Alias_Conflict_Different_Value_Violates_Pre (T : in out Env_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Env_Tests;
