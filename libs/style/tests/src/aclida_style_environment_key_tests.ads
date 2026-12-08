-------------------------------------------------------------------------------
--  Aclida.Style Environment Key Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Environment_Key_Tests
--
--  Purpose: AUnit suite for the length limit of the environment-value key of
--  the detection cache (O-U4-8, O-U4-9), with a small Limit through
--  Aclida.Style.Environment_Key_Test_Seam.

with AUnit.Test_Suites;

package Aclida_Style_Environment_Key_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Environment_Key_Tests;
