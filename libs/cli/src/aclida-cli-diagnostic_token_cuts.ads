-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Cut a token a diagnostic quotes at a number of code points (private, SPARK).
--
--  @description
--  llr_8_parse.55 bounds the token of a parse diagnostic in characters, and
--  the characters of a UTF-8 text are its code points (decision A-U5c-11):
--  the cut is made at a character boundary, never inside a sequence, and
--  never writes U+FFFD. The code points of the first B octets of a well-formed
--  text are the octets among them that are not continuation octets
--  (16#80# .. 16#BF#): Count is that number, a ghost function whose
--  definition is opaque to clients and reached through Lemma_Unfold, one step
--  at a time, so that no proof carries a recursive definition.
--
--  Kept_Octets finds the longest prefix of at most K code points, and Bounded
--  builds the diagnostic text from it. Every entity but the functions below
--  is ghost and not executed.
--  @relation(FUNC-DIAG-001)

with Aclida.CLI.Boundary_Cuts;
with Aclida.CLI.Diagnostic_Token_Counts;
with Aclida.UTF_8;

private package Aclida.CLI.Diagnostic_Token_Cuts
  with SPARK_Mode => On, Always_Terminates
is

   package Counts renames Aclida.CLI.Diagnostic_Token_Counts;

   --  More octets never mean fewer code points.
   procedure Lemma_Count_Growth (S : String; Low, High : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Low <= High and then High <= S'Length,
     Post   => Counts.Count (S, Low) <= Counts.Count (S, High);

   --  Two texts that start with the same B octets count the same code points
   --  there.
   procedure Lemma_Count_Prefix (S, T : String; B : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       B <= S'Length
       and then B <= T'Length
       and then (for all I in 0 .. B - 1 => Aclida.UTF_8.Octet_At (S, I) = Aclida.UTF_8.Octet_At (T, I)),
     Post   => Counts.Count (S, B) = Counts.Count (T, B);

   --  A run of ASCII octets adds one code point per octet.
   procedure Lemma_Count_ASCII_Run (S : String; Low, High : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Low <= High
       and then High <= S'Length
       and then (for all I in Low .. High - 1 => Aclida.UTF_8.Octet_At (S, I) <= 127),
     Post   => Counts.Count (S, High) = Counts.Count (S, Low) + (High - Low);

   --  The longest cut of S at a boundary that holds at most K code points:
   --  K of them when S has more, and the whole of S when it has at most K.
   --  Each code point takes at most four octets.
   function Kept_Octets (S : Aclida.UTF_8.UTF_8_String; K : Natural) return Natural
   with
     Global => null,
     Pre    => K <= Natural'Last / 4,
     Post   =>
       Kept_Octets'Result <= S'Length
       and then Kept_Octets'Result <= 4 * K
       and then Aclida.CLI.Boundary_Cuts.Is_Boundary (S, Kept_Octets'Result)
       and then Counts.Count (S, Kept_Octets'Result) = Natural'Min (Counts.Count (S, S'Length), K)
       and then ((Kept_Octets'Result = S'Length) = (Counts.Count (S, S'Length) <= K));

   --  The first B octets of S, with lower bound 1.
   function Prefix (S : Aclida.UTF_8.UTF_8_String; B : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => B <= S'Length and then Aclida.CLI.Boundary_Cuts.Is_Boundary (S, B),
     Post   =>
       Prefix'Result'First = 1
       and then Prefix'Result'Length = B
       and then Prefix'Result = S (S'First .. S'First + (B - 1));

   --  The octets of Text, with lower bound 1, as a UTF-8 text: ASCII octets
   --  are well-formed.
   function ASCII_Text (Text : String) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => (for all C of Text => Character'Pos (C) <= 127),
     Post   =>
       ASCII_Text'Result'First = 1 and then ASCII_Text'Result'Length = Text'Length and then ASCII_Text'Result = Text;

   --  The two texts, one after the other, with lower bound 1.
   function Join (Left, Right : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Left'First = 1 and then Left'Length <= 1_000_000 and then Right'Length <= 1_000_000,
     Post   =>
       Join'Result'First = 1
       and then Join'Result'Length = Left'Length + Right'Length
       and then Join'Result = Left & Right;

   --  Left followed by the ASCII Text: the capacity diagnostics are written
   --  piece by piece, each piece a short literal.
   function Append_ASCII (Left : Aclida.UTF_8.UTF_8_String; Text : String) return Aclida.UTF_8.UTF_8_String
   is (Join (Left, ASCII_Text (Text)))
   with
     Pre  =>
       Left'First = 1
       and then Left'Length <= 1_000
       and then Text'Length <= 24
       and then (for all C of Text => Character'Pos (C) <= 127),
     Post => Append_ASCII'Result'First = 1 and then Append_ASCII'Result'Length = Left'Length + Text'Length;

   --  The decimal image of Value without a leading space (the diagnostics
   --  read "limit 1000 tokens", never "limit  1000"). Natural has at most
   --  ten decimal digits.
   function Decimal_Image (Value : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Post   =>
       Decimal_Image'Result'Last = 10
       and then Decimal_Image'Result'Length in 1 .. 10
       and then (for all C of Decimal_Image'Result => C in '0' .. '9');

   --  The diagnostic of an exhausted capacity: "too many command-line
   --  arguments (limit 1000 tokens)" for Unit "tokens" and a limit of 1000.
   function Capacity_Text (Unit : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Unit'Length <= 24 and then (for all C of Unit => Character'Pos (C) <= 127),
     Post   => Capacity_Text'Result'First = 1;

   --  S when it holds at most Limit code points, otherwise its first
   --  Limit - Marker'Length code points followed by Marker, which makes
   --  exactly Limit code points. Marker is ASCII and shorter than Limit.
   function Bounded (S : Aclida.UTF_8.UTF_8_String; Limit : Positive; Marker : String) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    =>
       Limit <= 100_000 and then Marker'Length < Limit and then (for all C of Marker => Character'Pos (C) <= 127),
     Post   =>
       Bounded'Result'First = 1
       and then Bounded'Result'Length <= 4 * Limit
       and then (if Counts.Count (S, S'Length) <= Limit
                 then Bounded'Result = S
                 else Counts.Count (Bounded'Result, Bounded'Result'Length) = Limit);

end Aclida.CLI.Diagnostic_Token_Cuts;
