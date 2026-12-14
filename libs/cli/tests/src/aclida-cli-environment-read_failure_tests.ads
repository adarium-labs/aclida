-------------------------------------------------------------------------------
--  Aclida.CLI.Environment.Read_Failure_Tests - Unit Tests for the OS failure of an environment read
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Tests of the failure of an environment read (A-U3w-11): the lookup outcome, the public projection on
--  Unset, the rejection of the bindings, and the diagnostic "env-read-failed".
--
--  @description
--  POSIX cannot fail an environment read, so the failure is injected through the private seam
--  Aclida.CLI.Env_Read_Seam, on the production path of the readers and of the bindings. The variables
--  are real environment variables, so a leak of a value (sensitive or not) would show in the output.

with AUnit.Test_Suites;

package Aclida.CLI.Environment.Read_Failure_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.CLI.Environment.Read_Failure_Tests;
