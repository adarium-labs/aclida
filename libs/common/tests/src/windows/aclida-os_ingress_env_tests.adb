-------------------------------------------------------------------------------
--  Aclida.OS_Ingress_Env_Tests - Tests of the environment mutated in process (Windows body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Env_Tests is

   --  Empty on Windows: the in-process mutations of the POSIX body (Ada.Environment_Variables,
   --  putenv) do not reach the UTF-16 block the Windows seam reads. Their Windows counterpart
   --  is the W4 harness (tools/ci/windows_w4/).

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
   begin
      return AUnit.Test_Suites.New_Suite;
   end Suite;

end Aclida.OS_Ingress_Env_Tests;
