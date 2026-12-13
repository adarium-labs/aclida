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
--  The preconditions on a line are that it is one-based (First = 1) and that it
--  holds no U+0000: the line of the Windows ingress is the buffer of
--  GetCommandLineW up to its terminating NUL, and rtinit.c stops at the first
--  NUL (while (*ci ...)), so a NUL in the middle would be neither a unit nor
--  the end that GNAT sees. The ingress copies the buffer up to that terminator,
--  so it establishes the second condition by construction, with no guard here.
--  The counts are bounded by the length of the line, which an array already
--  bounds by Natural'Last, so there is no constant limit on a command line. A
--  caller that builds the line itself declares it as Wide_String (1 .. N), then
--  Units : Wide_String (1 .. Total_Units (Line)) and the two tables as
--  Natural_Array (1 .. Argument_Count (Line)): it has nothing more to
--  establish.
--
--  The proof covers the automaton and its bounds: termination, the fill held in
--  the sizes of the measure, the bounds of each argument in the tables (the
--  postcondition of Split, llr_8_parse.88). It does not cover the content of Units nor the
--  slices it gives: the conformity of the output to the grammar, the agreement
--  of the passes and the outer apostrophes left outside the arguments
--  (llr_8_parse.87) are established by the AUnit tests and, on Windows, by the
--  differential test of W4. The units are not decoded here: an unpaired
--  surrogate is kept as is.

private package Aclida.OS_Ingress_Splitting
  with SPARK_Mode, Always_Terminates
is
   --  The tables of the arguments of a line, one entry each.
   subtype Natural_Array is Aclida.OS_Ingress_Bounds.Natural_Array;

   --  The length of the program name (argv[0]): the index of the first
   --  separator outside a quoted zone, or the length of the line.
   function Program_End (Line : Wide_String) return Natural
   with
     Global => null,
     Pre    => Line'First = 1 and then (for all Unit of Line => Unit /= Wide_Character'Val (0)),
     Post   => Program_End'Result <= Line'Length;

   --  The number of units written for the arguments after the program name, the
   --  outer apostrophes of an argument included.
   function Total_Units (Line : Wide_String) return Natural
   with
     Global => null,
     Pre    => Line'First = 1 and then (for all Unit of Line => Unit /= Wide_Character'Val (0)),
     Post   => Total_Units'Result <= Line'Length;

   --  The number of arguments after the program name.
   function Argument_Count (Line : Wide_String) return Natural
   with
     Global => null,
     Pre    => Line'First = 1 and then (for all Unit of Line => Unit /= Wide_Character'Val (0)),
     Post   => Argument_Count'Result <= Line'Length;

   --  Splits Line into its arguments after the program name. Units receives
   --  the raw output of the automaton, the units of the arguments back to back,
   --  the outer apostrophes of an argument included. Starts and Lengths hold one
   --  entry per argument: argument K is the slice of Units that starts after
   --  Starts (K) units and has Lengths (K) units, which leaves the outer
   --  apostrophes, if any, outside the slice. Units is of exactly Total_Units
   --  units and the tables of exactly Argument_Count entries, the measures of
   --  the first pass, which the fill of the second pass keeps; every slice lies
   --  in Units.
   procedure Split
     (Line : Wide_String; Units : out Wide_String; Starts : out Natural_Array; Lengths : out Natural_Array)
   with
     Global => null,
     Pre    =>
       Line'First = 1
       and then (for all Unit of Line => Unit /= Wide_Character'Val (0))
       and then Units'First = 1
       and then Units'Last = Total_Units (Line)
       and then Starts'First = 1
       and then Starts'Last = Argument_Count (Line)
       and then Lengths'First = 1
       and then Lengths'Last = Starts'Last,
     --@covers llr_8_parse.88
     Post   => Aclida.OS_Ingress_Bounds.Is_Bounded (Starts, Lengths, Units'Last);

end Aclida.OS_Ingress_Splitting;
