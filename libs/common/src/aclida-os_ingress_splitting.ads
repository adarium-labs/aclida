-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.OS_Ingress_Bounds;

--  @summary
--  The split of a Windows command line into arguments with the GNAT 16
--  run-time grammar, in two passes of exact size (private, SPARK, lot utf8-u3w
--  W2).
--
--  @description
--  The program name (argv[0]) is consumed first, by Program_End: the first
--  space or tab outside a quoted zone ends it, and it is never returned. The
--  rest of the line is read by the automaton of Aclida.OS_Ingress_Automaton,
--  whose grammar is the one of rtinit.c of GNAT 16 (decision A-U3w-1), with no
--  wildcard expansion.
--
--  The reference is GNAT 16 with its default __gnat_do_argv_expansion = 1
--  (decision A-U3w-8): once the quotes are processed, an argument of at least
--  two units whose first and last units are both apostrophes (U+0027) loses
--  that one outer pair, wildcard or not (append_arg of rtinit.c); any other
--  apostrophe is literal. The wildcards * and ? are never expanded (decisions
--  A-U3w-2 and A-U3w-8), the only remaining difference with GNAT.
--
--  The two passes run the same automaton. Total_Units and Argument_Count
--  measure the units and the arguments; Split fills an exact-size Wide_String of
--  units and the start and length tables. The units are those the automaton
--  writes, back to back; the outer apostrophes of an argument are dropped by
--  its table entry (one unit later, two units shorter), so they stay in Units
--  outside every argument and Total_Units counts them.
--  The refined postconditions of the two counts, in the body, name the ghost
--  counts of the automaton, which the fill pass keeps in step with
--  Aclida.OS_Ingress_Progress: this is the equality of the two passes, so the
--  fill never writes out of the sizes the measure gave. Is_Bounded (Aclida.OS_Ingress_Bounds) says that every
--  argument lies in the units; Lemma_Bounded_At gives it at one argument.
--
--  The only precondition on a line is that it is one-based (First = 1): the
--  counts are bounded by the length of the line, which an array already bounds
--  by Natural'Last, so there is no constant limit on a command line. A caller
--  that builds the line itself, as the Windows ingress does from the
--  GetCommandLineW buffer, declares it as Wide_String (1 .. N), then
--  Units : Wide_String (1 .. Total_Units (Line)) and the two tables as
--  Natural_Array (1 .. Argument_Count (Line)): it has nothing more to
--  establish, and no guard to write.
--
--  The proof covers the automaton and its bounds: termination, equality of the
--  two passes, the bounds of each argument in the tables. The conformity of the
--  output to the grammar is established by the AUnit tests and, on Windows, by
--  the differential test of W4. The units are not decoded here: an unpaired
--  surrogate is kept as is.

private package Aclida.OS_Ingress_Splitting
  with SPARK_Mode, Always_Terminates
is
   --  The tables of the arguments of a line, one entry each.
   subtype Natural_Array is Aclida.OS_Ingress_Bounds.Natural_Array;

   --  The length of the program name (argv[0]): the index of the first
   --  separator outside a quoted zone, or the length of the line.
   function Program_End (Line : Wide_String) return Natural
   with Global => null, Pre => Line'First = 1, Post => Program_End'Result <= Line'Length;

   --  The number of units written for the arguments after the program name, the
   --  outer apostrophes of an argument included.
   function Total_Units (Line : Wide_String) return Natural
   with Global => null, Pre => Line'First = 1, Post => Total_Units'Result <= Line'Length;

   --  The number of arguments after the program name.
   function Argument_Count (Line : Wide_String) return Natural
   with Global => null, Pre => Line'First = 1, Post => Argument_Count'Result <= Line'Length;

   --  Splits Line into its arguments after the program name. Units receives
   --  the units of the arguments back to back. Argument K is the slice of
   --  Units starting after Starts (K) units, of Lengths (K) units. Each table
   --  has exactly one entry per argument, and Units exactly the units of all
   --  of them: the bounds are the measures of the first pass, which the fill of
   --  the second pass keeps.
   procedure Split
     (Line : Wide_String; Units : out Wide_String; Starts : out Natural_Array; Lengths : out Natural_Array)
   with
     Global => null,
     Pre    =>
       Line'First = 1
       and then Units'First = 1
       and then Units'Last = Total_Units (Line)
       and then Starts'First = 1
       and then Starts'Last = Argument_Count (Line)
       and then Lengths'First = 1
       and then Lengths'Last = Starts'Last,
     --@covers llr_8_parse.87
     Post   => Aclida.OS_Ingress_Bounds.Is_Bounded (Starts, Lengths, Units'Last);

end Aclida.OS_Ingress_Splitting;
