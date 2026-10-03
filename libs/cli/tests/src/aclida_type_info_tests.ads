-------------------------------------------------------------------------------
--  Aclida_Type_Info_Tests - Typed-value introspection (Get_Type_Info)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Purpose: Get_Type_Info for every value kind and entity type (ADR-0033 §5).
--
--  Requirements Verification:
--    @relation(FUNC-HELP-007)

with AUnit.Test_Suites;

package Aclida_Type_Info_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Type_Info_Tests;
