-------------------------------------------------------------------------------
--  Aclida_Delimited_Boundary_Tests - Boundaries of delimited values (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8.Substitution;
with Ada.Containers;
with Ada.Strings.Fixed;
with AUnit.Assertions;
with AUnit.Test_Fixtures;
with AUnit.Test_Caller;
with Aclida.CLI.Arity;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.Parser;
with Aclida.Containers.String_Vectors;
with String_Types; use String_Types;

with Aclida_Parse_Support;

package body Aclida_Delimited_Boundary_Tests is

   use AUnit.Assertions;
   use type Ada.Containers.Count_Type;

   --  The arity layer takes UTF-8 text and gives its fields as UTF-8 (A-U5e-7.2);
   --  these adapters convert the String_Type inputs and read the fields (test-only).
   function Utf8 (Text : String_Type) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Text)));

   function Split_Text
     (Raw : String_Type; Delimiters : String_Type; Limit : Positive) return Aclida.CLI.Arity.Delimited_Split
   is (Aclida.CLI.Arity.Split_Delimited (Utf8 (Raw), Utf8 (Delimiters), Limit));

   function Count_Text (Raw : String_Type; Delimiters : String_Type; Limit : Positive) return Positive
   is (Aclida.CLI.Arity.Field_Count_Up_To (Utf8 (Raw), Utf8 (Delimiters), Limit));

   function Span (Field : Aclida.CLI.Arity.Delimited_Field) return Aclida.CLI.Arity.Field_Span
   is (Aclida.CLI.Arity.Delimited_Fields.Span_Of (Field));

   function Value (Field : Aclida.CLI.Arity.Delimited_Field) return String_Type
   is (To_String_Type (Aclida.CLI.Arity.Delimited_Fields.Value_Of (Field)));

   package Ari renames Aclida.CLI.Arity;
   package AST renames Aclida.CLI.Parsing.AST;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package Par renames Aclida.CLI.Parsing.Parser;
   package SV renames Aclida.Containers.String_Vectors;

   use type AST.AST_Node_Kind;

   type Boundary_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   Comma : constant String_Type := To_String_Type (",");

   --  Max_Values of the continuation tests (the 255, 256, 257 of KI-046 7.3).
   Include_Max : constant Positive := 256;

   type Size_List is array (Positive range <>) of Positive;

   function Min (Left, Right : Natural) return Natural is
   begin
      if Left < Right then
         return Left;
      end if;
      return Right;
   end Min;

   --  "a,a,...,a" with Count fields, each field the single character a.
   function Unit_Fields (Count : Positive) return String_Type is
   begin
      return To_String_Type ("a" & Ada.Strings.Fixed."*" (Count - 1, ",a"));
   end Unit_Fields;

   --  The field counts of the limit boundaries: Total = M, M + 1, M + 2, 2M + 5.
   function Total_At (M : Positive; Index : Positive) return Positive is
   begin
      case Index is
         when 1      =>
            return M;

         when 2      =>
            return M + 1;

         when 3      =>
            return M + 2;

         when others =>
            return 2 * M + 5;
      end case;
   end Total_At;

   Limits : constant array (Positive range 1 .. 4) of Positive := [1, 2, 64, 512];

   --  Count and truncation of the first Limit fields (Limit = M).
   procedure Test_Limit_Boundaries_Count (T : in out Boundary_Test) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
   begin
      for M of Limits loop
         for Index in 1 .. 4 loop
            declare
               Total : constant Positive := Total_At (M, Index);
               Raw   : constant String_Type := Unit_Fields (Total);
               Split : constant Ari.Delimited_Split := Split_Text (Raw, Comma, Limit => M);
               Label : constant String := "M=" & Positive'Image (M) & " Total=" & Positive'Image (Total);
            begin
               Assert
                 (Natural (Ari.Delimited_Field_Vectors.Length (Split.Fields)) = Min (Total, M),
                  Label & ": the first min (Total, M) fields are kept");
               Assert (Split.Truncated = (Total > M), Label & ": Truncated = (Total > Limit)");
               Assert
                 (Count_Text (Raw, Comma, M) = Min (Total, M), Label & ": Field_Count_Up_To agrees with the split");
            end;
         end loop;
      end loop;
   end Test_Limit_Boundaries_Count;

   --  Field I of an unlimited split of Unit_Fields: the value a, the span
   --  (2I - 1, 2I - 1) in code points.  Checked at 1, M, M + 1 and M + 2.
   procedure Test_Limit_Boundaries_Spans (T : in out Boundary_Test) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
   begin
      for M of Limits loop
         for Index in 1 .. 4 loop
            declare
               Total  : constant Positive := Total_At (M, Index);
               Split  : constant Ari.Delimited_Split := Split_Text (Unit_Fields (Total), Comma, Limit => Positive'Last);
               Probes : constant array (1 .. 4) of Positive := [1, M, M + 1, M + 2];
            begin
               Assert
                 (Natural (Ari.Delimited_Field_Vectors.Length (Split.Fields)) = Total,
                  "unlimited split keeps all fields");
               Assert (not Split.Truncated, "unlimited split is not truncated");
               for Probe of Probes loop
                  if Probe <= Total then
                     declare
                        F     : constant Ari.Delimited_Field :=
                          Ari.Delimited_Field_Vectors.Element (Split.Fields, Probe);
                        Label : constant String :=
                          "M="
                          & Positive'Image (M)
                          & " Total="
                          & Positive'Image (Total)
                          & " field"
                          & Positive'Image (Probe);
                     begin
                        Assert (Value (F) = To_String_Type ("a"), Label & ": value is a");
                        Assert (Span (F).First = 2 * Probe - 1, Label & ": span starts at 2I-1");
                        Assert (Span (F).Last = 2 * Probe - 1, Label & ": span ends at 2I-1");
                     end;
                  end if;
               end loop;
            end;
         end loop;
      end loop;
   end Test_Limit_Boundaries_Spans;

   --  No delimiter: one field, Raw itself, its code-point span.  The empty
   --  Raw is one empty field whose span is empty (First > Last).
   procedure Test_Single_Field_Paths (T : in out Boundary_Test) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Raw   : constant String_Type := To_String_Type ("abc");
      Split : constant Ari.Delimited_Split := Split_Text (Raw, Empty_String, Limit => 1);
      Empty : constant Ari.Delimited_Split := Split_Text (Empty_String, Empty_String, Limit => 1);
      Field : constant Ari.Delimited_Field := Ari.Delimited_Field_Vectors.Element (Split.Fields, 1);
      Blank : constant Ari.Delimited_Field := Ari.Delimited_Field_Vectors.Element (Empty.Fields, 1);
   begin
      Assert (Ari.Delimited_Field_Vectors.Length (Split.Fields) = 1, "no delimiter: one field");
      Assert (not Split.Truncated, "no delimiter: not truncated");
      Assert (Value (Field) = Raw, "no delimiter: the field is Raw");
      Assert (Span (Field).First = 1 and then Span (Field).Last = 3, "no delimiter: span is 1 .. 3");
      Assert (Count_Text (Raw, Empty_String, 5) = 1, "no delimiter: count is 1");
      Assert (Ari.Delimited_Field_Vectors.Length (Empty.Fields) = 1, "empty Raw, no delimiter: one field");
      Assert (Value (Blank) = Empty_String, "empty Raw: the field is empty");
      Assert (Span (Blank).First > Span (Blank).Last, "empty Raw: the span is empty");
      Assert (Count_Text (Empty_String, Comma, 5) = 1, "empty Raw with a delimiter: count is 1");
   end Test_Single_Field_Paths;

   --  Consecutive delimiters give an empty field whose span is empty.
   procedure Test_Empty_Field_Span (T : in out Boundary_Test) is
      --@covers llr_8_parse.18
      pragma Unreferenced (T);
      Split  : constant Ari.Delimited_Split := Split_Text (To_String_Type ("a,,b"), Comma, Limit => Positive'Last);
      Middle : constant Ari.Delimited_Field := Ari.Delimited_Field_Vectors.Element (Split.Fields, 2);
      Last   : constant Ari.Delimited_Field := Ari.Delimited_Field_Vectors.Element (Split.Fields, 3);
   begin
      Assert (Ari.Delimited_Field_Vectors.Length (Split.Fields) = 3, "a,,b has three fields");
      Assert (Value (Middle) = Empty_String, "the middle field is empty");
      Assert (Span (Middle).First = 3 and then Span (Middle).Last = 2, "the empty field span is 3 .. 2");
      Assert (Span (Last).First = 4 and then Span (Last).Last = 4, "the last field span is 4 .. 4");
      --  The equality of the fields is the text and the span.
      Assert (Ari.Delimited_Fields."=" (Middle, Middle), "a field equals itself");
      Assert (not Ari.Delimited_Fields."=" (Middle, Last), "other text, other span: not equal");
      declare
         Twin  : constant Ari.Delimited_Split := Split_Text (To_String_Type ("a,a"), Comma, Limit => Positive'Last);
         First : constant Ari.Delimited_Field := Ari.Delimited_Field_Vectors.Element (Twin.Fields, 1);
         Next  : constant Ari.Delimited_Field := Ari.Delimited_Field_Vectors.Element (Twin.Fields, 2);
      begin
         Assert (Value (First) = Value (Next), "the two fields hold the same text");
         Assert (not Ari.Delimited_Fields."=" (First, Next), "same text, other span: not equal");
      end;
   end Test_Empty_Field_Span;

   --  Limit 1 keeps the first field and reports the loss.
   procedure Test_Limit_One_Truncated (T : in out Boundary_Test) is
      --@covers llr_8_parse.54
      pragma Unreferenced (T);
      Raw   : constant String_Type := To_String_Type ("a,b");
      Split : constant Ari.Delimited_Split := Split_Text (Raw, Comma, Limit => 1);
   begin
      Assert (Ari.Delimited_Field_Vectors.Length (Split.Fields) = 1, "Limit 1 keeps one field");
      Assert (Split.Truncated, "Limit 1 of two fields is truncated");
      Assert
        (Value (Ari.Delimited_Field_Vectors.Element (Split.Fields, 1)) = To_String_Type ("a"), "the kept field is a");
      Assert (Count_Text (Raw, Comma, 1) = 1, "Field_Count_Up_To (Limit 1) is 1");
   end Test_Limit_One_Truncated;

   --  The Nth option node of a parse tree.
   function Nth_Option (Tree : AST.Parse_Tree; Nth : Positive) return AST.Parsed_Option is
      Seen : Natural := 0;
   begin
      if not AST.Is_Empty (Tree.Nodes) then
         for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
            declare
               Node : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
            begin
               if Node.Kind = AST.Node_Option then
                  Seen := Seen + 1;
                  if Seen = Nth then
                     return Node.Option_Data;
                  end if;
               end if;
            end;
         end loop;
      end if;
      Assert (False, "the parse tree has no option node #" & Nth'Image);
      return Aclida_Parse_Support.Make_Opt (To_String_Type ("none"), To_String_Type ("none"));
   end Nth_Option;

   --  One variadic option --include with Max_Values = Include_Max and comma
   --  delimiters, followed by one argv word per entry of Sizes (each word
   --  holds that many fields).  FUNC-PARSE-015 AC10 (the loop guard): before
   --  each word the occurrence is checked against Include_Max, and a word that
   --  starts below it is taken whole, even if it overshoots; a word that starts
   --  at or past it is left to later parsing (a positional).  Nodes is the
   --  number of option nodes of the occurrence, Positionals the number of
   --  words left over.
   procedure Check_Continuation (Sizes : Size_List; Nodes, Positionals : Natural; Label : String) is
      use Par;
      Options : Par.Option_Vector (Par.Max_Options);
      Args    : SV.Vector := SV.Empty_Vector (Sizes'Length + 1);
   begin
      Par.Option_Vectors.Append
        (Options,
         Aclida_Parse_Support.Def_Long_Option
           (To_String_Type ("include"), Is_Variadic => True, Max_Values => Include_Max, Delimiters => Comma));
      SV.Append_String (Args, Aclida.UTF_8.Substitution.To_Well_Formed (("--include")));
      for Size of Sizes loop
         SV.Append_String (Args, Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Unit_Fields (Size))));
      end loop;

      declare
         Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize_Args (Args);
         Result     : Par.Parse_Result;
      begin
         Assert (Lex.Is_Success (Lex_Result), Label & ": tokenization succeeds");
         Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
         Assert (Par.Is_Success (Result), Label & ": the parse succeeds");
         Assert
           (Result.Tree.Option_Count = Nodes,
            Label & ": option nodes" & Natural'Image (Result.Tree.Option_Count) & ", expected" & Natural'Image (Nodes));
         Assert
           (Result.Tree.Argument_Count = Positionals,
            Label
            & ": positionals"
            & Natural'Image (Result.Tree.Argument_Count)
            & ", expected"
            & Natural'Image (Positionals));
         if Nodes >= 2 then
            Assert
              (Nth_Option (Result.Tree, 2).Is_Continuation,
               Label & ": the second value is a continuation of the occurrence");
         end if;
      end;
   end Check_Continuation;

   --  Two words: 255, 256 and 257 fields in total; a third word that starts
   --  at the maximum is a positional.
   procedure Test_Continuation_Two_Tokens (T : in out Boundary_Test) is
      --@covers llr_8_parse.31
      pragma Unreferenced (T);
   begin
      Check_Continuation ([100, 155], 2, 0, "two words, 255 fields");
      Check_Continuation ([128, 128], 2, 0, "two words, 256 fields");
      Check_Continuation ([128, 129], 2, 0, "two words, 257 fields (the second word starts at 128 < 256)");
      Check_Continuation ([128, 128, 1], 2, 1, "three words, 256 then one: the third starts at the maximum");
   end Test_Continuation_Two_Tokens;

   --  Three words: 255, 256 and 257 fields in total.
   procedure Test_Continuation_Three_Tokens (T : in out Boundary_Test) is
      --@covers llr_8_parse.31
      pragma Unreferenced (T);
   begin
      Check_Continuation ([100, 100, 55], 3, 0, "three words, 255 fields");
      Check_Continuation ([100, 100, 56], 3, 0, "three words, 256 fields");
      Check_Continuation ([100, 100, 57], 3, 0, "three words, 257 fields (the third starts at 200 < 256)");
      Check_Continuation ([128, 127, 1], 3, 0, "three words, 256 fields (the third starts at 255 < 256)");
   end Test_Continuation_Three_Tokens;

   package Caller is new AUnit.Test_Caller (Boundary_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  KI-046 7.3 boundary tests; not tied to one LLR (review-verified).
      Result.Add_Test
        (Caller.Create ("7.3: limit boundaries, count and truncation", Test_Limit_Boundaries_Count'Access));
      Result.Add_Test (Caller.Create ("7.3: limit boundaries, field spans", Test_Limit_Boundaries_Spans'Access));
      Result.Add_Test (Caller.Create ("7.3: single-field and empty paths", Test_Single_Field_Paths'Access));
      Result.Add_Test (Caller.Create ("7.3: empty field span", Test_Empty_Field_Span'Access));
      Result.Add_Test (Caller.Create ("7.3: limit one is truncated", Test_Limit_One_Truncated'Access));
      Result.Add_Test
        (Caller.Create ("7.3: continuation over two words (255, 256, 257)", Test_Continuation_Two_Tokens'Access));
      Result.Add_Test
        (Caller.Create ("7.3: continuation over three words (255, 256, 257)", Test_Continuation_Three_Tokens'Access));
      return Result;
   end Suite;

end Aclida_Delimited_Boundary_Tests;
