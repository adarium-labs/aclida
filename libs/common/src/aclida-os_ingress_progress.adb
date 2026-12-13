-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Progress
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   --------------
   -- Progress --
   --------------

   function Progress
     (Line       : Wide_String;
      Index      : Natural;
      S          : State_Type;
      Pos        : Natural;
      Arg        : Natural;
      Unit_Total : Natural;
      Arg_Total  : Natural) return Boolean
   is (Index <= Line'Length
       and then S.Pending <= Index
       and then Pos <= Unit_Total
       and then Units_From (Line, Index, S) = Unit_Total - Pos
       and then Arg <= Arg_Total
       and then Args_From (Line, Index, S) = Arg_Total - Arg
       and then (if S.Mode /= Separator then Arg > 0));

   -----------------
   -- Lemma_Start --
   -----------------

   procedure Lemma_Start (Line : Wide_String; Start : Natural; Unit_Total : Natural; Arg_Total : Natural) is null;

   ----------------
   -- Lemma_Step --
   ----------------

   procedure Lemma_Step
     (Line       : Wide_String;
      Index      : Natural;
      S          : State_Type;
      Pos        : Natural;
      Arg        : Natural;
      Unit_Total : Natural;
      Arg_Total  : Natural)
   is
      --  The totals and the counts are read by the contract only.
      pragma Unreferenced (Pos, Arg, Unit_Total, Arg_Total);
   begin
      Lemma_Units (Line, Index, S);
      Lemma_Args (Line, Index, S);
   end Lemma_Step;

   ------------------
   -- Lemma_Finish --
   ------------------

   procedure Lemma_Finish
     (Line : Wide_String; S : State_Type; Pos : Natural; Arg : Natural; Unit_Total : Natural; Arg_Total : Natural)
   is null;

end Aclida.OS_Ingress_Progress;
