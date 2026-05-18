-------------------------------------------------------------------------------
--  Aclida_Validation_Callback_Arg_Ref_Tests - Validation Callback Contract
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Purpose: Verify FUNC-VCAR-001..007 — validation callbacks take
--           Argument_Access (captured handle) instead of String_Type name.
--
--  Requirements Verification:
--    @relation(FUNC-VCAR-001)
--    @relation(FUNC-VCAR-002)
--    @relation(FUNC-VCAR-003)
--    @relation(FUNC-VCAR-004)
--    @relation(FUNC-VCAR-005)
--    @relation(FUNC-VCAR-006)
--    @relation(FUNC-VCAR-007)

with AUnit.Test_Suites;

package Aclida_Validation_Callback_Arg_Ref_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Validation_Callback_Arg_Ref_Tests;
