-------------------------------------------------------------------------------
--  Aclida.CLI.Execution.Test_Seam - Builder of execution results for the tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Execution.Test_Seam
--
--  Purpose:
--    Internal seam (same convention as Aclida.CLI.Help.Test_Seam): it builds an
--    Execution_Result of a given status for the AUnit suite. Execution_Result
--    is private (ADR-0045 U5e, A-U5e-7.1), so a test cannot aggregate one; a
--    real run reaches only the statuses it provokes.
--
--  Design Notes:
--    It is a child of Aclida.CLI.Execution, so its body sees the full type. It
--    is compiled by the TEST project, not shipped in the library.
--
--  External Effects: None
--  Thread Safety: Not applicable (test seam)
--  SPARK Status: Not applicable (test seam, SPARK_Mode => Off)

with Aclida.UTF_8;

package Aclida.CLI.Execution.Test_Seam
  with SPARK_Mode => Off
is

   --  The result of Status. Exit_Code is the code of the statuses that carry
   --  one (Has_Exit_Code), ignored by the others; Message is the error message
   --  of every status except Exec_Success.
   function Make_Result
     (Status : Execution_Status; Exit_Code : Integer; Message : Aclida.UTF_8.UTF_8_String) return Execution_Result;

end Aclida.CLI.Execution.Test_Seam;
