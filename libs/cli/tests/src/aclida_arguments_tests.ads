-------------------------------------------------------------------------------
--  Aclida.CLI.Arguments Test Suite
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-016) @relation(FUNC-VAL-007)

with AUnit;
with AUnit.Test_Suites;

package Aclida_Arguments_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Arguments_Tests;
