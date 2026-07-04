-------------------------------------------------------------------------------
--  Aclida_Constrained_Enum_Description_Tests - Unit Tests for Enum Descriptions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Constrained_Enum_Description_Tests
--
--  Purpose: AUnit test suite for per-value description registration
--    (Set_Value_Description / Clear_Value_Description / Description_Of /
--    Reset_Descriptions) and the detailed allowed-values transport
--    (Get_Allowed_Values_Detailed) on typed enumeration entities (FUNC-CE-002).
--
--  Requirements Verification:
--    @relation(FUNC-CE-002)

with AUnit.Test_Suites;

package Aclida_Constrained_Enum_Description_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Constrained_Enum_Description_Tests;
