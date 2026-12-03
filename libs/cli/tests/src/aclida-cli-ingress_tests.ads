-------------------------------------------------------------------------------
--  Aclida.CLI.Ingress_Tests - the length check of the process ingress (A-U2-5)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  A child of Aclida.CLI, so that it reaches the private Aclida.CLI.Ingress and
--  Aclida.CLI.Ingress_Rejection (as Aclida.UTF_8_Storage_Tests reaches its
--  private package). Only lengths are used: no test allocates more than a few
--  octets.

with AUnit.Test_Suites;

package Aclida.CLI.Ingress_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.CLI.Ingress_Tests;
