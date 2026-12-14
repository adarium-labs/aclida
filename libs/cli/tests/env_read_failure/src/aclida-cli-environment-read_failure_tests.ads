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
--  POSIX cannot fail an environment read, so these tests run on the test build of aclida_cli
--  (O-U3w-12, seam/aclida_cli_env_read_failure.gpr): its body of Aclida.CLI.Env_Read_Seam fails the
--  read of the names of Aclida.CLI.Env_Read_Failures, with the code of each name, and reads the OS for
--  any other name. Everything else is the production path of the readers and of the bindings. The
--  failing variables are also set in the real environment, so a value that leaked, or a read that
--  bypassed the seam, would show in the output.

with AUnit.Test_Suites;

package Aclida.CLI.Environment.Read_Failure_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.CLI.Environment.Read_Failure_Tests;
