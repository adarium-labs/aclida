-------------------------------------------------------------------------------
--  Aclida.OS_Ingress_Tests - Unit Tests for the private OS ingress seam
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.OS_Ingress (raw octets of the argument vector and of
--  the environment) and for Aclida.OS_Ingress_Decoding (the scalar-to-octet
--  boundaries of the well-formed text of a raw value).
--
--  @description
--  The boundaries are checked on the ill-formed cases the ingress must keep
--  apart (C3 28, E0 80 80, ED A0 80, truncated and four-octet subparts), each
--  against the octets of Aclida.UTF_8.Substitution.To_Well_Formed. The
--  environment is checked with absent, present-empty and non-UTF-8 values.

with AUnit.Test_Suites;

package Aclida.OS_Ingress_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.OS_Ingress_Tests;
