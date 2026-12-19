-------------------------------------------------------------------------------
--  Aclida.CLI.Context.Observation - The observed status of an execution context
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Context.Observation
  with SPARK_Mode => On
is

   function Observe (Ctx : Execution_Context) return Mach.Observed is
   begin
      return
        (Phase            => Run_Phase_Of (Get_Phase (Ctx)),
         Exit_Code        => Get_Exit_Code (Ctx),
         Should_Exit      => Should_Exit (Ctx),
         Writes           => Mach.Write_Count (Error_Write_Count (Ctx)),
         Message_Recorded => First_Failure_Text (Ctx.State.Failure)'Length > 0);
   end Observe;

end Aclida.CLI.Context.Observation;
