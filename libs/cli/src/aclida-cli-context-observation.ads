-------------------------------------------------------------------------------
--  Aclida.CLI.Context.Observation - The observed status of an execution context
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Context.Observation
--
--  Purpose: The status of an Execution_Context as the execution machine
--  observes it (Aclida.CLI.Execution_Machine.Observed): the phase, the exit
--  code, the should-exit flag, the error write count and whether a failure
--  message is recorded. A pure read of the context: no package state, no
--  text is built.
--
--  Design Notes:
--    The machine never reads the context. The driver (E-pull step 3) calls
--    Observe after user code and after its own writes, and hands the result
--    to the machine. Observe agrees with the context accessors (Get_Phase,
--    Get_Exit_Code, Should_Exit, Error_Write_Count, Has_Failure); the
--    postcondition states it, and the test mirror check
--    (tests/src/aclida_execution_mirror) compares the two after every
--    execution that runs through Execute_Command.
--
--    The machine's phase set is smaller than the context's. Run_Phase_Of maps
--    the phases the machine sequences; every other phase is Phase_Other.
--
--  External Effects: None.
--  Thread Safety:    Pure; no package state.
--  SPARK Status:     SPARK_Mode On. Global => null.

with Aclida.CLI.Execution_Machine;

package Aclida.CLI.Context.Observation
  with SPARK_Mode => On
is

   package Mach renames Aclida.CLI.Execution_Machine;

   use type Mach.Run_Phase;
   use type Mach.Write_Count;

   --  The machine's phase for a context phase. Phases not sequenced by the
   --  machine are Phase_Other. Every literal is listed, so a new context phase
   --  is a compile error until it is mapped.
   function Run_Phase_Of (Phase : Execution_Phase) return Mach.Run_Phase
   is (case Phase is
         when Phase_Prerequisites => Mach.Phase_Prerequisites,
         when Phase_Pre_Hooks     => Mach.Phase_Pre_Hooks,
         when Phase_Middleware    => Mach.Phase_Middleware,
         when Phase_Handler       => Mach.Phase_Handler,
         when Phase_Post_Hooks    => Mach.Phase_Post_Hooks,
         when Phase_Completed     => Mach.Phase_Completed,
         when Phase_Error         => Mach.Phase_Error,
         when Phase_Not_Started
            | Phase_Initialize
            | Phase_Pre_Parse
            | Phase_Post_Parse
            | Phase_Validation_Success
            | Phase_Validation_Failure
            | Phase_Command_Not_Found
            | Phase_Parse_Error
            | Phase_Finalize      => Mach.Phase_Other);

   --  The observed status of Ctx. Message_Recorded is the non-empty recorded
   --  failure text (Has_Failure is the phase Error, or this flag). Writes is
   --  the error write count, in the machine's modulus (the same as the context's).
   function Observe (Ctx : Execution_Context) return Mach.Observed
   with
     Global => null,
     Post   =>
       Observe'Result.Phase = Run_Phase_Of (Get_Phase (Ctx))
       and then Observe'Result.Exit_Code = Get_Exit_Code (Ctx)
       and then Observe'Result.Should_Exit = Should_Exit (Ctx)
       and then Observe'Result.Writes = Mach.Write_Count (Error_Write_Count (Ctx))
       and then Observe'Result.Message_Recorded = (First_Failure_Text (Ctx.State.Failure)'Length > 0)
       and then Mach.Has_Failure (Observe'Result) = Has_Failure (Ctx);

end Aclida.CLI.Context.Observation;
