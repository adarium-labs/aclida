-------------------------------------------------------------------------------
--  Aclida_Argv_Ingress_Tests - argv ingress keeps the native octets (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Runs the injected Run (Root, Argv) with a constrained-string option and
--  argument: the text is the U+FFFD substitution of the argv octets (one
--  U+FFFD per maximal ill-formed subpart, Unicode table 3-8), the raw value is
--  the octets themselves (ADR-0045 section 4, U0 T4).

with AUnit.Test_Suites;

package Aclida_Argv_Ingress_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Argv_Ingress_Tests;
