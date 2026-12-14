-------------------------------------------------------------------------------
--  Aclida.OS_Ingress_Env_Tests - Tests of the environment mutated in process
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the environment values that a test sets in the process
--  (Ada.Environment_Variables, putenv) and then reads through Aclida.OS_Ingress.
--
--  @description
--  The body is selected per OS (src/posix/ or src/windows/, as the library
--  does for Aclida.OS_Ingress). The POSIX body holds the in-process cases; the
--  Windows body is empty, because the Windows seam reads the UTF-16 block of
--  GetEnvironmentStringsW, which these mutations do not change. The Windows
--  counterpart is the W4 harness (tools/ci/windows_w4/).

with AUnit.Test_Suites;

package Aclida.OS_Ingress_Env_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.OS_Ingress_Env_Tests;
