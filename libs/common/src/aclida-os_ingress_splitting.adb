-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.OS_Ingress_Automaton;
with Aclida.OS_Ingress_Progress;
with Aclida.OS_Ingress_Writer;

package body Aclida.OS_Ingress_Splitting
  with SPARK_Mode
is
   --  The loops keep their invariants, call the ghost lemmas and the refined
   --  postconditions of the two counts name the ghost counts; all of it is
   --  proved and none of it is evaluated. An invariant that calls Units_From or
   --  Args_From walks the rest of the line, so an evaluated one would make each
   --  pass quadratic; the lemma calls would do the same. The postconditions of
   --  the specification are enabled.
   pragma
     Assertion_Policy
       (Ghost => Ignore, Refined_Post => Ignore, Assert => Ignore, Loop_Invariant => Ignore, Loop_Variant => Ignore);

   use Aclida.OS_Ingress_Automaton;
   use Aclida.OS_Ingress_Bounds;
   use Aclida.OS_Ingress_Progress;
   use Aclida.OS_Ingress_Writer;

   -----------------
   -- Program_End --
   -----------------

   function Program_End (Line : Wide_String) return Natural is
      S     : State_Type := (Mode => Word, Pending => 0);
      Index : Natural := 0;
   begin
      while Index < Line'Length and then not Closes_Argument (S, Line (Index + 1)) loop
         pragma Loop_Invariant (Index <= Line'Length);
         pragma Loop_Invariant (S.Pending <= Index);
         pragma Loop_Variant (Increases => Index);
         S := Next (S, Line (Index + 1));
         Index := Index + 1;
      end loop;
      return Index;
   end Program_End;

   -----------------
   -- Total_Units --
   -----------------

   function Total_Units (Line : Wide_String) return Natural
   with Refined_Post => Total_Units'Result = Units_From (Line, Program_End (Line), Between)
   is
      Start : constant Natural := Program_End (Line);
      S     : State_Type := Between;
      Index : Natural := Start;
      Total : Natural := 0;
   begin
      while Index < Line'Length loop
         pragma Loop_Invariant (Index <= Line'Length);
         pragma Loop_Invariant (S.Pending <= Index);
         pragma Loop_Invariant (Total <= Index - S.Pending);
         pragma Loop_Invariant (Total <= Units_From (Line, Start, Between));
         pragma Loop_Invariant (Units_From (Line, Index, S) = Units_From (Line, Start, Between) - Total);
         pragma Loop_Variant (Increases => Index);
         Lemma_Units (Line, Index, S);
         Total := Total + Units_Of (S, Line (Index + 1));
         S := Next (S, Line (Index + 1));
         Index := Index + 1;
      end loop;
      return Total + S.Pending;
   end Total_Units;

   --------------------
   -- Argument_Count --
   --------------------

   function Argument_Count (Line : Wide_String) return Natural
   with Refined_Post => Argument_Count'Result = Args_From (Line, Program_End (Line), Between)
   is
      Start : constant Natural := Program_End (Line);
      S     : State_Type := Between;
      Index : Natural := Start;
      Count : Natural := 0;
   begin
      while Index < Line'Length loop
         pragma Loop_Invariant (Index <= Line'Length);
         pragma Loop_Invariant (S.Pending <= Index);
         pragma Loop_Invariant (Count <= Index - Start);
         pragma Loop_Invariant (Count <= Args_From (Line, Start, Between));
         pragma Loop_Invariant (Args_From (Line, Index, S) = Args_From (Line, Start, Between) - Count);
         pragma Loop_Variant (Increases => Index);
         Lemma_Args (Line, Index, S);
         Count := Count + Opens_Argument (S, Line (Index + 1));
         S := Next (S, Line (Index + 1));
         Index := Index + 1;
      end loop;
      return Count;
   end Argument_Count;

   -----------
   -- Split --
   -----------

   procedure Split
     (Line : Wide_String; Units : out Wide_String; Starts : out Natural_Array; Lengths : out Natural_Array)
   is
      Start      : constant Natural := Program_End (Line);
      Unit_Total : constant Natural := Units'Last;
      Arg_Total  : constant Natural := Starts'Last;
      S          : State_Type := Between;
      Pos        : Natural := 0;
      Arg        : Natural := 0;
      Index      : Natural := Start;
   begin
      Units := [others => Wide_Character'First];
      Starts := [others => 0];
      Lengths := [others => 0];
      Lemma_Start (Line, Start, Unit_Total, Arg_Total);
      Lemma_Empty (Starts, Lengths, 0);
      while Index < Line'Length loop
         pragma Loop_Invariant (Progress (Line, Index, S, Pos, Arg, Unit_Total, Arg_Total));
         pragma Loop_Invariant (Fits (Starts, Lengths, Arg) and then Within (Starts, Lengths, Arg, Pos));
         pragma Loop_Variant (Increases => Index);
         Lemma_Step (Line, Index, S, Pos, Arg, Unit_Total, Arg_Total);
         declare
            C          : constant Wide_Character := Line (Index + 1);
            Pos_Before : constant Natural := Pos
            with Ghost;
         begin
            if Opens_Argument (S, C) = 1 then
               Open_Argument (Starts, Lengths, Arg, Pos);
               Arg := Arg + 1;
            end if;
            Put_Run (Units, Unit_Total, Pos, Back_Units (S, C), '\');
            Put_Run (Units, Unit_Total, Pos, Tail_Units (S, C), C);
            Lemma_Grow (Starts, Lengths, Arg, Pos_Before, Pos);
            if Closes_Argument (S, C) then
               Close_Argument (Starts, Lengths, Arg, Pos);
               Trim_Argument (Units, Starts, Lengths, Arg, Pos);
            end if;
            S := Next (S, C);
         end;
         Index := Index + 1;
      end loop;

      --  The end of the line: the pending backslashes, then the close of the
      --  argument still open.
      Lemma_Finish (Line, S, Pos, Arg, Unit_Total, Arg_Total);
      declare
         Pos_Before : constant Natural := Pos
         with Ghost;
      begin
         Put_Run (Units, Unit_Total, Pos, S.Pending, '\');
         Lemma_Grow (Starts, Lengths, Arg, Pos_Before, Pos);
         if S.Mode /= Separator then
            Close_Argument (Starts, Lengths, Arg, Pos);
            Trim_Argument (Units, Starts, Lengths, Arg, Pos);
         end if;
         pragma Assert (Pos <= Unit_Total);
         Lemma_Grow (Starts, Lengths, Arg, Pos, Unit_Total);
      end;
      Lemma_All (Starts, Lengths, Arg, Unit_Total);
   end Split;

end Aclida.OS_Ingress_Splitting;
