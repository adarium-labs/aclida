-------------------------------------------------------------------------------
--  Conversion_Seam_Gates - KI-046 seam gates G-count and G-work (probe)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Runs only in the ACLIDA_CONVERSION_PROBE=enabled scenario (the library then
--  compiles the probe body of Aclida.CLI.Conversion_Boundary).  Each case is a
--  real parse: a configured root command is run (Root.Run) with a delimited
--  option (--include, delimiters ",", variadic) and a plain option (--name).
--  Every conversion made through the boundary is attributed to its call site
--  (the caller's file:line, GNAT.Source_Info) by Conversion_Probe.
--
--  Classification (study section 10.1):
--    argv path  : conversions made by Aclida.CLI.Parsing.Lexer (Assign_Locations)
--                 and by Aclida.CLI.Arity (Field_Count_Up_To, Split_Delimited),
--                 which the parser and the bind call on the argv words.  These
--                 are the gated conversions.
--    outside    : every other site (diagnostic rendering, help, completion,
--                 serialization, i18n...).  Excluded from the gates, listed
--                 per run.  They belong to the L6 audit.
--
--  The per-occurrence budget (study section 10.1):
--    attached  --include=V      : 2 argv conversions (V and the delimiter set).
--    plain     --name V         : 2 argv conversions.
--    separated --include V1 .. Vw: 4 argv conversions per word (the parser
--                                 counts the word and the bind splits it).
--  G-count: the argv conversion count does not depend on N (fields) or on the
--  length of the value.  G-work: the argv code points stay within
--  2 * argv code points + 64 per run.
--
--  Exit status 0: every gate passed.

with Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Conversion_Probe;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Diagnostics.Rendering;
with Aclida.CLI.Native_Vectors;
with Conversion_Seam_Support;
with String_Types; use String_Types;

with Aclida_Test_Terminal;

procedure Conversion_Seam_Gates is

   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Probe renames Aclida.CLI.Conversion_Probe;
   package Diag renames Aclida.CLI.Diagnostics;
   package Render renames Aclida.CLI.Diagnostics.Rendering;
   package Term renames Aclida_Test_Terminal;
   package Str renames Conversion_Seam_Support.String_Args;
   use Ada.Strings.Unbounded;
   use type Root.Exit_Code;

   Failures : Natural := 0;

   procedure Check (Condition : Boolean; Message : String) is
   begin
      if Condition then
         Ada.Text_IO.Put_Line ("ok:   " & Message);
      else
         Ada.Text_IO.Put_Line ("FAIL: " & Message);
         Failures := Failures + 1;
      end if;
   end Check;

   --  Words of the argv, in order (ASCII).
   type Word_List is array (Positive range <>) of Unbounded_String;

   --  G-diag (KI-046 L6): one rendering of a diagnostic with Spans primary
   --  spans over an argv of eight words.  Returns the code points it converts.
   function Diagnostic_Points (Spans : Positive) return Long_Long_Integer is
      Words : constant String := "prog alpha beta gamma delta epsilon zeta eta";
      Argv  : Diag.String_List;
      Start : Positive := Words'First;
      D     : Diag.Diagnostic := Diag.Error ("seam-diagnostic", To_String_Type ("the value"));
   begin
      for K in Words'Range loop
         if Words (K) = ' ' then
            Argv.Append (To_String_Type (Words (Start .. K - 1)));
            Start := K + 1;
         end if;
      end loop;
      Argv.Append (To_String_Type (Words (Start .. Words'Last)));
      Diag.Set_Argv (D, Argv);
      --  Several spans on the same tokens (tokens 1 to 7 in turn).
      for K in 1 .. Spans loop
         Diag.Add_Span (D, Diag.Token_Span (1 + (K - 1) mod 7));
      end loop;
      Probe.Reset;
      declare
         Rendered : constant Aclida_Test_Terminal.Terminal_Buffer := Render.Render (D);
      begin
         pragma Unreferenced (Rendered);
      end;
      return Probe.Total_Code_Points;
   end Diagnostic_Points;

   --  "f1,f2,...,fCount"
   function Csv (Count : Positive) return String is
      Result : Unbounded_String;
   begin
      for Index in 1 .. Count loop
         if Index > 1 then
            Append (Result, ",");
         end if;
         Append (Result, "f" & Ada.Strings.Fixed.Trim (Positive'Image (Index), Ada.Strings.Left));
      end loop;
      return To_String (Result);
   end Csv;

   --  G-split (KI-046 L5): one Split_By_Delimiter of a value of Count fields
   --  converts the value once.  Returns the conversions, the code points and
   --  the fields kept.
   procedure Split_Probe
     (Count : Positive; Conversions : out Long_Long_Integer; Points : out Long_Long_Integer; Fields : out Natural)
   is
      Input : constant String_Type := To_String_Type (Csv (Count));
      Parts : Aclida.CLI.Arity.Value_List;
   begin
      Probe.Reset;
      Parts := Aclida.CLI.Arity.Split_By_Delimiter (Input, Aclida.CLI.Arity.Comma_Delimiter);
      Conversions := Probe.Conversions;
      Points := Probe.Total_Code_Points;
      Fields := Parts.Count;
   end Split_Probe;

   --  The root command of the gate: --include (delimited, variadic,
   --  repeatable) and --name (a plain string option).
   function New_App return Root.Root_Command_Access is
      App     : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("app"),
           Description => To_String_Type ("KI-046 seam gates"),
           Handler     => Conversion_Seam_Support.Handle'Access);
      Include : constant Args.Argument_Access :=
        Str.Create_Option
          (Long_Name   => To_String_Type ("include"),
           Description => To_String_Type ("Patterns"),
           Arity_In    => Args.One_Plus,
           Delimiters  => ",",
           Occurrences => Args.Repeatable);
      Name    : constant Args.Argument_Access :=
        Str.Create_Option
          (Long_Name => To_String_Type ("name"), Short_Name => 'n', Description => To_String_Type ("Name"));
   begin
      --  A delimited option is variadic (its words after the first are
      --  captured) only when its word capture is Variadic (the parser's
      --  Captures_Following_Words).
      Args.Set_Word_Capture (Args.Option'Class (Include.all), Aclida.CLI.Arity.Variadic);
      Root.Add_Option (App, Include);
      Root.Add_Option (App, Name);
      return App;
   end New_App;

   App : constant Root.Root_Command_Access := New_App;

   --  The measurements of one Run.
   type Measure is record
      Code         : Root.Exit_Code;
      Conversions  : Long_Long_Integer;
      Points       : Long_Long_Integer;
      Argv_Points  : Long_Long_Integer;
      Argv_Conv    : Long_Long_Integer;
      Argv_Cp      : Long_Long_Integer;
      Outside_Conv : Long_Long_Integer;
      Err          : Unbounded_String;
   end record;

   --  A site is on the argv path when its file is the lexer or the arity unit.
   function Is_Argv_Site (Name : String) return Boolean
   is (Ada.Strings.Fixed.Index (Name, "aclida-cli-parsing-lexer.adb:") > 0
       or else Ada.Strings.Fixed.Index (Name, "aclida-cli-arity.adb:") > 0);

   --  Runs App on Words (one argv element each), reads the probe per call
   --  site and prints the sites when Show_Sites is set.
   function Run (Label : String; Words : Word_List; Show_Sites : Boolean) return Measure is
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Argv_CP  : Long_Long_Integer := 0;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Result   : Measure;
   begin
      for Word of Words loop
         Aclida.CLI.Native_Vectors.Append (Argv, To_String (Word));
         Argv_CP := Argv_CP + Long_Long_Integer (Ada.Strings.Unbounded.Length (Word));
      end loop;
      Probe.Reset;
      Result.Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Result.Conversions := Probe.Conversions;
      Result.Points := Probe.Total_Code_Points;
      Result.Argv_Points := Argv_CP;
      Result.Err := To_Unbounded_String (To_UTF_8 (Term.Captured (Err_Sink)));
      Result.Argv_Conv := 0;
      Result.Argv_Cp := 0;
      Ada.Text_IO.Put_Line
        ("== "
         & Label
         & ": exit="
         & Root.Exit_Code'Image (Result.Code)
         & " conversions="
         & Long_Long_Integer'Image (Result.Conversions)
         & " code_points="
         & Long_Long_Integer'Image (Result.Points)
         & " argv_code_points="
         & Long_Long_Integer'Image (Argv_CP));
      for I in 1 .. Probe.Site_Count loop
         declare
            Name : constant String := Probe.Site_Name (I);
            Path : constant String := (if Is_Argv_Site (Name) then "argv   " else "outside");
         begin
            if Is_Argv_Site (Name) then
               Result.Argv_Conv := Result.Argv_Conv + Probe.Site_Conversions (I);
               Result.Argv_Cp := Result.Argv_Cp + Probe.Site_Code_Points (I);
            end if;
            if Show_Sites then
               Ada.Text_IO.Put_Line
                 ("     "
                  & Path
                  & " "
                  & Name
                  & " calls="
                  & Long_Long_Integer'Image (Probe.Site_Conversions (I))
                  & " cp="
                  & Long_Long_Integer'Image (Probe.Site_Code_Points (I)));
            end if;
         end;
      end loop;
      Result.Outside_Conv := Result.Conversions - Result.Argv_Conv;
      if Show_Sites and then Result.Code /= Root.Exit_Success then
         Ada.Text_IO.Put_Line ("     stderr: " & To_String (Result.Err));
      end if;
      return Result;
   end Run;

   function W (Text : String) return Unbounded_String
   is (To_Unbounded_String (Text));

   Plain_Word  : constant String := [1 .. 20_000 => 'x'];
   Plain_Short : constant String := [1 .. 100 => 'x'];

   Base     : constant Measure := Run ("base (no argv)", [], True);
   Att_2    : constant Measure := Run ("attached N=2", [W ("--include=" & Csv (2))], True);
   Att_60   : constant Measure := Run ("attached N=60", [W ("--include=" & Csv (60))], True);
   Att_4k   : constant Measure := Run ("attached N=4000", [W ("--include=" & Csv (4_000))], True);
   Sep_1    : constant Measure := Run ("separated W=1 N=2", [W ("--include"), W (Csv (2))], True);
   Sep_3    : constant Measure :=
     Run ("separated W=3 N=2", [W ("--include"), W (Csv (2)), W (Csv (2)), W (Csv (2))], True);
   Sep_3big : constant Measure :=
     Run ("separated W=3 N=2000", [W ("--include"), W (Csv (2_000)), W (Csv (2_000)), W (Csv (2_000))], True);
   Sep_3_20 : constant Measure :=
     Run ("separated W=3 N=20", [W ("--include"), W (Csv (20)), W (Csv (20)), W (Csv (20))], True);
   Plain_S  : constant Measure := Run ("plain 100 characters", [W ("--name"), W (Plain_Short)], True);
   Plain_L  : constant Measure := Run ("plain 20000 characters", [W ("--name"), W (Plain_Word)], True);

   --  The argv conversions of one occurrence: the run minus the empty run.
   function Argv_Cost (M : Measure) return Long_Long_Integer
   is (M.Argv_Conv - Base.Argv_Conv);

   --  G-work: the argv code points of one run within 2 * argv + 64.
   function Work_Ok (M : Measure) return Boolean
   is (M.Argv_Cp <= 2 * M.Argv_Points + 64);

begin
   --  Each case is a real parse: the exit status says which path ran.
   Check
     (Att_2.Code = Root.Exit_Success and then Att_60.Code = Root.Exit_Success,
      "attached N=2 and N=60 parse (60 fields = Max_Options)");
   Check (Att_4k.Code = Root.Exit_Usage_Error, "attached N=4000 overflows the context: usage error");
   Check (Sep_1.Code = Root.Exit_Success, "separated W=1 parses");
   Check
     (Sep_3.Code = Root.Exit_Success and then Sep_3_20.Code = Root.Exit_Success,
      "separated W=3 parses (N=2 and N=20 per word)");
   Check (Sep_3big.Code = Root.Exit_Usage_Error, "separated W=3 with 2000 fields per word: usage error");
   Check
     (Plain_S.Code = Root.Exit_Success and then Plain_L.Code = Root.Exit_Success,
      "plain option parses at 100 and 20000 characters");

   --  G-count on the argv path: independent of N and of the value length.
   Check
     (Att_2.Argv_Conv = Att_60.Argv_Conv and then Att_60.Argv_Conv = Att_4k.Argv_Conv,
      "G-count: attached argv conversions equal for N = 2, 60, 4000");
   --  Successful runs only: the bind stops at the context capacity, so an
   --  overflowing run converts fewer words (checked against the budget below).
   Check
     (Sep_3.Argv_Conv = Sep_3_20.Argv_Conv, "G-count: separated argv conversions equal for 2 and 20 fields per word");
   Check (Plain_S.Argv_Conv = Plain_L.Argv_Conv, "G-count: plain argv conversions equal for 100 and 20000 characters");

   --  Budget (study section 10.1), per occurrence.
   Check
     (Argv_Cost (Att_2) = 2,
      "budget: attached occurrence = 2 argv conversions, got" & Long_Long_Integer'Image (Argv_Cost (Att_2)));
   Check
     (Argv_Cost (Plain_L) = 1,
      "budget: plain option = 1 argv conversion (the value), got" & Long_Long_Integer'Image (Argv_Cost (Plain_L)));
   Check
     (Argv_Cost (Sep_3_20) = 12,
      "budget: three separated words, N=20 each = 12 argv conversions, got"
      & Long_Long_Integer'Image (Argv_Cost (Sep_3_20)));
   Check
     (Argv_Cost (Sep_3big) <= 12 and then Argv_Cost (Att_4k) <= 2,
      "budget: overflowing runs stay within the budget (separated <= 12, attached <= 2), got"
      & Long_Long_Integer'Image (Argv_Cost (Sep_3big))
      & " and"
      & Long_Long_Integer'Image (Argv_Cost (Att_4k)));
   Check
     (Base.Outside_Conv = 0
      and then Att_2.Outside_Conv = 0
      and then Att_60.Outside_Conv = 0
      and then Sep_1.Outside_Conv = 0
      and then Sep_3.Outside_Conv = 0
      and then Sep_3_20.Outside_Conv = 0
      and then Plain_S.Outside_Conv = 0
      and then Plain_L.Outside_Conv = 0,
      "successful runs make no conversion outside the argv path");
   Check
     (Argv_Cost (Sep_1) = 4,
      "budget: one separated word = 4 argv conversions, got" & Long_Long_Integer'Image (Argv_Cost (Sep_1)));
   Check
     (Argv_Cost (Sep_3) = 12,
      "budget: three separated words = 12 argv conversions, got" & Long_Long_Integer'Image (Argv_Cost (Sep_3)));

   --  G-work on the argv path.
   Check
     (Work_Ok (Att_2)
      and then Work_Ok (Att_60)
      and then Work_Ok (Att_4k)
      and then Work_Ok (Sep_1)
      and then Work_Ok (Sep_3)
      and then Work_Ok (Sep_3big)
      and then Work_Ok (Plain_S)
      and then Work_Ok (Plain_L),
      "G-work: argv code points <= 2 * argv code points + 64 for every run");

   --  G-split (KI-046 L5): Split_By_Delimiter converts the value once, for any
   --  number of fields; the conversion covers each code point of the value once.
   declare
      Conv_Small, Conv_Large     : Long_Long_Integer;
      Points_Small, Points_Large : Long_Long_Integer;
      Fields_Small, Fields_Large : Natural;
   begin
      Split_Probe (2, Conv_Small, Points_Small, Fields_Small);
      Split_Probe (2000, Conv_Large, Points_Large, Fields_Large);
      Check
        (Conv_Small = 1 and then Conv_Large = 1,
         "G-split: Split_By_Delimiter converts the value once (2 and 2000 fields), got"
         & Long_Long_Integer'Image (Conv_Small)
         & " and"
         & Long_Long_Integer'Image (Conv_Large));
      Check
        (Points_Large = Long_Long_Integer (Csv (2000)'Length),
         "G-split: the one conversion covers each code point of the value once");
      Check
        (Fields_Small = 2 and then Fields_Large = Aclida.CLI.Arity.Max_Values,
         "G-split: 2000 fields keep Max_Values fields, the first 2 keep 2");
   end;

   --  G-diag (KI-046 L6): the conversions of one rendering do not depend on the
   --  number of spans: each argv token is converted once per diagnostic.
   declare
      P1  : constant Long_Long_Integer := Diagnostic_Points (1);
      P12 : constant Long_Long_Integer := Diagnostic_Points (12);
   begin
      Check
        (P1 = P12,
         "G-diag: one rendering converts the same code points with 1 and with 12 spans, got"
         & Long_Long_Integer'Image (P1)
         & " and"
         & Long_Long_Integer'Image (P12));
      --  Empty labels add no code points.  The argv (prog alpha beta gamma
      --  delta epsilon zeta eta: 37 code points) is converted once, and the
      --  message ": the value" (11 code points) once: 48, whatever the spans.
      Check
        (P12 = 37 + 11,
         "G-diag: each argv token once and the message once (37 + 11 code points), got"
         & Long_Long_Integer'Image (P12));
   end;

   if Failures = 0 then
      Ada.Text_IO.Put_Line ("seam gates: all passed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
   else
      Ada.Text_IO.Put_Line ("seam gates:" & Natural'Image (Failures) & " failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Conversion_Seam_Gates;
