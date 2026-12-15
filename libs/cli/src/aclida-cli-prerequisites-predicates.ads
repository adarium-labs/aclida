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
--    Evaluate_Predicate (evaluation). The parent Aclida.CLI.Prerequisites does not
--    depend on Predicate_Handle.Callbacks, so the chain
--    Context -> Command -> Prerequisites stays acyclic (ADR-0042, layer 1).
--
--    Evaluate_Predicate is a procedure, not a function: evaluating a custom
--    predicate calls user code, which may read and write User_Code.World. The
--    execution machine asks for one predicate at a time (E-pull, step 6).
--
--  External Effects: Evaluate_Predicate calls the registered predicate (World).
--  Thread Safety:    Not thread-safe; intended for single-command execution.
--  SPARK Status:     Spec analysed; the body is SPARK_Mode Off (boundary
--                    B-CB-1, docs/proof/boundaries.md).

with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Predicate_Handle.Callbacks;
with Aclida.CLI.User_Code;
with Aclida.UTF_8;

package Aclida.CLI.Prerequisites.Predicates
  with SPARK_Mode
is

   --  Off: the access value is turned into an opaque handle outside the proof
   --  and the record stores the handle (ADR-0042).
   function Require_Predicate
     (Predicate        : Aclida.CLI.Predicate_Handle.Callbacks.Predicate_Function;
      Predicate_Name   : Aclida.UTF_8.UTF_8_String := "";
      Message          : Aclida.UTF_8.UTF_8_String := "";
      Spark_Compatible : Boolean := False) return Prerequisite_Definition
   with SPARK_Mode => Off;

   --  A custom-predicate prerequisite that carries no predicate (No_Handle, ADR-0042): it fails, and no
   --  predicate is called. Only a record built this way reaches the failure path of an unregistered predicate.
   function Require_Unregistered_Predicate
     (Predicate_Name : Aclida.UTF_8.UTF_8_String := ""; Message : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition
   with
     SPARK_Mode => Off,
     Post       => Aclida.CLI.Predicate_Handle.Is_Null (Predicate_Of (Require_Unregistered_Predicate'Result));

   --  Evaluate the prerequisite at Index (declaration order) and nothing else.
   --  The predicate is user code: the effect is declared on User_Code.World
   --  (boundary B-CB-1). A failure is reported at Index (Failed_Index = Index);
   --  a raised predicate is reported as Callback_Raised. Under Bypass_All the
   --  prerequisite holds without a call.
   procedure Evaluate_Predicate
     (Command_Definition : Aclida.CLI.Command.Command;
      Context            : Aclida.CLI.Context.Execution_Context;
      Index              : Positive;
      Evaluation         : out Evaluation_Result)
   with
     Global => (In_Out => Aclida.CLI.User_Code.World),
     Pre    => Index <= Aclida.CLI.Command.Prerequisite_Count (Command_Definition);

end Aclida.CLI.Prerequisites.Predicates;
