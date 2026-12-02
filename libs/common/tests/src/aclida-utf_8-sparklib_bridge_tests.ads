-------------------------------------------------------------------------------
--  Aclida.UTF_8.SPARKlib_Bridge_Tests - Test Suite of the private SPARKlib bridge
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite that elaborates the private SPARKlib bridge (ADR-0045 section 2).
--
--  @description
--  The bridge Aclida.UTF_8.SPARKlib_Bridge is private and no executable unit
--  names it yet, so its elaboration (the renaming of the vendored SPARKlib
--  package) is never run by the other suites. This child of Aclida.UTF_8 names
--  the bridge from its body, which the private-unit rules allow, and checks
--  that the renamed vendored predicate agrees with Aclida.UTF_8.Is_Well_Formed.

with AUnit.Test_Suites;

package Aclida.UTF_8.SPARKlib_Bridge_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.UTF_8.SPARKlib_Bridge_Tests;
