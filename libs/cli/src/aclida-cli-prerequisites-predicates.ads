-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites.Predicates - Custom predicate prerequisites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Prerequisites.Predicates
--
--  Purpose: Register a custom predicate prerequisite, and evaluate a
--  command's prerequisites when a predicate may be user code (ADR-0042).
--
--  Design Notes:
--    The two operations that need the full Execution_Context view or the
--    callback dispatch live here: Require_Predicate (registration) and
--    Evaluate_All (evaluation). The parent Aclida.CLI.Prerequisites does not
--    depend on Predicate_Handle.Callbacks, so the chain
--    Context -> Command -> Prerequisites stays acyclic (ADR-0042, layer 1).
--
--    Evaluate_All is a procedure, not a function: evaluating a custom
--    predicate calls user code, which may read and write User_Code.World.
--
--  External Effects: Evaluate_All calls the registered predicates (World).
--  Thread Safety:    Not thread-safe; intended for single-command execution.
--  SPARK Status:     Spec analysed; the body is SPARK_Mode Off (boundary
--                    B-CB-1, docs/proof/boundaries.md).

with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Predicate_Handle.Callbacks;
with Aclida.CLI.User_Code;

package Aclida.CLI.Prerequisites.Predicates
  with SPARK_Mode
is

   --  Off: the access value is turned into an opaque handle outside the proof
   --  and the record stores the handle (ADR-0042).
   function Require_Predicate
     (Predicate        : Aclida.CLI.Predicate_Handle.Callbacks.Predicate_Function;
      Predicate_Name   : String_Type := Empty_String;
      Message          : String_Type := Empty_String;
      Spark_Compatible : Boolean := False) return Prerequisite_Definition
   with SPARK_Mode => Off;

   --  Evaluate the prerequisites of Command_Definition in order, with
   --  short-circuit failure. The predicates are user code: the effect is
   --  declared on User_Code.World (boundary B-CB-1).
   procedure Evaluate_All
     (Command_Definition : Aclida.CLI.Command.Command;
      Context            : Aclida.CLI.Context.Execution_Context;
      Evaluation         : out Evaluation_Result)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

end Aclida.CLI.Prerequisites.Predicates;
