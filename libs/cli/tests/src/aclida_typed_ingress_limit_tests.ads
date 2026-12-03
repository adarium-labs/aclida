-------------------------------------------------------------------------------
--  Aclida_Typed_Ingress_Limit_Tests - typed values above the ingress length limit (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  The overriding Add_Value_From_String of each typed kind (argument, option,
--  environment variable) passes Aclida.CLI.Ingress.Argv_Limit. These tests drive
--  the Limit-parameter overloads with a limit of a few octets, asserting the
--  exact rejection message, the boundary, and that a rejected value is not stored.

with AUnit.Test_Suites;

package Aclida_Typed_Ingress_Limit_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Typed_Ingress_Limit_Tests;
