-------------------------------------------------------------------------------
--  Aclida_Conversion_Golden_Tests - Golden outputs of the conversion paths
--  (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida_Parse_Support;
with Aclida.UTF_8;
with Aclida.CLI.Native_Vectors;
with Ada.Characters.Latin_1;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Containers.Indefinite_Holders;
with AUnit.Assertions;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.UTF_8.Substitution;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Diagnostics.Rendering;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Types.Constrained.Strings;
with Termicap.Capabilities;
with Termicap.Color;

with Aclida_Test_Terminal;

package body Aclida_Conversion_Golden_Tests is

   use AUnit.Assertions;

   package Ari renames Aclida.CLI.Arity;
   package Diag renames Aclida.CLI.Diagnostics;
   package Render renames Aclida.CLI.Diagnostics.Rendering;
   package Calls renames Aclida.CLI.I18n.Call_Sites;
   package Term renames Aclida_Test_Terminal;
   package Text_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);

   --  The text accumulator of the goldens: a cell holding the text, appended in place.
   procedure Append_Text (Target : in out Text_Holders.Holder; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Target.Replace_Element (Target.Element & Item);
   end Append_Text;
   package Enc renames Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;

   --  The typed string factory of the root-run options (library level).
   package Typed is new Aclida.CLI.Types.Constrained.Strings;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   type Golden_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  The golden files are read from the test directory: the suite runs
   --  with libs/cli/tests as its working directory (run-all-backends.sh).
   Golden_Dir       : constant String := "golden";
   Capture_Variable : constant String := "ACLIDA_GOLDEN_CAPTURE";

   --  Inputs are code points, so the same text reaches every back end
   --  (the text is built from code points, never from UTF-8 bytes).
   subtype WWS is Wide_Wide_String;

   function Cp (Code : Natural) return WWS
   is ([1 => Wide_Wide_Character'Val (Code)]);

   ACUTE : constant WWS := Cp (16#E9#);     --  e with acute
   ALPHA : constant WWS := Cp (16#3B1#);
   BETA  : constant WWS := Cp (16#3B2#);
   EURO  : constant WWS := Cp (16#20AC#);
   GRIN  : constant WWS := Cp (16#1F600#);  --  an emoji outside the BMP
   REPL  : constant WWS := Cp (16#FFFD#);   --  the replacement character
   BOM   : constant WWS := Cp (16#FEFF#);

   --  Fixture encoder of the golden suite: the code points of S as UTF-8 text. It matches the former
   --  From_Wide_Wide_String only on the fixtures of this lot, which are valid scalars and never U+FFFE or
   --  U+FFFF: the former path raised Encoding_Error on those two, Enc.Encode returns their octets. A
   --  surrogate or a value above U+10FFFF is not a fixture either.
   function Str (S : WWS) return Aclida.UTF_8.UTF_8_String
   is (Enc.Encode (S));

   function Utf (S : WWS) return Aclida.UTF_8.UTF_8_String
   is (Str (S));

   function Text (S : WWS) return Diag.Translated_Text
   is (Calls.App_Text (Aclida_Parse_Support.To_UTF (Str (S))));

   function Img (N : Natural) return String
   is (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Left));

   ---------------------------------------------------------------------------
   --  Golden file comparison
   ---------------------------------------------------------------------------

   --  Raw bytes, not Text_IO: GNAT Text_IO transcodes characters above 127 on
   --  output, which would write the UTF-8 of each byte (mojibake in the golden).
   function To_Stream (S : String) return Ada.Streams.Stream_Element_Array is
      Result : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (S'Length));
      Slot   : Positive := 1;
   begin
      for C of S loop
         Result (Ada.Streams.Stream_Element_Offset (Slot)) := Ada.Streams.Stream_Element (Character'Pos (C));
         Slot := Slot + 1;
      end loop;
      return Result;
   end To_Stream;

   function From_Stream (Data : Ada.Streams.Stream_Element_Array) return String is
      Result : String (1 .. Natural (Data'Length));
      Slot   : Positive := 1;
   begin
      for B of Data loop
         Result (Slot) := Character'Val (Integer (B));
         Slot := Slot + 1;
      end loop;
      return Result;
   end From_Stream;

   procedure Check_Golden (Name : String; Actual : String) is
      Path : constant String := Golden_Dir & "/" & Name;
   begin
      if Ada.Environment_Variables.Exists (Capture_Variable) then
         declare
            File : Ada.Streams.Stream_IO.File_Type;
         begin
            Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Path);
            Ada.Streams.Stream_IO.Write (File, To_Stream (Actual));
            Ada.Streams.Stream_IO.Close (File);
         end;
         return;
      end if;

      Assert (Ada.Directories.Exists (Path), "golden file missing: " & Path);
      declare
         File : Ada.Streams.Stream_IO.File_Type;
         Size : constant Ada.Streams.Stream_Element_Offset :=
           Ada.Streams.Stream_Element_Offset (Ada.Directories.Size (Path));
         Data : Ada.Streams.Stream_Element_Array (1 .. Size);
         Last : Ada.Streams.Stream_Element_Offset;
      begin
         Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
         Ada.Streams.Stream_IO.Read (File, Data, Last);
         Ada.Streams.Stream_IO.Close (File);
         declare
            Expected : constant String := From_Stream (Data (1 .. Last));
         begin
            Assert
              (Expected = Actual,
               "golden differs: "
               & Path
               & " (golden "
               & Img (Expected'Length)
               & " bytes, actual "
               & Img (Actual'Length)
               & " bytes)");
         end;
      end;
   end Check_Golden;

   ---------------------------------------------------------------------------
   --  Splitting and parsing dumps
   ---------------------------------------------------------------------------

   --  The arity layer takes UTF-8 text: the input of a golden is made well formed here (test-only).
   --  Well-formed view of Text through To_Well_Formed. It matches the former decode then encode only on the
   --  fixtures of this lot (valid scalars, no U+FFFE or U+FFFF, no surrogate, nothing above U+10FFFF): on
   --  U+FFFE and U+FFFF the former path raised Encoding_Error, To_Well_Formed returns their octets.
   function Utf8_Of (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (Text));

   procedure Put_Values (Out_Text : in out Text_Holders.Holder; Values : Ari.Value_List) is
   begin
      for I in 1 .. Ari.Value_Count (Values) loop
         Append_Text
           (Out_Text, "  [" & Aclida.UTF_8.Substitution.To_Well_Formed (Ari.Get_Value (Values, I)) & "]" & LF);
      end loop;
   end Put_Values;

   procedure Dump_Split (Out_Text : in out Text_Holders.Holder; Label : String; Input : WWS; Spec : Ari.Delimiter_Spec)
   is
      Parsed : constant Ari.Value_List := Ari.Split_By_Delimiter (Utf8_Of (Str (Input)), Spec);
   begin
      Append_Text
        (Out_Text,
         "split "
         & Label
         & " count="
         & Img (Ari.Value_Count (Parsed))
         & " truncated="
         & Boolean'Image (Ari.Truncated_Of (Parsed))
         & LF);
      Put_Values (Out_Text, Parsed);
   end Dump_Split;

   procedure Dump_Parse
     (Out_Text : in out Text_Holders.Holder; Label : String; Input : WWS; Delim : Ari.Delimiter_Spec; Spec : Ari.Arity)
   is
      Parsed : Ari.Value_List;
      Result : constant Ari.Arity_Result := Ari.Parse_And_Validate (Utf8_Of (Str (Input)), Delim, Spec, Parsed);
   begin
      Append_Text
        (Out_Text,
         "parse "
         & Label
         & " valid="
         & Boolean'Image (Ari.Is_Valid_Of (Result))
         & " error=["
         & Aclida.UTF_8.Substitution.To_Well_Formed (Ari.Error_Message_Of (Result))
         & "]"
         & " count="
         & Img (Ari.Value_Count (Parsed))
         & " truncated="
         & Boolean'Image (Ari.Truncated_Of (Parsed))
         & LF);
      Put_Values (Out_Text, Parsed);
   end Dump_Parse;

   --  "a,a,...,a" with Count fields.
   function Fields (Count : Positive) return WWS is
      Result : WWS (1 .. 2 * Count - 1) := [others => ','];
   begin
      for I in 0 .. Count - 1 loop
         Result (2 * I + 1) := 'a';
      end loop;
      return Result;
   end Fields;

   procedure Test_Split_Parse_Golden (T : in out Golden_Test) is
      --@covers llr_8_parse.49 llr_8_parse.54
      pragma Unreferenced (T);
      Out_Text : Text_Holders.Holder := Text_Holders.To_Holder ("");
   begin
      Dump_Split (Out_Text, "comma-plain", "a,b,c", Ari.Comma_Delimiter);
      Dump_Split (Out_Text, "empty-input", "", Ari.Comma_Delimiter);
      Dump_Split (Out_Text, "empty-fields", ",,a,,", Ari.Comma_Delimiter);
      Dump_Split (Out_Text, "trailing", "a,", Ari.Comma_Delimiter);
      Dump_Split (Out_Text, "multibyte", ACUTE & "," & EURO & GRIN & "," & "x", Ari.Comma_Delimiter);
      Dump_Split (Out_Text, "bom-first", BOM & "a,b", Ari.Comma_Delimiter);
      Dump_Split (Out_Text, "replacement", "a" & REPL & ",b", Ari.Comma_Delimiter);
      Dump_Split (Out_Text, "semicolon", ALPHA & ";" & BETA, Ari.Semi_Delimiter);
      Dump_Split (Out_Text, "pipe", "x|y|z", Ari.Pipe_Delimiter);
      Dump_Split (Out_Text, "colon", "k:v", Ari.Colon_Delimiter);
      Dump_Split (Out_Text, "custom-hash", "p#q", Ari.Custom_Delimiter ('#'));
      Dump_Split (Out_Text, "no-split", "a,b;c", Ari.No_Split);
      Dump_Split (Out_Text, "truncated", Fields (300), Ari.Comma_Delimiter);

      Dump_Parse (Out_Text, "exactly-2", "a,b", Ari.Comma_Delimiter, Ari.Exactly (2));
      Dump_Parse (Out_Text, "exactly-2-short", "a", Ari.Comma_Delimiter, Ari.Exactly (2));
      Dump_Parse (Out_Text, "optional-empty", "", Ari.Comma_Delimiter, Ari.Optional);
      Dump_Parse (Out_Text, "at-least-1-multibyte", ACUTE & "," & GRIN, Ari.Comma_Delimiter, Ari.At_Least (1));
      Dump_Parse (Out_Text, "in-range-bom", BOM & "12,x", Ari.Comma_Delimiter, Ari.In_Range (1, 3));
      Dump_Parse (Out_Text, "any-semicolon", ALPHA & ";" & BETA, Ari.Semi_Delimiter, Ari.Any_Count);
      Dump_Parse (Out_Text, "any-truncated", Fields (300), Ari.Comma_Delimiter, Ari.Any_Count);

      Check_Golden ("split_parse.golden", Out_Text.Element);
   end Test_Split_Parse_Golden;

   ---------------------------------------------------------------------------
   --  Diagnostic rendering dumps
   ---------------------------------------------------------------------------

   --  The words of Words (split on ' '), as argv tokens.
   function Argv (Words : WWS) return Diag.String_List is
      Result : Diag.String_List;
      Start  : Positive := Words'First;
   begin
      for K in Words'Range loop
         if Words (K) = ' ' then
            Result.Append (Str (Words (Start .. K - 1)));
            Start := K + 1;
         end if;
      end loop;
      Result.Append (Str (Words (Start .. Words'Last)));
      return Result;
   end Argv;

   function Caps (Color : Termicap.Color.Color_Level) return Termicap.Capabilities.Terminal_Capabilities is
      Live : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => False,
           TTY_Stdout => False,
           TTY_Stderr => False,
           Color      => Color,
           Size       => Live.Size,
           Unicode    => Live.Unicode,
           Identity   => Live.Identity,
           DA1        => Live.DA1,
           Hyperlinks => Live.Hyperlinks);
   end Caps;

   function Plain_Text (B : Term.Terminal_Buffer) return String
   is (Aclida.UTF_8.Substitution.To_Well_Formed
         (Term.Render_To_String_Type
            (B, Caps (Termicap.Color.None), Term.Resolve_Background_Mode (B, Caps (Termicap.Color.None)))));

   --  A span over the code points First .. Last of the token Token.
   function Chars (Kind : Diag.Span_Kind; Token : Natural; First, Last : Natural; Label : WWS) return Diag.Span
   is ((Kind => Kind, Token => Token, First => First, Last => Last, Insertion => False, Label => Text (Label)));

   procedure Put_Render (Out_Text : in out Text_Holders.Holder; Label : String; D : Diag.Diagnostic) is
   begin
      Append_Text (Out_Text, "render " & Label & LF);
      Append_Text (Out_Text, Plain_Text (Render.Render (D)));
   end Put_Render;

   procedure Test_Diagnostics_Golden (T : in out Golden_Test) is
      --@covers none: layout stated by review-verified llr_15_diagnostics.2 and llr_15_diagnostics.3
      pragma Unreferenced (T);
      Out_Text : Text_Holders.Holder := Text_Holders.To_Holder ("");

      --  Token 1 is "--color=" then the code points e-acute, euro, grin;
      --  token 2 is the replacement character; token 3 a plain word.
      Multi    : Diag.Diagnostic :=
        Diag.Error ("golden-multibyte", Text ("unexpected value '" & ACUTE & EURO & GRIN & "'"));
      Replaced : Diag.Diagnostic := Diag.Error ("golden-fffd", Text ("unexpected argument"));

      --  Several spans on one multibyte token: the rendering must not depend
      --  on how many spans share the token.
      Many : Diag.Diagnostic := Diag.Error ("golden-many-spans", Text ("three marks on one token"));
   begin
      Diag.Set_Argv (Multi, Argv ("prog --color=" & ACUTE & EURO & GRIN & " --size=" & REPL & "x tail"));
      Diag.Add_Span (Multi, Chars (Diag.Primary, 1, 10, 11, "euro and grin"));
      Diag.Add_Span (Multi, Chars (Diag.Secondary, 1, 9, 9, "accent"));
      Diag.Add_Span (Multi, Diag.Token_Span (2, Diag.Secondary, Text ("replacement")));
      Diag.Add_Highlight (Multi, Str ("'" & ACUTE & EURO & "'"), Diag.Highlight_Invalid);
      Diag.Add_Help (Multi, Text ("the value must be ASCII"));
      Diag.Add_Note (Multi, Text ("code points: " & ACUTE & EURO & GRIN));
      Put_Render (Out_Text, "multibyte", Multi);

      Diag.Set_Argv (Replaced, Argv ("prog " & REPL & "x"));
      Diag.Add_Span (Replaced, Diag.Token_Span (1, Diag.Primary, Text ("here")));
      Put_Render (Out_Text, "fffd", Replaced);

      Diag.Set_Argv (Many, Argv ("prog --color=" & ACUTE & EURO & GRIN & " tail"));
      Diag.Add_Span (Many, Chars (Diag.Primary, 1, 9, 9, "first"));
      Diag.Add_Span (Many, Chars (Diag.Primary, 1, 10, 10, "second"));
      Diag.Add_Span (Many, Chars (Diag.Primary, 1, 11, 11, "third"));
      Diag.Add_Span (Many, Diag.Token_Span (1, Diag.Secondary, Text ("whole token")));
      Put_Render (Out_Text, "many-spans", Many);

      Check_Golden ("diagnostics.golden", Out_Text.Element);
   end Test_Diagnostics_Golden;

   ---------------------------------------------------------------------------
   --  Custom delimiters are code points (KI-046 L5, review P2-1).  The
   --  delimiter is one Character, so the cases use Latin-1 characters
   --  (standard's Character is Latin-1 only); they are not goldens: on
   --  standard the old byte-level split gave other results for them.
   ---------------------------------------------------------------------------

   --  The fields of Input split on Delim, joined with '|', as code points.
   procedure Check_Custom_Split (Label : String; Input : WWS; Delim : Character; Expected : WWS) is
      Parsed : constant Ari.Value_List := Ari.Split_By_Delimiter (Utf8_Of (Str (Input)), Ari.Custom_Delimiter (Delim));
      Acc    : Text_Holders.Holder := Text_Holders.To_Holder ("");
   begin
      for I in 1 .. Ari.Value_Count (Parsed) loop
         if I > 1 then
            Append_Text (Acc, "|");
         end if;
         Append_Text (Acc, Aclida.UTF_8.Substitution.To_Well_Formed (Ari.Get_Value (Parsed, I)));
      end loop;
      Assert
        (Acc.Element = Enc.Encode (Expected),
         Label & ": expected fields " & Enc.Encode (Expected) & ", got " & Acc.Element);
   end Check_Custom_Split;

   procedure Test_Custom_Delimiter_Code_Points (T : in out Golden_Test) is
      --@covers none: stated by review-verified llr_8_parse.17 (delimiter sets) and llr_8_parse.49 (values)
      pragma Unreferenced (T);
      Acute_Delim : constant Character := Character'Val (16#E9#);
      Yuml_Delim  : constant Character := Character'Val (16#FF#);
      Lead_Delim  : constant Character := Character'Val (16#C3#);
   begin
      Check_Custom_Split ("e-acute between two fields", "a" & ACUTE & "bc", Acute_Delim, "a|bc");
      Check_Custom_Split ("leading e-acute", ACUTE & "a", Acute_Delim, "|a");
      Check_Custom_Split ("only e-acute", ACUTE, Acute_Delim, "|");
      Check_Custom_Split ("two e-acute in a row", "a" & ACUTE & ACUTE, Acute_Delim, "a||");
      Check_Custom_Split ("no e-acute in a euro sign", "a" & EURO & "b", Acute_Delim, "a" & EURO & "b");
      --  U+00C3 is the first byte of the UTF-8 of e-acute: a byte-level split
      --  would cut the character; a code-point split keeps it whole.
      Check_Custom_Split
        ("the lead byte of e-acute is not a delimiter", "a" & ACUTE & "b", Lead_Delim, "a" & ACUTE & "b");
      Check_Custom_Split ("y-diaeresis splits", "x" & Cp (16#FF#) & "y", Yuml_Delim, "x|y");
   end Test_Custom_Delimiter_Code_Points;

   --  The Character value with code point N, and the largest code point
   --  of Character, both at run time: a static out-of-range value does not
   --  compile on standard, and a static guard would warn (-gnatwe).
   function As_Character (N : Natural) return Character is
   begin
      return Character'Val (N);
   end As_Character;
   pragma No_Inline (As_Character);

   function Largest_Code return Natural is
   begin
      return Character'Pos (Character'Last);
   end Largest_Code;
   pragma No_Inline (Largest_Code);

   --  Delimiters above Latin-1 (KI-046 round 3, decision 3b).  The delimiter is a Character, which is
   --  Latin-1 (Largest_Code = 16#FF#): U+2192 and U+1F600 are not delimiters, so the guards below are
   --  false and these cases are skipped.  The text itself is the one UTF-8 representation (ADR-0045).
   procedure Test_Unicode_Delimiters (T : in out Golden_Test) is
      --@covers none: stated by review-verified llr_8_parse.17 (delimiter sets)
      pragma Unreferenced (T);
      Arrow_Code : constant Natural := 16#2192#;
      Emoji_Code : constant Natural := 16#1F600#;
   begin
      if Largest_Code >= Arrow_Code then
         Check_Custom_Split ("arrow splits", "a" & Cp (Arrow_Code) & "b", As_Character (Arrow_Code), "a|b");
         Check_Custom_Split ("two arrows", Cp (Arrow_Code) & Cp (Arrow_Code), As_Character (Arrow_Code), "||");
         Check_Custom_Split ("no arrow in a euro sign", "a" & EURO & "b", As_Character (Arrow_Code), "a" & EURO & "b");
      end if;
      if Largest_Code >= Emoji_Code then
         Check_Custom_Split ("emoji splits", "a" & GRIN & "b", As_Character (Emoji_Code), "a|b");
      end if;
   end Test_Unicode_Delimiters;

   ---------------------------------------------------------------------------
   --  Root-command runs on a multibyte long option name (KI-046 L6, review
   --  P2-2): Loc_Text cuts the word of an arity error, Token_Text the word of a
   --  deprecation warning.  Both ranges start at the first code point, so the
   --  golden kills a byte-indexed slice (it would print a truncated name), and
   --  also a lexer that counts bytes at the range end: "=x" follows the name,
   --  so the over-long range takes in the value (mutation check, study § 11).
   --  A multibyte character ahead of a range is not reachable in this grammar
   --  (short option characters are ASCII, lexer.ads:133).
   ---------------------------------------------------------------------------

   GROESSE : constant WWS := "gr" & Cp (16#F6#) & Cp (16#DF#) & "e";   --  "größe"

   --  The argv words of Words (split on ' ').
   function Argv_Of (Words : WWS) return Aclida.CLI.Native_Vectors.Vector is
      Result : Aclida.CLI.Native_Vectors.Vector;
      Start  : Positive := Words'First;
   begin
      for K in Words'Range loop
         if Words (K) = ' ' then
            Aclida.CLI.Native_Vectors.Append (Result, Str (Words (Start .. K - 1)));
            Start := K + 1;
         end if;
      end loop;
      Aclida.CLI.Native_Vectors.Append (Result, Str (Words (Start .. Words'Last)));
      return Result;
   end Argv_Of;

   procedure Null_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      null;
   end Null_Handler;

   --  A root command with one long option named Name.
   function Root_With_Option
     (Name : WWS; Arity : Aclida.CLI.Arity.Option_Arity; Deprecated : Boolean) return Root.Root_Command_Access
   is
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name => Utf ("golden"), Description => Utf ("golden root runs"), Handler => Null_Handler'Access);
      Opt : constant Args.Argument_Access :=
        Typed.Create_Option
          (Long_Name           => Utf (Name),
           Description         => Utf ("size"),
           Arity_In            => Arity,
           Is_Deprecated       => Deprecated,
           Deprecation_Message => (if Deprecated then Utf ("use --size") else ""));
   begin
      Root.Add_Option (App, Opt);
      return App;
   end Root_With_Option;

   procedure Put_Run
     (Out_Text : in out Text_Holders.Holder; Label : String; App : Root.Root_Command_Access; Words : WWS)
   is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : constant Root.Exit_Code := Root.Run (App, Argv_Of (Words), Out_Sink, Err_Sink);
   begin
      Append_Text
        (Out_Text,
         "run " & Label & " exit=" & Ada.Strings.Fixed.Trim (Root.Exit_Code'Image (Code), Ada.Strings.Left) & LF);
      Append_Text (Out_Text, "stdout:" & LF & Aclida.UTF_8.Substitution.To_Well_Formed (Term.Captured (Out_Sink)));
      Append_Text (Out_Text, "stderr:" & LF & Aclida.UTF_8.Substitution.To_Well_Formed (Term.Captured (Err_Sink)));
   end Put_Run;

   procedure Test_Root_Run_Golden (T : in out Golden_Test) is
      --@covers none: wording stated by review-verified llr_15_diagnostics.2 and llr_15_diagnostics.12
      pragma Unreferenced (T);
      Out_Text : Text_Holders.Holder := Text_Holders.To_Holder ("");
      Exact    : constant Root.Root_Command_Access := Root_With_Option (GROESSE, Args.Exactly (2), False);
      Old      : constant Root.Root_Command_Access := Root_With_Option (GROESSE, Args.Single_Value_Arity, True);
   begin
      Put_Run (Out_Text, "arity-multibyte-long", Exact, "--" & GROESSE & "=x");
      Put_Run (Out_Text, "deprecated-multibyte-long", Old, "--" & GROESSE & "=x");
      Put_Run (Out_Text, "deprecated-multibyte-value", Old, "--" & GROESSE & "=" & EURO & GRIN);
      Check_Golden ("root_run.golden", Out_Text.Element);
   end Test_Root_Run_Golden;

   package Caller is new AUnit.Test_Caller (Golden_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  KI-046 L5 and L6: golden outputs of the conversion paths.
      Result.Add_Test (Caller.Create ("KI-046: golden split and parse outputs", Test_Split_Parse_Golden'Access));
      Result.Add_Test (Caller.Create ("KI-046: golden diagnostic rendering", Test_Diagnostics_Golden'Access));
      Result.Add_Test
        (Caller.Create ("KI-046: custom delimiters are code points", Test_Custom_Delimiter_Code_Points'Access));
      Result.Add_Test
        (Caller.Create
           ("KI-046: custom delimiters above Latin-1 (skipped where not representable)",
            Test_Unicode_Delimiters'Access));
      Result.Add_Test
        (Caller.Create ("KI-046: golden root runs on a multibyte long option", Test_Root_Run_Golden'Access));
      return Result;
   end Suite;

end Aclida_Conversion_Golden_Tests;
