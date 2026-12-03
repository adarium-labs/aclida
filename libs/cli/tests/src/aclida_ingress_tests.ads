-------------------------------------------------------------------------------
--  Aclida_Ingress_Tests - the length check of the process ingress (A-U2-5)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  The decision Aclida.CLI.Ingress.Length_OK is a pure function of a length: the
--  boundary is tested with lengths only (MAX_INPUT_LENGTH and MAX_INPUT_LENGTH + 1,
--  and a small limit), never with a value of that size.

with AUnit.Test_Suites;

package Aclida_Ingress_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Ingress_Tests;
