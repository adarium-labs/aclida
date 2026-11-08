-------------------------------------------------------------------------------
--  Aclida_Execution_Mirror - Mirror check of the observed execution status (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Execution_Mirror
--
--  Purpose: Test-only. Execute_Checked runs Aclida.CLI.Execution.Execute_Command
--           and then checks that the observed status of the context
--           (Aclida.CLI.Context.Observation.Observe) agrees with the context
--           accessors. Every existing test that runs a command through
--           Execute_Command calls it instead, so each run is mirror-checked
--           (workflow/epull/plan.md, step 2).
--
--  Design Notes:
--    The check is an assertion, not a copy of Observe: the phase is compared
--    with a case over Get_Phase written out here, and the other fields with
--    their accessors. A mismatch fails the test that made the run.
--
--  Requirements Coverage: support package (no requirement of its own).
--
--  External Effects: None.
--  Thread Safety:    Not thread-safe.
--  SPARK Status:     Not Applicable (test code).

with Aclida.CLI.Context;
with Aclida.CLI.Execution;

package Aclida_Execution_Mirror is

   --  Assert that Observe (Context) agrees with the context accessors.
   procedure Assert_Mirror (Context : Aclida.CLI.Context.Execution_Context);

   --  Execute_Command, then Assert_Mirror on the context.
   procedure Execute_Checked
     (Engine  : Aclida.CLI.Execution.Execution_Engine;
      Context : in out Aclida.CLI.Context.Execution_Context;
      Result  : out Aclida.CLI.Execution.Execution_Result);

   --  Execute_Command (function form), then Assert_Mirror on the context.
   function Execute_Checked
     (Engine : Aclida.CLI.Execution.Execution_Engine; Context : in out Aclida.CLI.Context.Execution_Context)
      return Aclida.CLI.Execution.Execution_Result;

end Aclida_Execution_Mirror;
