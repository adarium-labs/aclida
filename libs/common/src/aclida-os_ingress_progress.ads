-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.OS_Ingress_Automaton;

--  @summary
--  The ghost invariant of the fill pass of the command-line splitter (private,
--  SPARK, lot utf8-u3w W2).
--
--  @description
--  Progress says that the fill pass, at Index in the line, in state S, having
--  written Pos units and opened Arg arguments, has exactly the rest of the
--  Unit_Total units and of the Arg_Total arguments of the measure still to
--  write and to open. Its definition is in the body only: the loop of
--  Aclida.OS_Ingress_Splitting carries this one atom and reaches its parts
--  through Lemma_Step and Lemma_Finish (the same structure as
--  Aclida.UTF_16_Walk.Model).

private package Aclida.OS_Ingress_Progress
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   use Aclida.OS_Ingress_Automaton;

   --  The fill pass is where the measure says it is.
   function Progress
     (Line       : Wide_String;
      Index      : Natural;
      S          : State_Type;
      Pos        : Natural;
      Arg        : Natural;
      Unit_Total : Natural;
      Arg_Total  : Natural) return Boolean
   with Ghost, Global => null, Pre => Line'First = 1;

   --  The fill pass starts where the measure starts.
   procedure Lemma_Start (Line : Wide_String; Start : Natural; Unit_Total : Natural; Arg_Total : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Line'First = 1
       and then Start <= Line'Length
       and then Unit_Total = Units_From (Line, Start, Between)
       and then Arg_Total = Args_From (Line, Start, Between),
     Post   => Progress (Line, Start, Between, 0, 0, Unit_Total, Arg_Total);

   --  One step of the fill pass: what it writes and opens fits in the rest, and
   --  the pass is where the measure says it is after it.
   procedure Lemma_Step
     (Line       : Wide_String;
      Index      : Natural;
      S          : State_Type;
      Pos        : Natural;
      Arg        : Natural;
      Unit_Total : Natural;
      Arg_Total  : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Line'First = 1 and then Index < Line'Length and then Progress (Line, Index, S, Pos, Arg, Unit_Total, Arg_Total),
     Post   =>
       S.Pending < Natural'Last
       and then Units_Of (S, Line (Index + 1)) <= Unit_Total - Pos
       and then Opens_Argument (S, Line (Index + 1)) <= Arg_Total - Arg
       and then (if Closes_Argument (S, Line (Index + 1)) then Arg > 0)
       and then Progress
                  (Line,
                   Index + 1,
                   Next (S, Line (Index + 1)),
                   Pos + Units_Of (S, Line (Index + 1)),
                   Arg + Opens_Argument (S, Line (Index + 1)),
                   Unit_Total,
                   Arg_Total);

   --  The end of the line: the pending backslashes fit in the rest, every
   --  argument is open, and one is open if the mode says so.
   procedure Lemma_Finish
     (Line : Wide_String; S : State_Type; Pos : Natural; Arg : Natural; Unit_Total : Natural; Arg_Total : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Line'First = 1 and then Progress (Line, Line'Length, S, Pos, Arg, Unit_Total, Arg_Total),
     Post   =>
       Pos <= Unit_Total
       and then S.Pending <= Unit_Total - Pos
       and then Arg = Arg_Total
       and then (if S.Mode /= Separator then Arg > 0);

end Aclida.OS_Ingress_Progress;
