-------------------------------------------------------------------------------
--  Aclida_Lost_Reader_Tests - A sink whose reader closed the pipe (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  llr_39_nfr.8: a Device_Error while writing a standard stream is a lost
--  reader, not a program error. The test drives a real pipe: the process's
--  stdout is redirected to a write end whose read end is closed, so the next
--  write fails, and the original descriptor is restored afterwards.

with AUnit.Test_Suites;

package Aclida_Lost_Reader_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Lost_Reader_Tests;
