-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The automaton of the Windows command-line splitter and the ghost counts of
--  what a run of it still has to write (private, SPARK, lot utf8-u3w W2).
--
--  @description
--  The grammar is the one of rtinit.c of GNAT 16 (skip_argument,
--  skip_quoted_string), measured on Windows (workflow/utf8-u3w/win-probe/
--  results.txt, decision A-U3w-1). The automaton has three modes (between
--  arguments, in an unquoted argument, in a quoted zone) and a count of the
--  backslashes read and not yet written. Space and tab separate outside a
--  zone; a quote outside a zone opens one; inside a zone a quote directly after
--  another quote closes it and reopens it, so the pair keeps nothing; a run of
--  N backslashes before a quote gives N / 2 backslashes and, when N is odd, a
--  literal quote; any other unit is literal, unpaired surrogates included
--  (decision O-U3w-2). Nothing is expanded (decision A-U3w-2); the outer
--  apostrophes of an argument are not the automaton's concern: they are
--  dropped from the finished argument by Aclida.OS_Ingress_Bounds.Trim_Argument
--  (decision A-U3w-8).
--
--  Reading a unit C in a state S writes Back_Units backslashes, then Tail_Units
--  (0 or 1) unit, and gives the state Next. Their definitions, and the one of
--  Units_From and Args_From (ghost: the units and the arguments still to
--  write from an index and a state), are in the body only. The loops of
--  Aclida.OS_Ingress_Splitting see the declarations and their contracts, and
--  reach one step of the ghost counts through Lemma_Units and Lemma_Args, so
--  that their proofs carry no definition. The counts are bounded by the units
--  of the line alone: there is no constant limit.

private package Aclida.OS_Ingress_Automaton
  with SPARK_Mode, Always_Terminates
is
   --  The ghost counts and lemmas below are proved and never compiled: the contracts that name them
   --  are the refined ones of the body of Aclida.OS_Ingress_Splitting.
   pragma Assertion_Policy (Ghost => Ignore);

   --  Between arguments, in an unquoted argument, or in a quoted zone.
   type Mode_Type is (Separator, Word, Quoted);

   type State_Type is record
      Mode    : Mode_Type;
      --  The backslashes read and not yet written.
      Pending : Natural;
   end record;

   --  The state between two arguments, at the start of the arguments.
   Between : constant State_Type := (Mode => Separator, Pending => 0);

   function Is_Separator (C : Wide_Character) return Boolean
   is (C = ' ' or else Wide_Character'Pos (C) = 9)
   with Global => null;

   --  Whether reading C opens an argument: a unit that is not a separator
   --  while between arguments.
   function Opens_Argument (S : State_Type; C : Wide_Character) return Natural
   is (if S.Mode = Separator and then not Is_Separator (C) then 1 else 0)
   with Global => null, Post => Opens_Argument'Result <= 1;

   --  Whether reading C closes an argument: a separator in an unquoted one.
   function Closes_Argument (S : State_Type; C : Wide_Character) return Boolean
   is (S.Mode = Word and then Is_Separator (C))
   with Global => null;

   --  The backslashes written by reading C: half of the pending ones before a
   --  quote, all of them before a separator or another unit, none before a
   --  backslash.
   function Back_Units (S : State_Type; C : Wide_Character) return Natural
   with Global => null, Pre => S.Pending < Natural'Last, Post => Back_Units'Result <= S.Pending;

   --  The unit written after the backslashes by reading C: a literal quote
   --  (odd pending backslashes), or C itself unless it ends an unquoted
   --  argument; none for a backslash.
   function Tail_Units (S : State_Type; C : Wide_Character) return Natural
   with Global => null, Pre => S.Pending < Natural'Last, Post => Tail_Units'Result <= 1;

   --  The state after reading C. The backslashes still pending are those that
   --  were not written, and one more for a backslash. An argument is open
   --  after it only if one was open before or C opened it.
   function Next (S : State_Type; C : Wide_Character) return State_Type
   with
     Global => null,
     Pre    => S.Pending < Natural'Last,
     Post   =>
       Next'Result.Pending <= S.Pending + 1 - (Back_Units (S, C) + Tail_Units (S, C))
       and then (if Next'Result.Mode /= Separator then S.Mode /= Separator or else Opens_Argument (S, C) = 1);

   --  The number of units written by reading C in state S.
   function Units_Of (S : State_Type; C : Wide_Character) return Natural
   with
     Global => null,
     Pre    => S.Pending < Natural'Last,
     Post   => Units_Of'Result = Back_Units (S, C) + Tail_Units (S, C);

   --  The units still to write from Index on, from state S. At the end of the
   --  line, the pending backslashes are written.
   function Units_From (Line : Wide_String; Index : Natural; S : State_Type) return Natural
   with
     Ghost,
     Global             => null,
     Pre                => Line'First = 1 and then Index <= Line'Length and then S.Pending <= Index,
     Post               =>
       Units_From'Result <= Line'Length - Index + S.Pending
       and then (if Index = Line'Length then Units_From'Result = S.Pending),
     Subprogram_Variant => (Decreases => Line'Length - Index);

   --  The arguments still to open from Index on, from state S.
   function Args_From (Line : Wide_String; Index : Natural; S : State_Type) return Natural
   with
     Ghost,
     Global             => null,
     Pre                => Line'First = 1 and then Index <= Line'Length and then S.Pending <= Index,
     Post               =>
       Args_From'Result <= Line'Length - Index and then (if Index = Line'Length then Args_From'Result = 0),
     Subprogram_Variant => (Decreases => Line'Length - Index);

   --  One step of Units_From: the unit at Index, then the rest of the line.
   procedure Lemma_Units (Line : Wide_String; Index : Natural; S : State_Type)
   with
     Ghost,
     Global => null,
     Pre    => Line'First = 1 and then Index < Line'Length and then S.Pending <= Index,
     Post   =>
       Units_From (Line, Index, S)
       = Units_Of (S, Line (Index + 1)) + Units_From (Line, Index + 1, Next (S, Line (Index + 1)));

   --  One step of Args_From: the unit at Index, then the rest of the line.
   procedure Lemma_Args (Line : Wide_String; Index : Natural; S : State_Type)
   with
     Ghost,
     Global => null,
     Pre    => Line'First = 1 and then Index < Line'Length and then S.Pending <= Index,
     Post   =>
       Args_From (Line, Index, S)
       = Opens_Argument (S, Line (Index + 1)) + Args_From (Line, Index + 1, Next (S, Line (Index + 1)));

end Aclida.OS_Ingress_Automaton;
