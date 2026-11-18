-------------------------------------------------------------------------------
--  Conversion_Seam_Gates - KI-046 seam gates G-count and G-work (probe)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Runs only in the ACLIDA_CONVERSION_PROBE=enabled scenario (the library then
--  compiles the probe body of Aclida.CLI.Conversion_Boundary).  It tokenizes
--  one attached "--include=V" argv element and splits its value the way the
--  root command binds an option value (Split_Delimited, Limit = Max_Options + 1
--  = 65), for V of 100 and of 4 000 fields, and reads the conversions recorded
--  through the boundary.
--
--  G-count: the recorded conversion count is the same for both sizes and does
--  not exceed Max_Conversions.  G-work: the recorded code points stay within
--  2 * (code points of the argv element) + 64.  Both are deterministic.
--
--  Exit status 0: every gate passed.  Counts are printed for the record.

with Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Aclida.CLI.Arity;
with Aclida.CLI.Conversion_Probe;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Tokens;
with Aclida.Containers.String_Vectors;
with String_Types; use String_Types;

procedure Conversion_Seam_Gates is

   package Probe renames Aclida.CLI.Conversion_Probe;
   package Lexer renames Aclida.CLI.Parsing.Lexer;
   package Tok renames Aclida.CLI.Parsing.Tokens;
   package SV renames Aclida.Containers.String_Vectors;
   package Arity renames Aclida.CLI.Arity;
   use Ada.Strings.Unbounded;

   --  Max_Options + 1, the limit of the root command's option value binding.
   Split_Limit : constant Positive := 65;

   --  Pieces of the gate: the conversions one attached occurrence may make.
   --  Before L4 the lexer converts the argv element and the two names (3) and
   --  the split converts the value and the delimiters (2); L4 removes the three
   --  lexer conversions, leaving the split's two.
   Max_Conversions : constant Long_Long_Integer := 2;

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

   --  Conversions and code points recorded for one attached occurrence.
   --  Argv_Code_Points receives the code points of the argv element.
   procedure Measure
     (Count            : Positive;
      Conversions      : out Long_Long_Integer;
      Code_Points      : out Long_Long_Integer;
      Argv_Code_Points : out Natural;
      Fields           : out Natural)
   is
      Argv   : constant String := "--include=" & Csv (Count);
      Args   : SV.Vector := SV.Create (2);
      Result : Lexer.Tokenize_Result;
   begin
      SV.Append_String (Args, To_String_Type (Argv));
      Probe.Reset;
      Result := Lexer.Tokenize_Args (Args);
      if not Lexer.Is_Success (Result) then
         Conversions := -1;
         Code_Points := -1;
         Argv_Code_Points := 0;
         Fields := 0;
         return;
      end if;
      declare
         Value : constant String_Type := Tok.Get_Value (Tok.Element (Result.Tokens, 2));
         Split : constant Arity.Delimited_Split :=
           Arity.Split_Delimited (Value, To_String_Type (","), Limit => Split_Limit);
      begin
         Fields := Natural (Arity.Delimited_Field_Vectors.Length (Split.Fields));
      end;
      Conversions := Probe.Conversions;
      Code_Points := Probe.Total_Code_Points;
      Argv_Code_Points := Argv'Length;
   end Measure;

   Small_Count : constant Positive := 100;
   Large_Count : constant Positive := 4_000;

   Small_Conversions, Large_Conversions : Long_Long_Integer;
   Small_Points, Large_Points           : Long_Long_Integer;
   Small_Argv, Large_Argv               : Natural;
   Small_Fields, Large_Fields           : Natural;

begin
   Measure (Small_Count, Small_Conversions, Small_Points, Small_Argv, Small_Fields);
   Measure (Large_Count, Large_Conversions, Large_Points, Large_Argv, Large_Fields);

   Ada.Text_IO.Put_Line ("counts: N=100 conversions=" & Long_Long_Integer'Image (Small_Conversions)
                         & " code_points=" & Long_Long_Integer'Image (Small_Points)
                         & " argv_code_points=" & Natural'Image (Small_Argv)
                         & " fields=" & Natural'Image (Small_Fields));
   Ada.Text_IO.Put_Line ("counts: N=4000 conversions=" & Long_Long_Integer'Image (Large_Conversions)
                         & " code_points=" & Long_Long_Integer'Image (Large_Points)
                         & " argv_code_points=" & Natural'Image (Large_Argv)
                         & " fields=" & Natural'Image (Large_Fields));

   Check (Small_Conversions >= 0 and then Large_Conversions >= 0, "tokenization succeeds for both sizes");
   Check (Small_Fields = Split_Limit and then Large_Fields = Split_Limit,
          "split keeps the first 65 fields (the limit) of 100 and of 4000");
   Check (Small_Conversions = Large_Conversions, "G-count: same conversion count for N=100 and N=4000");
   Check (Small_Conversions <= Max_Conversions and then Large_Conversions <= Max_Conversions,
          "G-count: conversions per occurrence <= Max_Conversions");
   Check
     (Small_Points <= 2 * Long_Long_Integer (Small_Argv) + 64
      and then Large_Points <= 2 * Long_Long_Integer (Large_Argv) + 64,
      "G-work: recorded code points <= 2 * argv code points + 64");

   if Failures = 0 then
      Ada.Text_IO.Put_Line ("seam gates: all passed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
   else
      Ada.Text_IO.Put_Line ("seam gates:" & Natural'Image (Failures) & " failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Conversion_Seam_Gates;
