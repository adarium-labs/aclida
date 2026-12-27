with Aclida.Containers.String_Vectors;
-------------------------------------------------------------------------------
--  Aclida_Option_Delimiter_Tests - Declared option delimiters and word
--  capture (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-030)
--    @relation(FUNC-PARSE-023)

with Ada.Assertions;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida_UTF8_Test_Text;
with Aclida.UTF_8.Substitution;
with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

with Aclida_Parse_Support;

package body Aclida_Option_Delimiter_Tests is
   package Sup renames Aclida_Parse_Support;

   package Ari renames Aclida.CLI.Arity;
   package Occ renames Aclida.CLI.Occurrences;
   package AST renames Aclida.CLI.Parsing.AST;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Integ renames Aclida_Integration_Support;
   package Vec renames Aclida.Containers.String_Vectors;

   type Port_Number is range 1 .. 65_535;
   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);

   type Ratio is digits 6;
   package Float_Args is new Aclida.CLI.Types.Constrained.Floats (T => Ratio);

   type Money is delta 0.5 range 0.0 .. 100.0;
   package Fixed_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Money);

   type Byte is mod 256;
   package Mod_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte);

   type Color is (Red, Green, Blue);
   package Color_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Color);

   --  [Red, Blue] (defaults of the enumeration declaration check)
   function Red_And_Blue return Color_Args.Value_Vector is
      V : Color_Args.Value_Vector;
   begin
      Color_Args.Value_Vectors.Append (V, Red);
      Color_Args.Value_Vectors.Append (V, Blue);
      return V;
   end Red_And_Blue;

   use type AST.AST_Node_Kind;
   use type Ari.Word_Capture_Mode;
   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;
   function "+" (S : String) return String renames Aclida_UTF8_Test_Text.To_String_Type;

   --  Field helpers over the Aclida.CLI.Arity field API.  Positive'Last keeps
   --  every field, so Index addresses the same field as the field-by-index
   --  helpers this file used before Split_Delimited (KI-046 L2).
   --  The arity layer takes and gives UTF-8 text (A-U5e-7.2); these adapters
   --  convert the String_Type texts of the tests (test-only).
   function Utf8 (Text : String_Type) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Text)));

   function Split_Text (Raw, Delimiters : String_Type; Limit : Positive) return Ari.Delimited_Split
   is (Ari.Split_Delimited (Utf8 (Raw), Utf8 (Delimiters), Limit));

   function Count_Text (Raw, Delimiters : String_Type; Limit : Positive) return Positive
   is (Ari.Field_Count_Up_To (Utf8 (Raw), Utf8 (Delimiters), Limit));

   function Text_Of_Field (Field : Ari.Delimited_Field) return String_Type
   is (To_String_Type (Ari.Delimited_Fields.Value_Of (Field)));

   function Span_Of_Field (Field : Ari.Delimited_Field) return Ari.Field_Span
   is (Ari.Delimited_Fields.Span_Of (Field));

   function Field_Count (Raw, Delimiters : String_Type) return Positive
   is (Count_Text (Raw, Delimiters, Positive'Last));

   function Field_Of (Raw, Delimiters : String_Type; Index : Positive) return String_Type
   is (Text_Of_Field (Ari.Delimited_Field_Vectors.Element (Split_Text (Raw, Delimiters, Positive'Last).Fields, Index)));

   function Span_Of (Raw, Delimiters : String_Type; Index : Positive) return Ari.Field_Span
   is (Span_Of_Field (Ari.Delimited_Field_Vectors.Element (Split_Text (Raw, Delimiters, Positive'Last).Fields, Index)));

   --  Plain String search (no anystrings overload involved).
   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   ---------------------------------------------------------------------------
   --  Non-ASCII material (built from UTF-8 bytes, lessons learned)
   ---------------------------------------------------------------------------

   --  U+00B7 MIDDLE DOT
   MIDDLE_DOT_UTF_8 : constant String := Character'Val (16#C2#) & Character'Val (16#B7#);
   --  U+00E9 LATIN SMALL LETTER E WITH ACUTE
   E_ACUTE_UTF_8    : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);

   function Decoded (Bytes : String) return String_Type
   is (String_Types.Get_Value (String_Types.From_UTF_8 (Bytes)));

   ---------------------------------------------------------------------------
   --  Local fixtures
   ---------------------------------------------------------------------------

   --  --tag / -t declaring the delimiters ",;" (FUNC-PARSE-015 preamble:
   --  arity 1 or more, policy Single unless stated).
   function New_Tag
     (Arity_In : Ari.Option_Arity := Ari.One_Plus;
      Policy   : Occ.Occurrence_Declaration := Occ.Single;
      Capture  : Ari.Word_Capture_Mode := Ari.One_Word;
      Delims   : String := ",;") return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name    => "tag",
          Short_Name   => 't',
          Description  => "tag",
          Arity_In     => Arity_In,
          Delimiters   => Args.Delimiters (+Delims),
          Word_Capture => Capture,
          Occurrences  => Policy));

   --  A plain string option of the given arity (no delimiters).
   function New_Plain
     (Long : String; Arity_In : Ari.Option_Arity := Args.Single_Value_Arity) return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => Long, Description => "option", Arity_In => Arity_In));

   --  A root "app" without the translation spy (the text a user sees).
   function New_Plain_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_Plain_App;

   --  Parse a command line against option definitions (flat parser).
   function Parse_With (Line : String; Defs : Par.Option_Vector) return AST.Parse_Tree is
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (+Line);
   begin
      Assert (Lex.Is_Success (Lex_Result), "lexer must succeed for: " & Line);
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Defs);
      begin
         Assert (Par.Is_Success (Result), "parser must succeed for: " & Line);
         return Result.Tree;
      end;
   end Parse_With;

   --  "F"/"T" per Node_Option in node order (Is_Continuation), "A" per
   --  Node_Argument.
   function Shape (Tree : AST.Parse_Tree) return String is
      Result : String (1 .. 64) := [others => ' '];
      Last   : Natural := 0;
   begin
      if AST.Is_Empty (Tree.Nodes) then
         return "";
      end if;
      for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
         begin
            if Last < Result'Last then
               case Node.Kind is
                  when AST.Node_Option   =>
                     Last := Last + 1;
                     Result (Last) := (if Node.Option_Data.Is_Continuation then 'T' else 'F');

                  when AST.Node_Argument =>
                     Last := Last + 1;
                     Result (Last) := 'A';

                  when others            =>
                     null;
               end case;
            end if;
         end;
      end loop;
      return Result (1 .. Last);
   end Shape;

   --  The elements of a string vector joined with " | " (diagnostic image).
   function Image (V : Vec.Vector) return String is
      Result : String_Type := Empty_String;
   begin
      for I in 1 .. Natural (Vec.Length (V)) loop
         if I > 1 then
            Result := Result & String'(" | ");
         end if;
         Result := Result & To_String_Type (Vec.Element (V, I));
      end loop;
      return To_UTF_8 (Result);
   end Image;

   --  The integer values of a port handle joined with ", ".
   function Ports_Image (Arg : Args.Argument_Access) return String is
      Result : String_Type := Empty_String;
   begin
      for I in 1 .. Port_Args.Value_Count (Arg) loop
         if I > 1 then
            Result := Result & String'(", ");
         end if;
         Result :=
           Result
           & String'(Ada.Strings.Fixed.Trim (Port_Number'Image (Port_Args.Get_Value_At (Arg, I)), Ada.Strings.Left));
      end loop;
      return To_Latin_1 (Result);
   end Ports_Image;

   procedure Assert_Ok (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Success, Label & ": exit code must be Exit_Success");
      Assert (Arity_Calls = 0, Label & ": no arity error may be reported");
      Assert (Unexpected_Calls = 0, Label & ": no surplus argument may be reported");
   end Assert_Ok;

   procedure Assert_Arity_Usage_Error (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Usage_Error, Label & ": exit code must be Exit_Usage_Error");
      Assert (Arity_Calls >= 1, Label & ": an arity-mismatch fragment must be reported");
      Assert (No_Handler_Ran, Label & ": no handler may run");
   end Assert_Arity_Usage_Error;

   --  Try a factory call expected to fail its precondition.
   generic
      with function Make return Args.Argument_Access;
   function Raises_Assertion return Boolean;

   function Raises_Assertion return Boolean is
   begin
      declare
         Dummy : constant Args.Argument_Access := Make;
         pragma Unreferenced (Dummy);
      begin
         return False;
      end;
   exception
      when Ada.Assertions.Assertion_Error =>
         return True;
   end Raises_Assertion;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Option_Delimiter_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Option_Delimiter_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Option_Delimiter_Test);
   overriding
   procedure Set_Up (T : in out Option_Delimiter_Test);
   overriding
   procedure Tear_Down (T : in out Option_Delimiter_Test);

   overriding
   function Name (T : Option_Delimiter_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option delimiters and word capture (FUNC-PARSE-015)");
   end Name;

   overriding
   procedure Set_Up (T : in out Option_Delimiter_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Option_Delimiter_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Unit: Aclida.CLI.Arity.Split_Delimited / Field_Count_Up_To
   ---------------------------------------------------------------------------

   --  "" gives one empty field; "a," and "," keep their trailing / both
   --  empty fields; "a,,b" keeps the middle empty field.
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-030)
   procedure Test_Field_Count_And_Empty_Fields (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18 llr_8_parse.49
      pragma Unreferenced (T);
      Comma : constant String_Type := To_String_Type (",");
   begin
      Assert (Field_Count (Empty_String, Comma) = 1, "015: '' has one field");
      Assert (Field_Of (Empty_String, Comma, 1) = Empty_String, "015: the field of '' is ''");

      Assert (Field_Count (+"a,", Comma) = 2, "015-AC3: 'a,' has two fields");
      Assert (Field_Of (+"a,", Comma, 1) = To_String_Type ("a"), "015: 'a,' field 1 is 'a'");
      Assert (Field_Of (+"a,", Comma, 2) = Empty_String, "015: 'a,' field 2 is ''");

      Assert (Field_Count (+",", Comma) = 2, "015: ',' has two fields");
      Assert (Field_Of (+",", Comma, 1) = Empty_String, "015: ',' field 1 is ''");
      Assert (Field_Of (+",", Comma, 2) = Empty_String, "015: ',' field 2 is ''");

      Assert (Field_Count (+"a,,b", Comma) = 3, "015-AC3: 'a,,b' has three fields");
      Assert (Field_Of (+"a,,b", Comma, 1) = To_String_Type ("a"), "015-AC3: 'a,,b' field 1 is 'a'");
      Assert (Field_Of (+"a,,b", Comma, 2) = Empty_String, "015-AC3: 'a,,b' field 2 is ''");
      Assert (Field_Of (+"a,,b", Comma, 3) = To_String_Type ("b"), "015-AC3: 'a,,b' field 3 is 'b'");
   end Test_Field_Count_And_Empty_Fields;

   --  An empty delimiter set never splits; a multi-character set splits on
   --  every declared character.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Field_Delimiter_Sets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.17 llr_8_parse.18
      pragma Unreferenced (T);
      Both : constant String_Type := To_String_Type (",;");
   begin
      Assert (Field_Count (+"a,b;c", Empty_String) = 1, "015: no delimiter, one field");
      Assert (Field_Of (+"a,b;c", Empty_String, 1) = To_String_Type ("a,b;c"), "015: no delimiter, the field is Raw");
      Assert (Field_Count (Empty_String, Empty_String) = 1, "015: '' without delimiter, one field");

      Assert (Field_Count (+"a,b;c", Both) = 3, "015-AC1: 'a,b;c' on ',;' has three fields");
      Assert (Field_Of (+"a,b;c", Both, 1) = To_String_Type ("a"), "015-AC1: field 1 'a'");
      Assert (Field_Of (+"a,b;c", Both, 2) = To_String_Type ("b"), "015-AC1: field 2 'b'");
      Assert (Field_Of (+"a,b;c", Both, 3) = To_String_Type ("c"), "015-AC1: field 3 'c'");
      Assert (Field_Count (+"a;,b", Both) = 3, "015: ';,' in a row gives an empty field");
      Assert (Field_Of (+"a;,b", Both, 2) = Empty_String, "015: the field between ';' and ',' is ''");
   end Test_Field_Delimiter_Sets;

   --  Spans are code-point ranges in Raw; First > Last for an empty field.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Field_Spans (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: field-span bookkeeping is not a behaviour stated by a test-verified LLR
      pragma Unreferenced (T);
      Comma : constant String_Type := To_String_Type (",");
      S     : Ari.Field_Span;
   begin
      S := Span_Of (+"80,x", Comma, 1);
      Assert (S.First = 1 and then S.Last = 2, "015: '80,x' field 1 spans 1 .. 2");
      S := Span_Of (+"80,x", Comma, 2);
      Assert (S.First = 4 and then S.Last = 4, "015-AC8: '80,x' field 2 ('x') spans 4 .. 4");

      S := Span_Of (+"a,,b", Comma, 1);
      Assert (S.First = 1 and then S.Last = 1, "015: 'a,,b' field 1 spans 1 .. 1");
      S := Span_Of (+"a,,b", Comma, 2);
      Assert (S.First > S.Last, "015: the empty field of 'a,,b' has First > Last");
      S := Span_Of (+"a,,b", Comma, 3);
      Assert (S.First = 4 and then S.Last = 4, "015: 'a,,b' field 3 spans 4 .. 4");

      S := Span_Of (Empty_String, Comma, 1);
      Assert (S.First > S.Last, "015: the empty field of '' has First > Last");
      S := Span_Of (+"a,", Comma, 2);
      Assert (S.First > S.Last, "015: the trailing empty field of 'a,' has First > Last");

      S := Span_Of (+"abc", Empty_String, 1);
      Assert (S.First = 1 and then S.Last = 3, "015: no delimiter, the field spans the whole value");
   end Test_Field_Spans;

   --  A non-ASCII delimiter (U+00B7) in non-ASCII text: fields and spans
   --  are code points, on every backend.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Field_Non_ASCII_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Dot     : constant String_Type := Decoded (MIDDLE_DOT_UTF_8);
      E_Acute : constant String_Type := Decoded (E_ACUTE_UTF_8);
      --  "é·b·é" (5 code points)
      Raw     : constant String_Type :=
        Decoded (E_ACUTE_UTF_8 & MIDDLE_DOT_UTF_8 & "b" & MIDDLE_DOT_UTF_8 & E_ACUTE_UTF_8);
      S       : Ari.Field_Span;
   begin
      Assert (Field_Count (Raw, Dot) = 3, "015: 'e-acute . b . e-acute' on U+00B7 has three fields");
      Assert (Field_Of (Raw, Dot, 1) = E_Acute, "015: field 1 is e-acute");
      Assert (Field_Of (Raw, Dot, 2) = To_String_Type ("b"), "015: field 2 is 'b'");
      Assert (Field_Of (Raw, Dot, 3) = E_Acute, "015: field 3 is e-acute");
      S := Span_Of (Raw, Dot, 2);
      Assert (S.First = 3 and then S.Last = 3, "015: field 2 spans code point 3 .. 3");
      S := Span_Of (Raw, Dot, 3);
      Assert (S.First = 5 and then S.Last = 5, "015: field 3 spans code point 5 .. 5");
      Assert (Field_Count (Raw, +",") = 1, "015: a ',' set does not split on U+00B7");
   end Test_Field_Non_ASCII_Delimiter;

   ---------------------------------------------------------------------------
   --  Unit: Aclida.CLI.Arguments accessors
   ---------------------------------------------------------------------------

   --  Set/Get_Delimiters, Has_Delimiters, Canonical_Delimiter,
   --  Get_Word_Capture and the Args.One_Word / Args.Variadic re-exports.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Delimiter_Accessors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.17
      pragma Unreferenced (T);
      Tag   : constant Args.Argument_Access := New_Tag;
      Semi  : constant Args.Argument_Access := New_Tag (Delims => ";,");
      Vari  : constant Args.Argument_Access := New_Tag (Capture => Args.Variadic);
      Plain : constant Args.Argument_Access := New_Plain ("name");
      Pos   : constant Args.Argument_Access := New_Variadic_Pos ("rest");
      Dot   : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name  => "dot",
           Arity_In   => Ari.One_Plus,
           Delimiters => Args.Delimiters (As_UTF_8 (Decoded (MIDDLE_DOT_UTF_8))));
   begin
      Assert (Args.Get_Delimiters (Tag) = ",;", "015: the set is stored as declared, order kept");
      Assert (Args.Has_Delimiters (Tag), "015: Has_Delimiters on a delimited option");
      Assert (Args.Canonical_Delimiter (Tag) = ',', "015: the first declared character is canonical");
      Assert (Args.Canonical_Delimiter (Semi) = ';', "015: ';,' has the canonical delimiter ';'");
      Assert
        (Character_Type'Pos (Args.Canonical_Delimiter (Dot)) = 16#B7#,
         "015: a non-ASCII canonical delimiter is its code point (U+00B7)");
      Assert (Args.Get_Word_Capture (Tag) = Args.One_Word, "015: One_Word is the default capture");
      Assert (Args.Get_Word_Capture (Vari) = Args.Variadic, "015: Word_Capture => Variadic is stored");

      Assert (Args.Get_Delimiters (Plain) = "", "015: no delimiter by default");
      Assert (not Args.Has_Delimiters (Plain), "015: Has_Delimiters is False by default");
      Assert (Args.Get_Word_Capture (Plain) = Args.One_Word, "015: an undelimited option is One_Word");

      Assert (Args.Get_Delimiters (Pos) = "", "015: a positional has no delimiter");
      Assert (not Args.Has_Delimiters (Pos), "015: Has_Delimiters is False for a positional");
      Assert (Args.Get_Word_Capture (Pos) = Args.One_Word, "015: a positional reports One_Word");

      Args.Set_Delimiters (Args.Option'Class (Tag.all), ":|");
      Assert (Args.Get_Delimiters (Tag) = ":|", "015: Set_Delimiters replaces the set");
      Assert (Args.Canonical_Delimiter (Tag) = ':', "015: the canonical delimiter follows the new set");
      Args.Set_Word_Capture (Args.Option'Class (Tag.all), Args.Variadic);
      Assert (Args.Get_Word_Capture (Tag) = Args.Variadic, "015: Set_Word_Capture is stored");
   end Test_Delimiter_Accessors;

   --  Canonical_Delimiter of a code point above Character_Type'Last: the
   --  character itself where the backend holds it, else '?'. U+0100 is above
   --  the 8-bit Character of the standard backend.
   procedure Test_Canonical_Delimiter_Beyond_Character (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse.17 (canonical delimiter above Character_Type'Last)
      pragma Unreferenced (T);
      MACRON_A_UTF_8 : constant String := Character'Val (16#C4#) & Character'Val (16#80#);
      Macron         : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name  => "macron",
           Arity_In   => Ari.One_Plus,
           Delimiters => Args.Delimiters (As_UTF_8 (Decoded (MACRON_A_UTF_8))));
      Above_Last     : constant Natural := 16#100#;
      Canonical      : constant Character_Type := Args.Canonical_Delimiter (Macron);
   begin
      --  The test is static under the backends whose Character_Type holds U+0100 (GNAT flags it).
      pragma Warnings (Off);
      if Character_Type'Pos (Character_Type'Last) >= Above_Last then
         Assert
           (Character_Type'Pos (Canonical) = Above_Last,
            "015: a backend holding U+0100 gives it as the canonical delimiter");
      else
         Assert (Canonical = '?', "015: a delimiter above Character_Type'Last gives '?'");
      end if;
      pragma Warnings (On);
   end Test_Canonical_Delimiter_Beyond_Character;

   --  Split_Option_Value: [Raw] without delimiters, "" gives [""], every
   --  declared character splits, empty fields kept.
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-030)
   procedure Test_Split_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18 llr_8_parse.49
      pragma Unreferenced (T);
      Plain : constant Args.Argument_Access := New_Plain ("tags", Ari.One_Plus);
      Tag   : constant Args.Argument_Access := New_Tag;
      Dot   : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name  => "dot",
           Arity_In   => Ari.One_Plus,
           Delimiters => Args.Delimiters (As_UTF_8 (Decoded (MIDDLE_DOT_UTF_8))));

      procedure Check (Arg : Args.Argument_Access; Raw : String_Type; Expected : String; Label : String) is
         Got : constant String := Image (Args.Split_Option_Value (Arg, As_UTF_8 (Raw)));
      begin
         Assert (Got = Expected, Label & ": expected [" & Expected & "], got [" & Got & "]");
      end Check;
   begin
      Check (Plain, +"a,b", "a,b", "015-AC5 no delimiter");
      Check (Plain, Empty_String, "", "030 no delimiter ''");
      Assert
        (Natural (Vec.Length (Args.Split_Option_Value (Plain, ""))) = 1, "030: '' gives exactly one (empty) value");
      Check (Tag, +"a,b;c", "a | b | c", "015-AC1");
      Check (Tag, +"a,,b", "a |  | b", "015-AC3");
      Check (Tag, +"a,", "a | ", "015 trailing");
      Assert
        (Natural (Vec.Length (Args.Split_Option_Value (Tag, ""))) = 1,
         "015/030: '' on a delimited option gives one empty value");
      declare
         Fields : constant Vec.Vector :=
           Args.Split_Option_Value (Dot, As_UTF_8 (Decoded (E_ACUTE_UTF_8 & MIDDLE_DOT_UTF_8 & "b")));
      begin
         Assert (Natural (Vec.Length (Fields)) = 2, "015: U+00B7 splits a non-ASCII value in two");
         Assert (Vec.Element (Fields, 1) = As_UTF_8 (Decoded (E_ACUTE_UTF_8)), "015: field 1 is e-acute");
         Assert (Vec.Element (Fields, 2) = "b", "015: field 2 is 'b'");
      end;
   end Test_Split_Option_Value;

   --  Captures_Following_Words, every branch.
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   procedure Test_Captures_Following_Words (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.17
      pragma Unreferenced (T);
      Single    : constant Args.Argument_Access := New_Plain ("name");
      Multi     : constant Args.Argument_Access := New_Plain ("files", Ari.One_Plus);
      Delim_One : constant Args.Argument_Access := New_Tag;
      Delim_Var : constant Args.Argument_Access := New_Tag (Capture => Args.Variadic);
      Pos       : constant Args.Argument_Access := New_Variadic_Pos ("rest");
      Opt_Val   : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "colors", Arity_In => Ari.One_Plus, Delimiters => ",", Implicit_Value => +"all");
   begin
      Assert (not Args.Captures_Following_Words (Single), "015/024: maximum 1: no capture");
      Assert (Args.Captures_Following_Words (Multi), "024: maximum > 1 without delimiter: captures");
      Assert (not Args.Captures_Following_Words (Delim_One), "015: delimited One_Word: no capture");
      Assert (Args.Captures_Following_Words (Delim_Var), "015: delimited Variadic: captures");
      Assert (not Args.Captures_Following_Words (Pos), "015: a positional is not an option: False");
      Assert (not Args.Captures_Following_Words (Opt_Val), "029: an optional-value option never captures");
      Args.Set_Word_Capture (Args.Option'Class (Opt_Val.all), Args.Variadic);
      Assert
        (not Args.Captures_Following_Words (Opt_Val),
         "029: an optional-value option never captures, even with Variadic set afterwards");
   end Test_Captures_Following_Words;

   --  Has_Consistent_Value_Surface for the delimiter rules.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Consistent_Value_Surface (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.17
      pragma Unreferenced (T);
      Plain     : constant Args.Argument_Access := New_Plain ("name");
      Multi     : constant Args.Argument_Access := New_Plain ("files", Ari.One_Plus);
      Tag       : constant Args.Argument_Access := New_Tag;
      Delim_Var : constant Args.Argument_Access := New_Tag (Capture => Args.Variadic);
      Pos       : constant Args.Argument_Access := New_Variadic_Pos ("rest");
      Narrowed  : constant Args.Argument_Access := New_Tag;
      No_Delim  : constant Args.Argument_Access := New_Plain ("list", Ari.One_Plus);
      Late      : constant Args.Argument_Access := New_Plain ("late");
   begin
      Assert (Args.Has_Consistent_Value_Surface (Plain), "015: a plain option is consistent");
      Assert (Args.Has_Consistent_Value_Surface (Multi), "015: an undelimited 1+ option is consistent");
      Assert (Args.Has_Consistent_Value_Surface (Tag), "015: a delimited One_Word option is consistent");
      Assert (Args.Has_Consistent_Value_Surface (Delim_Var), "015: a delimited Variadic option is consistent");
      Assert (Args.Has_Consistent_Value_Surface (Pos), "015: a positional is consistent");

      Args.Set_Arity (Narrowed.all, Ari.Exactly (1));
      Assert
        (not Args.Has_Consistent_Value_Surface (Narrowed),
         "015-AC6: delimiters with an arity maximum of 1 (Set_Arity after the factory) are inconsistent");

      Args.Set_Word_Capture (Args.Option'Class (No_Delim.all), Args.Variadic);
      Assert
        (not Args.Has_Consistent_Value_Surface (No_Delim),
         "015-AC11: Variadic without delimiters (Set_Word_Capture after the factory) is inconsistent");

      Args.Set_Delimiters (Args.Option'Class (Late.all), ",");
      Assert
        (not Args.Has_Consistent_Value_Surface (Late),
         "015-AC6: delimiters set on an option of arity exactly 1 are inconsistent");
   end Test_Consistent_Value_Surface;

   --  Root.Add_Option rejects an inconsistent declaration (precondition).
   --  @relation(FUNC-PARSE-015)
   procedure Test_Add_Option_Rejects_Inconsistent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.17
      pragma Unreferenced (T);

      function Add_Raises (Opt : Args.Argument_Access) return Boolean is
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, Opt);
         return False;
      exception
         when Ada.Assertions.Assertion_Error =>
            return True;
      end Add_Raises;

      Narrowed : constant Args.Argument_Access := New_Tag;
      No_Delim : constant Args.Argument_Access := New_Plain ("list", Ari.One_Plus);
   begin
      Assert (not Add_Raises (New_Tag), "015: a consistent delimited option is accepted by Add_Option");
      Args.Set_Arity (Narrowed.all, Ari.Exactly (1));
      Assert (Add_Raises (Narrowed), "015-AC6: Add_Option rejects delimiters on a maximum-1 option");
      Args.Set_Word_Capture (Args.Option'Class (No_Delim.all), Args.Variadic);
      Assert (Add_Raises (No_Delim), "015-AC11: Add_Option rejects Variadic without delimiters");
   end Test_Add_Option_Rejects_Inconsistent;

   ---------------------------------------------------------------------------
   --  Unit: parser definitions and the field-counting variadic loop
   ---------------------------------------------------------------------------

   --  Def_Option / Def_Long_Option / Def_Short_Option carry Delimiters;
   --  Options_Equal compares them.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Def_Delimiters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: flat-parser Option_Def state/equality is not a behaviour stated by a test-verified LLR
      pragma Unreferenced (T);
      Full      : constant Par.Option_Def :=
        Sup.Def_Option ('t', +"tag", Is_Variadic => True, Max_Values => 3, Delimiters => +",;");
      Long_Only : constant Par.Option_Def := Sup.Def_Long_Option (+"tag", Delimiters => +",");
      Short     : constant Par.Option_Def := Sup.Def_Short_Option ('t', Delimiters => +";");
      Undelim   : constant Par.Option_Def := Sup.Def_Long_Option (+"tag");
   begin
      Assert (Par.Delimiters (Full) = ",;", "015: Def_Option stores Delimiters");
      Assert (Par.Delimiters (Long_Only) = ",", "015: Def_Long_Option stores Delimiters");
      Assert (Par.Delimiters (Short) = ";", "015: Def_Short_Option stores Delimiters");
      Assert (Par.Delimiters (Undelim) = "", "015: Delimiters default to ''");
      Assert (not Par.Options_Equal (Long_Only, Undelim), "015: Options_Equal compares Delimiters (set / none)");
      Assert
        (not Par.Options_Equal (Long_Only, Sup.Def_Long_Option (+"tag", Delimiters => +";")),
         "015: Options_Equal compares Delimiters (different sets)");
      Assert
        (Par.Options_Equal (Long_Only, Sup.Def_Long_Option (+"tag", Delimiters => +",")),
         "015: identical definitions are equal");
   end Test_Def_Delimiters;

   --  The variadic loop counts fields, not words (tech spec §4.5): AC10
   --  shapes at parser level; the parser never splits a word.
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   procedure Test_Parser_Counts_Fields (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18 llr_8_parse.31
      pragma Unreferenced (T);
      Bounded : Par.Option_Vector (Par.Max_Options);
      Open    : Par.Option_Vector (Par.Max_Options);
      Plain   : Par.Option_Vector (Par.Max_Options);
   begin
      Par.Option_Vectors.Append
        (Bounded, Sup.Def_Long_Option (+"tag", Is_Variadic => True, Max_Values => 3, Delimiters => +","));
      Assert
        (Shape (Parse_With ("--tag a,b,c d", Bounded)) = "FA",
         "015-AC10: --tag a,b,c d (max 3): the first word reaches the maximum, 'd' is handed on; got "
         & Shape (Parse_With ("--tag a,b,c d", Bounded)));
      Assert
        (Shape (Parse_With ("--tag a,b c,d", Bounded)) = "FT",
         "015-AC10: --tag a,b c,d (max 3): 2 < 3 after the first word, both words captured; got "
         & Shape (Parse_With ("--tag a,b c,d", Bounded)));
      Assert
        (Shape (Parse_With ("--tag a,b c d", Bounded)) = "FTA",
         "015-AC10: --tag a,b c d (max 3): 3 fields after two words, 'd' handed on; got "
         & Shape (Parse_With ("--tag a,b c d", Bounded)));
      declare
         Tree  : constant AST.Parse_Tree := Parse_With ("--tag a,b c", Bounded);
         First : constant AST.AST_Node := AST.Element (Tree.Nodes, AST.First_Index (Tree.Nodes));
      begin
         Assert (First.Kind = AST.Node_Option, "015: the first node is the option");
         Assert
           (Sup.Value_Text (First.Option_Data) = To_String_Type ("a,b"),
            "015: the parser keeps the word 'a,b' unsplit");
      end;

      Par.Option_Vectors.Append (Open, Sup.Def_Long_Option (+"tag", Is_Variadic => True, Delimiters => +","));
      Par.Option_Vectors.Append (Open, Sup.Def_Long_Option (+"out", Max_Values => 1));
      Assert
        (Shape (Parse_With ("--tag a,b c --out x", Open)) = "FTF",
         "015-AC10: --tag a,b c --out x (unbounded): stops at the next option; got "
         & Shape (Parse_With ("--tag a,b c --out x", Open)));

      Par.Option_Vectors.Append (Plain, Sup.Def_Long_Option (+"tag", Is_Variadic => True, Max_Values => 3));
      Assert
        (Shape (Parse_With ("--tag a,b c d e", Plain)) = "FTTA",
         "024: without delimiters every word counts 1; got " & Shape (Parse_With ("--tag a,b c d e", Plain)));
   end Test_Parser_Counts_Fields;

   ---------------------------------------------------------------------------
   --  Unit: the six typed generics
   ---------------------------------------------------------------------------

   --  Create_Option of every typed generic accepts Delimiters and
   --  Word_Capture (all three overloads for integers).
   --  @relation(FUNC-PARSE-015)
   procedure Test_Typed_Generics_Accept_Delimiters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.17
      pragma Unreferenced (T);
      Int_Opt   : constant Args.Argument_Access :=
        Port_Args.Create_Option
          (Long_Name => "ports", Arity_In => Ari.One_Plus, Delimiters => ",", Word_Capture => Args.Variadic);
      Int_Dflt  : constant Args.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Arity_In => Ari.One_Plus, Delimiters => ";", Default => 80);
      Int_Dflts : constant Args.Argument_Access :=
        Port_Args.Create_Option
          (Long_Name  => "backup",
           Arity_In   => Ari.In_Range (1, 4),
           Delimiters => ",",
           Defaults   => Port_Args.Value_Vectors.Empty_Vector);
      Flt_Opt   : constant Args.Argument_Access :=
        Float_Args.Create_Option
          (Long_Name => "ratios", Arity_In => Ari.One_Plus, Delimiters => ",", Word_Capture => Args.Variadic);
      Fix_Opt   : constant Args.Argument_Access :=
        Fixed_Args.Create_Option (Long_Name => "prices", Arity_In => Ari.Exactly (2), Delimiters => ":");
      Mod_Opt   : constant Args.Argument_Access :=
        Mod_Args.Create_Option
          (Long_Name => "bytes", Arity_In => Ari.At_Least (1), Delimiters => ",", Word_Capture => Args.One_Word);
      Enum_Opt  : constant Args.Argument_Access :=
        Color_Args.Create_Option
          (Long_Name    => "colors",
           Arity_In     => Ari.One_Plus,
           Delimiters   => ",;",
           Word_Capture => Args.Variadic,
           Default      => Green);
      Enum_Dfts : constant Args.Argument_Access :=
        Color_Args.Create_Option
          (Long_Name => "palette", Arity_In => Ari.One_Plus, Delimiters => ",", Defaults => Red_And_Blue);
      Str_Opt   : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name    => "names",
           Arity_In     => Ari.One_Plus,
           Delimiters   => "|",
           Word_Capture => Args.Variadic,
           Default      => +"x");
   begin
      Assert (Args.Get_Delimiters (Int_Opt) = ",", "015: integers: Delimiters stored");
      Assert (Args.Get_Word_Capture (Int_Opt) = Args.Variadic, "015: integers: Word_Capture stored");
      Assert (Args.Get_Delimiters (Int_Dflt) = ";", "015: integers (Default): Delimiters stored");
      Assert (Args.Get_Delimiters (Int_Dflts) = ",", "015: integers (Defaults): Delimiters stored");
      Assert (Args.Get_Delimiters (Flt_Opt) = ",", "015: floats: Delimiters stored");
      Assert (Args.Get_Word_Capture (Flt_Opt) = Args.Variadic, "015: floats: Word_Capture stored");
      Assert (Args.Get_Delimiters (Fix_Opt) = ":", "015: fixed_point: Delimiters stored");
      Assert (Args.Get_Word_Capture (Fix_Opt) = Args.One_Word, "015: fixed_point: One_Word by default");
      Assert (Args.Get_Delimiters (Mod_Opt) = ",", "015: modular: Delimiters stored");
      Assert (Args.Get_Word_Capture (Mod_Opt) = Args.One_Word, "015: modular: One_Word stored");
      Assert (Args.Get_Delimiters (Enum_Opt) = ",;", "015: enumerations: Delimiters stored");
      Assert (Args.Get_Word_Capture (Enum_Opt) = Args.Variadic, "015: enumerations: Word_Capture stored");
      Assert (Args.Get_Delimiters (Enum_Dfts) = ",", "015: enumerations (Defaults): Delimiters stored");
      Assert (Args.Get_Delimiters (Str_Opt) = "|", "015: strings (Default): Delimiters stored");
      Assert (Args.Get_Word_Capture (Str_Opt) = Args.Variadic, "015: strings (Default): Word_Capture stored");
   end Test_Typed_Generics_Accept_Delimiters;

   ---------------------------------------------------------------------------
   --  Unit: factory preconditions (AC6, AC11)
   ---------------------------------------------------------------------------

   function Make_Delimited_Default_Arity return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => "tag", Delimiters => ","));
   function Make_Delimited_Exactly_One return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => "tag", Arity_In => Ari.Exactly (1), Delimiters => ","));
   function Make_Delimited_Integer_One return Args.Argument_Access
   is (Port_Args.Create_Option (Long_Name => "port", Delimiters => ",", Default => 80));
   function Make_Variadic_No_Delimiter return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => "tag", Arity_In => Ari.One_Plus, Word_Capture => Args.Variadic));
   function Make_Variadic_No_Delimiter_Integer return Args.Argument_Access
   is (Port_Args.Create_Option (Long_Name => "port", Arity_In => Ari.One_Plus, Word_Capture => Args.Variadic));

   function Delimited_Default_Arity_Raises is new Raises_Assertion (Make_Delimited_Default_Arity);
   function Delimited_Exactly_One_Raises is new Raises_Assertion (Make_Delimited_Exactly_One);
   function Delimited_Integer_One_Raises is new Raises_Assertion (Make_Delimited_Integer_One);
   function Variadic_No_Delimiter_Raises is new Raises_Assertion (Make_Variadic_No_Delimiter);
   function Variadic_No_Delimiter_Integer_Raises is new Raises_Assertion (Make_Variadic_No_Delimiter_Integer);

   --  AC6: delimiters on an option of arity exactly 1 fail the factory
   --  precondition.
   --  @relation(FUNC-PARSE-015)
   procedure Test_AC6_Delimiters_On_Maximum_One_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.17
      pragma Unreferenced (T);
   begin
      Assert (Delimited_Default_Arity_Raises, "015-AC6: Delimiters with the default arity (exactly 1) must fail");
      Assert (Delimited_Exactly_One_Raises, "015-AC6: Delimiters with Arity_In => Exactly (1) must fail");
      Assert (Delimited_Integer_One_Raises, "015-AC6: Delimiters on an integer option of arity 1 must fail");
   end Test_AC6_Delimiters_On_Maximum_One_Rejected;

   --  ADR-0031 ergonomics: the precondition names the rule and the fix.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Precondition_Message_Names_The_Fix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the precondition exception message text is not stated by a test-verified LLR
      pragma Unreferenced (T);
      Expected : constant String :=
        "Create_Option: Delimiters need an arity maximum > 1 (use Arity_In => Args.One_Plus)";
   begin
      declare
         Dummy : constant Args.Argument_Access := Make_Delimited_Default_Arity;
         pragma Unreferenced (Dummy);
      begin
         Assert (False, "015-AC6: Delimiters with the default arity must fail");
      end;
   exception
      when E : Ada.Assertions.Assertion_Error =>
         Assert
           (Ada.Exceptions.Exception_Message (E) = Expected,
            "precondition message: got '" & Ada.Exceptions.Exception_Message (E) & "'");
   end Test_Precondition_Message_Names_The_Fix;

   --  AC11: Variadic without delimiters fails the factory precondition.
   --  @relation(FUNC-PARSE-015)
   procedure Test_AC11_Variadic_Without_Delimiters_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.17
      pragma Unreferenced (T);
   begin
      Assert (Variadic_No_Delimiter_Raises, "015-AC11: Word_Capture => Variadic without Delimiters must fail");
      Assert
        (Variadic_No_Delimiter_Integer_Raises,
         "015-AC11: Word_Capture => Variadic without Delimiters (integer) must fail");
   end Test_AC11_Variadic_Without_Delimiters_Rejected;

   ---------------------------------------------------------------------------
   --  Run: FUNC-PARSE-015 acceptance criteria
   ---------------------------------------------------------------------------

   --  AC1: --tag a,b;c gives a, b, c in order.
   --  @relation(FUNC-PARSE-015)
   procedure Test_AC1_Split_On_Every_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Tag : constant Args.Argument_Access := New_Tag;
   begin
      Root.Add_Option (App, Tag);
      Assert_Ok (Root.Run (App, Argv ("--tag a,b;c")), "015-AC1");
      Assert (Root_Ran, "015-AC1: the handler runs");
      Assert (Values_Image (Tag) = "a, b, c", "015-AC1: values 'a, b, c', got '" & Values_Image (Tag) & "'");
   end Test_AC1_Split_On_Every_Delimiter;

   --  AC2: --tag=a,b and -ta,b give a, b.
   --  @relation(FUNC-PARSE-015)
   procedure Test_AC2_Attached_Forms_Split (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);

      procedure Check (Line : String) is
         App : constant Root.Root_Command_Access := New_App;
         Tag : constant Args.Argument_Access := New_Tag;
      begin
         Reset_Spies;
         Root.Add_Option (App, Tag);
         Assert_Ok (Root.Run (App, Argv (Line)), "015-AC2 " & Line);
         Assert (Values_Image (Tag) = "a, b", "015-AC2 " & Line & ": values 'a, b', got '" & Values_Image (Tag) & "'");
      end Check;
   begin
      Check ("--tag=a,b");
      Check ("-ta,b");
   end Test_AC2_Attached_Forms_Split;

   --  AC3: --tag a,,b gives a, "", b.
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-030)
   procedure Test_AC3_Empty_Field_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Tag : constant Args.Argument_Access := New_Tag;
   begin
      Root.Add_Option (App, Tag);
      Assert_Ok (Root.Run (App, Argv ("--tag a,,b")), "015-AC3");
      Assert (String_Args.Value_Count (Tag) = 3, "015-AC3: three values");
      Assert (String_Args.Get_Value_At (Tag, 1) = "a", "015-AC3: value 1 is 'a'");
      Assert (String_Args.Get_Value_At (Tag, 2) = "", "015-AC3: value 2 is ''");
      Assert (String_Args.Get_Value_At (Tag, 3) = "b", "015-AC3: value 3 is 'b'");
   end Test_AC3_Empty_Field_Kept;

   --  AC4: --pair a,b on exactly 2 with ',': accepted; --pair a,b,c: arity
   --  violation (three values after splitting).
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   procedure Test_AC4_Split_Values_Count_Toward_Arity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18 llr_8_parse.32
      pragma Unreferenced (T);

      function New_Pair return Args.Argument_Access
      is (String_Args.Create_Option
            (Long_Name => "pair", Description => "pair", Arity_In => Ari.Exactly (2), Delimiters => ","));
   begin
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Pair : constant Args.Argument_Access := New_Pair;
      begin
         Root.Add_Option (App, Pair);
         Assert_Ok (Root.Run (App, Argv ("--pair a,b")), "015-AC4 --pair a,b");
         Assert (Values_Image (Pair) = "a, b", "015-AC4: values 'a, b', got '" & Values_Image (Pair) & "'");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, New_Pair);
         Assert_Arity_Usage_Error (Root.Run (App, Argv ("--pair a,b,c")), "015-AC4 --pair a,b,c");
         Assert
           (Arity_Msgid = To_String_Type ("expected exactly {0} values, got {1}"),
            "015-AC4: the existing arity fragment is reused, got '" & To_Latin_1 (Arity_Msgid) & "'");
         Assert
           (Arity_Param_1 = To_String_Type ("2") and then Arity_Param_2 = To_String_Type ("3"),
            "015-AC4: parameters (2, 3)");
      end;
   end Test_AC4_Split_Values_Count_Toward_Arity;

   --  AC5: --tag a,b without declared delimiters: one value 'a,b'.
   --  @relation(FUNC-PARSE-015)
   procedure Test_AC5_No_Delimiter_No_Split (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Tag : constant Args.Argument_Access := New_Plain ("tag", Ari.One_Plus);
   begin
      Root.Add_Option (App, Tag);
      Assert_Ok (Root.Run (App, Argv ("--tag a,b")), "015-AC5");
      Assert (String_Args.Value_Count (Tag) = 1, "015-AC5: one value");
      Assert (Values_Image (Tag) = "a,b", "015-AC5: the value 'a,b', got '" & Values_Image (Tag) & "'");
   end Test_AC5_No_Delimiter_No_Split;

   --  AC7: --tag a,b --tag c on a Repeatable option gives a, b, c.
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-025)
   procedure Test_AC7_Repeatable_Occurrences_Split (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18 llr_8_parse.34
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Tag : constant Args.Argument_Access := New_Tag (Policy => Occ.Repeatable);
   begin
      Root.Add_Option (App, Tag);
      Assert_Ok (Root.Run (App, Argv ("--tag a,b --tag c")), "015-AC7");
      Assert (Repeat_Calls = 0, "015-AC7: a Repeatable option may repeat");
      Assert (Values_Image (Tag) = "a, b, c", "015-AC7: values 'a, b, c', got '" & Values_Image (Tag) & "'");
   end Test_AC7_Repeatable_Occurrences_Split;

   --  AC8: --port 80,x on an integer option with ',': conversion error on
   --  'x', no handler; the primary span is on the field 'x' (tech spec
   --  §4.7.1).  --port 80,443 binds both values.
   --  @relation(FUNC-PARSE-015)
   procedure Test_AC8_Each_Field_Converted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);

      function New_Port return Args.Argument_Access
      is (Port_Args.Create_Option
            (Long_Name => "port", Description => "port", Arity_In => Ari.One_Plus, Delimiters => ","));
   begin
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Port : constant Args.Argument_Access := New_Port;
      begin
         Root.Add_Option (App, Port);
         Assert_Ok (Root.Run (App, Argv ("--port 80,443")), "015-AC8 --port 80,443");
         Assert (Ports_Image (Port) = "80, 443", "015-AC8: values 80, 443, got '" & Ports_Image (Port) & "'");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, New_Port);
         Assert (Root.Run (App, Argv ("--port 80,x")) = Root.Exit_Usage_Error, "015-AC8: --port 80,x is a usage error");
         Assert (No_Handler_Ran, "015-AC8: no handler runs");
         Assert (Arity_Calls = 0, "015-AC8: a conversion error, not an arity error");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_Plain_App;
      begin
         Root.Add_Option (App, New_Port);
         declare
            Run      : constant Integ.Captured_Run := Integ.Run_Captured (App, "--port 80,x");
            LF       : constant String := Integ.LF;
            Expected : constant String :=
              "error: value 'x' is not an integer in the range 1 .. 65535"
              & LF
              & "  |"
              & LF
              & "  | app --port 80,x"
              & LF
              & "  |     ------    ^"
              & LF;
         begin
            Assert (Run.Code = Root.Exit_Usage_Error, "015-AC8: exit code 2, got" & Run.Code'Image);
            Assert
              (Run.Stderr = Expected,
               "015-AC8: primary span on 'x' (tech spec 4.7.1): expected"
               & LF
               & "["
               & Expected
               & "]"
               & LF
               & "got"
               & LF
               & "["
               & Run.Stderr
               & "]");
         end;
      end;
   end Test_AC8_Each_Field_Converted;

   --  AC9: --tag a,b c (One_Word): with a positional, 'c' is positional;
   --  without, 'c' is a surplus token with the list hint '--tag a,b,c'.
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-023)
   procedure Test_AC9_One_Word_Hands_On_Next_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18 llr_8_parse.26 llr_8_parse.31
      pragma Unreferenced (T);
   begin
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Tag  : constant Args.Argument_Access := New_Tag;
         Word : constant Args.Argument_Access := New_Pos ("word");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Tag);
         Root.Add_Argument (App, Word);
         Assert_Ok (Root.Run (App, Argv ("--tag a,b c")), "015-AC9 with positional");
         Assert (Values_Image (Tag) = "a, b", "015-AC9: --tag receives 'a, b', got '" & Values_Image (Tag) & "'");
         Assert (Values_Image (Word) = "c", "015-AC9: the positional receives 'c', got '" & Values_Image (Word) & "'");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Code : Root.Exit_Code;
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, New_Tag);
         Code := Root.Run (App, Argv ("--tag a,b c"));
         Assert (Code = Root.Exit_Usage_Error, "015-AC9 without positional: usage error");
         Assert
           (Unexpected_Calls = 1 and then Unexpected_Param = To_String_Type ("c"), "015-AC9: 'c' is the surplus token");
         Assert (No_Handler_Ran, "015-AC9: no handler runs");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_Plain_App;
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, New_Tag);
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--tag a,b c");
         begin
            Assert (Run.Code = Root.Exit_Usage_Error, "015-AC9: exit code 2, got" & Run.Code'Image);
            Assert (Has (Run.Stderr, "unexpected argument 'c'"), "015-AC9: names 'c': " & Run.Stderr);
            Assert (Has (Run.Stderr, "'--tag a,b,c'"), "015-AC9: the list-form hint '--tag a,b,c': " & Run.Stderr);
         end;
      end;
   end Test_AC9_One_Word_Hands_On_Next_Word;

   --  AC10: Variadic capture.  --tag a,b c --out x gives a, b, c; with
   --  In_Range (1, 3): --tag a,b,c d stops after the first word and hands
   --  'd' on; --tag a,b c,d takes both words (four values, arity error).
   --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   procedure Test_AC10_Variadic_Capture (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18 llr_8_parse.31 llr_8_parse.32
      pragma Unreferenced (T);
   begin
      declare
         App   : constant Root.Root_Command_Access := New_App;
         Tag   : constant Args.Argument_Access := New_Tag (Capture => Args.Variadic);
         Out_O : constant Args.Argument_Access := New_Plain ("out");
      begin
         Root.Add_Option (App, Tag);
         Root.Add_Option (App, Out_O);
         Assert_Ok (Root.Run (App, Argv ("--tag a,b c --out x")), "015-AC10 --tag a,b c --out x");
         Assert
           (Values_Image (Tag) = "a, b, c", "015-AC10: --tag receives 'a, b, c', got '" & Values_Image (Tag) & "'");
         Assert (Values_Image (Out_O) = "x", "015-AC10: --out receives 'x'");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Tag  : constant Args.Argument_Access := New_Tag (Arity_In => Ari.In_Range (1, 3), Capture => Args.Variadic);
         Rest : constant Args.Argument_Access := New_Variadic_Pos ("rest");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Tag);
         Root.Add_Argument (App, Rest);
         Assert_Ok (Root.Run (App, Argv ("--tag a,b,c d")), "015-AC10 --tag a,b,c d");
         Assert
           (Values_Image (Tag) = "a, b, c", "015-AC10: --tag receives 'a, b, c', got '" & Values_Image (Tag) & "'");
         Assert (Values_Image (Rest) = "d", "015-AC10: 'd' is handed on, got '" & Values_Image (Rest) & "'");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Rest : constant Args.Argument_Access := New_Variadic_Pos ("rest");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, New_Tag (Arity_In => Ari.In_Range (1, 3), Capture => Args.Variadic));
         Root.Add_Argument (App, Rest);
         Assert_Arity_Usage_Error (Root.Run (App, Argv ("--tag a,b c,d")), "015-AC10 --tag a,b c,d");
         Assert (Arity_Param_2 = To_String_Type ("4"), "015-AC10: four values in the one occurrence");
         Assert (String_Args.Value_Count (Rest) = 0, "015-AC10: no word is handed to the positional");
      end;
   end Test_AC10_Variadic_Capture;

   ---------------------------------------------------------------------------
   --  Split_Delimited and Field_Count_Up_To: the truncation bound (KI-046 L2)
   ---------------------------------------------------------------------------

   type Count_List is array (Positive range <>) of Positive;

   --  The text of Count fields "a,a,...,a" (Count >= 1): field K is at code
   --  point 2 * K - 1.
   function Csv (Count : Positive) return String_Type is
      Text : String (1 .. 2 * Count - 1) := [others => ','];
   begin
      for I in 1 .. Count loop
         Text (2 * I - 1) := 'a';
      end loop;
      return +Text;
   end Csv;

   --  Number of fields kept by a split.
   function Kept (Pieces : Ari.Delimited_Split) return Natural
   is (Natural (Ari.Delimited_Field_Vectors.Length (Pieces.Fields)));

   --  Keeps the first Limit fields, reports the truncation, and
   --  Field_Count_Up_To agrees with the kept count.
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-030)
   procedure Test_Split_Limit_Keeps_First_Fields (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
      Comma  : constant String_Type := To_String_Type (",");
      Pieces : Ari.Delimited_Split;
   begin
      Pieces := Split_Text (+"a,b,c", Comma, 2);
      Assert (Kept (Pieces) = 2 and then Pieces.Truncated, "054: 'a,b,c' limit 2 keeps 2 and truncates");
      Assert
        (Text_Of_Field (Ari.Delimited_Field_Vectors.Element (Pieces.Fields, 2)) = To_String_Type ("b"),
         "054: the second kept field is 'b'");

      Pieces := Split_Text (+"a,b", Comma, 2);
      Assert (Kept (Pieces) = 2 and then not Pieces.Truncated, "054: 'a,b' limit 2 keeps 2, no truncation");

      Pieces := Split_Text (+"a,b,c", Empty_String, 1);
      Assert
        (Kept (Pieces) = 1
         and then not Pieces.Truncated
         and then Text_Of_Field (Ari.Delimited_Field_Vectors.Element (Pieces.Fields, 1)) = To_String_Type ("a,b,c"),
         "015: no delimiter set gives one field, Raw, no truncation");

      Assert (Count_Text (+"a,b,c,d", Comma, 2) = 2, "054: count capped at the limit");
      Assert (Count_Text (+"a,b", Comma, 5) = 2, "054: count below the limit is exact");
      Assert (Count_Text (+"a,,,", Comma, 3) = 3, "054: 'a,,,' (4 fields) capped at 3");
      Assert (Count_Text (Empty_String, Comma, 4) = 1, "054: '' counts one field");
      Assert (Count_Text (+"a,b,c", Empty_String, 4) = 1, "015: no delimiter set counts one field");
   end Test_Split_Limit_Keeps_First_Fields;

   --  For every limit L in the list and counts L - 1, L, L + 1, 2 * L + 3:
   --  the kept count is min (count, L), Truncated exactly when count > L,
   --  Field_Count_Up_To returns the same count, and the last kept field
   --  has its own code-point span.
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-030)
   procedure Test_Split_Limit_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
      Comma  : constant String_Type := To_String_Type (",");
      Limits : constant Count_List := [2, 3, 65, 513];
   begin
      for Limit of Limits loop
         declare
            Counts : constant Count_List := [Limit - 1, Limit, Limit + 1, 2 * Limit + 3];
         begin
            for Count of Counts loop
               declare
                  Raw    : constant String_Type := Csv (Count);
                  Pieces : constant Ari.Delimited_Split := Split_Text (Raw, Comma, Limit);
                  Expect : constant Natural := (if Count < Limit then Count else Limit);
               begin
                  Assert
                    (Kept (Pieces) = Expect, "054: kept count of" & Count'Image & " fields with limit" & Limit'Image);
                  Assert
                    (Pieces.Truncated = (Count > Limit),
                     "054: truncation of" & Count'Image & " fields with limit" & Limit'Image);
                  Assert
                    (Count_Text (Raw, Comma, Limit) = Expect,
                     "054: Field_Count_Up_To of" & Count'Image & " fields with limit" & Limit'Image);
                  if Expect > 0 then
                     declare
                        Last : constant Ari.Delimited_Field :=
                          Ari.Delimited_Field_Vectors.Element (Pieces.Fields, Expect);
                     begin
                        Assert
                          (Span_Of_Field (Last).First = 2 * Expect - 1
                           and then Span_Of_Field (Last).Last = 2 * Expect - 1,
                           "015: the last kept field of" & Count'Image & " fields spans its own code point");
                     end;
                  end if;
               end;
            end loop;
         end;
      end loop;
   end Test_Split_Limit_Boundaries;

   --  Field_Count_Up_To at the parser's per-occurrence bound (Max_Values = 256):
   --  255, 256 and 257 fields give 255, 256 and 256.
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-024)
   procedure Test_Count_Up_To_Max_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
      Comma : constant String_Type := To_String_Type (",");
   begin
      Assert (Count_Text (Csv (255), Comma, Ari.Max_Values) = 255, "054: 255 fields below the bound");
      Assert (Count_Text (Csv (256), Comma, Ari.Max_Values) = 256, "054: 256 fields at the bound");
      Assert (Count_Text (Csv (257), Comma, Ari.Max_Values) = 256, "054: 257 fields capped at 256");
   end Test_Count_Up_To_Max_Values;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Option_Delimiter_Test) is
      use AUnit.Test_Cases;
   begin
      --  Unit: Arity
      Add_Routine
        (T,
         (Test_Field_Count_And_Empty_Fields'Access, AUnit.Format ("015: field count and fields, '' 'a,' ',' 'a,,b'")));
      Add_Routine
        (T, (Test_Field_Delimiter_Sets'Access, AUnit.Format ("015: empty and multi-character delimiter sets")));
      Add_Routine (T, (Test_Field_Spans'Access, AUnit.Format ("015: field span (empty field First > Last)")));
      Add_Routine
        (T,
         (Test_Split_Limit_Keeps_First_Fields'Access,
          AUnit.Format ("054: Split_Delimited keeps the first Limit fields; Field_Count_Up_To")));
      Add_Routine
        (T,
         (Test_Split_Limit_Boundaries'Access,
          AUnit.Format ("054: limit boundaries L-1, L, L+1, 2L+3 (kept count, truncation, spans)")));
      Add_Routine
        (T,
         (Test_Count_Up_To_Max_Values'Access,
          AUnit.Format ("054: Field_Count_Up_To at the Max_Values bound (255, 256, 257)")));
      Add_Routine
        (T, (Test_Field_Non_ASCII_Delimiter'Access, AUnit.Format ("015: non-ASCII delimiter U+00B7, code points")));
      --  Unit: Arguments
      Add_Routine
        (T,
         (Test_Delimiter_Accessors'Access,
          AUnit.Format ("015: Set/Get_Delimiters, Canonical_Delimiter, Word_Capture")));
      Add_Routine
        (T,
         (Test_Canonical_Delimiter_Beyond_Character'Access,
          AUnit.Format ("015: Canonical_Delimiter above Character_Type'Last")));
      Add_Routine (T, (Test_Split_Option_Value'Access, AUnit.Format ("015: Split_Option_Value")));
      Add_Routine
        (T, (Test_Captures_Following_Words'Access, AUnit.Format ("015: Captures_Following_Words, every branch")));
      Add_Routine
        (T, (Test_Consistent_Value_Surface'Access, AUnit.Format ("015: Has_Consistent_Value_Surface (delimiters)")));
      Add_Routine
        (T,
         (Test_Add_Option_Rejects_Inconsistent'Access,
          AUnit.Format ("015: Add_Option precondition rejects an inconsistent option")));
      --  Unit: parser
      Add_Routine
        (T, (Test_Def_Delimiters'Access, AUnit.Format ("015: Def_* Delimiters, Options_Equal compares them")));
      Add_Routine (T, (Test_Parser_Counts_Fields'Access, AUnit.Format ("015-AC10: the variadic loop counts fields")));
      --  Unit: factories
      Add_Routine
        (T,
         (Test_Typed_Generics_Accept_Delimiters'Access,
          AUnit.Format ("015: the six typed generics accept Delimiters / Word_Capture")));
      Add_Routine
        (T,
         (Test_AC6_Delimiters_On_Maximum_One_Rejected'Access,
          AUnit.Format ("015-AC6: delimiters on arity 1 fail the precondition")));
      Add_Routine
        (T,
         (Test_Precondition_Message_Names_The_Fix'Access,
          AUnit.Format ("015: the precondition message names the rule and the fix")));
      Add_Routine
        (T,
         (Test_AC11_Variadic_Without_Delimiters_Rejected'Access,
          AUnit.Format ("015-AC11: Variadic without delimiters fails the precondition")));
      --  Run
      Add_Routine (T, (Test_AC1_Split_On_Every_Delimiter'Access, AUnit.Format ("015-AC1: --tag a,b;c")));
      Add_Routine (T, (Test_AC2_Attached_Forms_Split'Access, AUnit.Format ("015-AC2: --tag=a,b and -ta,b")));
      Add_Routine (T, (Test_AC3_Empty_Field_Kept'Access, AUnit.Format ("015-AC3: --tag a,,b keeps ''")));
      Add_Routine
        (T,
         (Test_AC4_Split_Values_Count_Toward_Arity'Access,
          AUnit.Format ("015-AC4: --pair a,b ok, --pair a,b,c arity error")));
      Add_Routine (T, (Test_AC5_No_Delimiter_No_Split'Access, AUnit.Format ("015-AC5: no delimiter, one value 'a,b'")));
      Add_Routine
        (T, (Test_AC7_Repeatable_Occurrences_Split'Access, AUnit.Format ("015-AC7: --tag a,b --tag c (Repeatable)")));
      Add_Routine
        (T, (Test_AC8_Each_Field_Converted'Access, AUnit.Format ("015-AC8: --port 80,x conversion error on 'x'")));
      Add_Routine
        (T,
         (Test_AC9_One_Word_Hands_On_Next_Word'Access,
          AUnit.Format ("015-AC9: One_Word hands 'c' on (positional / surplus with list hint)")));
      Add_Routine
        (T, (Test_AC10_Variadic_Capture'Access, AUnit.Format ("015-AC10: Variadic capture, In_Range (1, 3)")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Option_Delimiter_Test));
      return Result;
   end Suite;

end Aclida_Option_Delimiter_Tests;
