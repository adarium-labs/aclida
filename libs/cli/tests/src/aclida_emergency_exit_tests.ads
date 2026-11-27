-------------------------------------------------------------------------------
--  Aclida_Emergency_Exit_Tests - The exceptional exit of a run (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  llr_7_exit_codes.17 and llr_7_exit_codes.20: a defect that leaves Run_Core
--  is reported first, the On_Finalize hooks run once, the translator records
--  not yet written are drained, and the original exception leaves the run
--  whatever fails in those steps. A probe argument makes the diagnostic
--  completion of the run raise on demand (Is_Sensitive is consulted for every
--  diagnostic), which is a public path: the framework's own consultation.

with AUnit.Test_Suites;

package Aclida_Emergency_Exit_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Emergency_Exit_Tests;
