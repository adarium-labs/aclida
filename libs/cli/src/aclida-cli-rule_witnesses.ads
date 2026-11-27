-------------------------------------------------------------------------------
--  Aclida.CLI.Rule_Witnesses - Typed rule evaluation with witnesses (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Rule_Witnesses
--
--  Purpose: Evaluates a typed rule and, in the same pass, collects the
--           arguments that its condition involves (lot 1b, D-i).  This is
--           the evaluator that the diagnostics use; it is private to the
--           command hierarchy, so the public Evaluate_With_Blocking keeps
--           its profile and simply discards the witnesses.
--
--  Requirements Coverage: FUNC-DIAG-007 (witnesses), FUNC-VAL-003
--  SPARK Status: SPARK_Mode Off (witness collection and message building)

with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Typed_Rules;

private package Aclida.CLI.Rule_Witnesses
  with SPARK_Mode => Off
is

   --  Evaluates R for Blocking, as Typed_Rules.Evaluate_With_Blocking does,
   --  with the condition explained into Witnesses: the involvements of its
   --  outcome (one pass; the condition is evaluated once).
   function Evaluate_With_Witnesses
     (R                 : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
      Is_Present        : not null Aclida.CLI.Validation.Condition_Interface.Argument_Present_Function;
      Blocking          : out Boolean;
      Get_Value         : Aclida.CLI.Validation.Condition_Interface.Argument_Value_Function := null;
      Conversion_Failed : Aclida.CLI.Validation.Condition_Interface.Argument_Conversion_Failed_Function := null;
      Witnesses         : in out Aclida.CLI.Validation.Condition_Interface.Involvement_List)
      return Aclida.CLI.Validation.Validation_Result;

end Aclida.CLI.Rule_Witnesses;
