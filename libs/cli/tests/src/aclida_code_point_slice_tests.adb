-------------------------------------------------------------------------------
--  Aclida_Code_Point_Slice_Tests - Code-point slices of argv tokens (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with AUnit.Assertions;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with Aclida.CLI.Code_Point_Slice_Test_Seam;

package body Aclida_Code_Point_Slice_Tests is

   use AUnit.Assertions;

   package Enc renames Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
   --  The private unit, through its test seam (tests/src), as Help.Builder.Test_Seam.
   package Slices renames Aclida.CLI.Code_Point_Slice_Test_Seam;

   subtype WWS is Wide_Wide_String;

   type Slice_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  A code point, from its number (the source is ASCII).
   function Cp (Code : Natural) return WWS
   is ([1 => Wide_Wide_Character'Val (Code)]);

   ACUTE : constant WWS := Cp (16#E9#);
   EURO  : constant WWS := Cp (16#20AC#);
   GRIN  : constant WWS := Cp (16#1F600#);
   REPL  : constant WWS := Cp (16#FFFD#);
   BOM   : constant WWS := Cp (16#FEFF#);

   --  The slice of Whole at First .. Last, compared with Expected as code points.
   procedure Check (Label : String; Whole : WWS; First, Last : Natural; Expected : WWS) is
      Actual : constant WWS := Enc.Decode (Slices.Slice (Enc.Encode (Whole), First, Last));
   begin
      Assert (Actual = Expected, Label & ": expected " & Enc.Encode (Expected) & ", got " & Enc.Encode (Actual));
   end Check;

   --  Multibyte text before the range: the code points 3 and 4 are not the
   --  bytes 3 and 4 (a byte slice would cut the euro sign).
   procedure Test_Multibyte_Before_Range (T : in out Slice_Test) is
      --@covers none: the code-point range of a location is stated by the study, section 3.8 (review round 3)
      pragma Unreferenced (T);
      Text : constant WWS := "a" & EURO & "b" & GRIN & "c";
   begin
      Check ("the b after a euro sign", Text, 3, 3, "b");
      Check ("the emoji after a euro sign", Text, 4, 4, GRIN);
      Check ("from the euro sign through the emoji", Text, 2, 4, EURO & "b" & GRIN);
      Check ("the last code point", Text, 5, 5, "c");
   end Test_Multibyte_Before_Range;

   --  A range inside multibyte text (the name of the long option of the root
   --  golden) and a range of replacement characters.
   procedure Test_Multibyte_Inside_Range (T : in out Slice_Test) is
      --@covers none: the code-point range of a location is stated by the study, section 3.8 (review round 3)
      pragma Unreferenced (T);
      Token : constant WWS := "--gr" & Cp (16#F6#) & Cp (16#DF#) & "e=x";
   begin
      Check ("the long option name", Token, 1, 7, "--gr" & Cp (16#F6#) & Cp (16#DF#) & "e");
      Check ("the name without its dashes", Token, 3, 7, "gr" & Cp (16#F6#) & Cp (16#DF#) & "e");
      Check ("a single accented letter", Token, 5, 5, Cp (16#F6#));
      Check ("replacement characters", REPL & REPL & "x", 2, 2, REPL);
   end Test_Multibyte_Inside_Range;

   --  Last past the end is clamped; First = 0 and First past the end give the
   --  whole token; Last below First gives the empty string.
   procedure Test_Clamp_And_Out_Of_Range (T : in out Slice_Test) is
      --@covers none: the code-point range of a location is stated by the study, section 3.8 (review round 3)
      pragma Unreferenced (T);
      Text : constant WWS := "a" & ACUTE & "b";
   begin
      Check ("last past the end is clamped", "a" & ACUTE, 2, 9, ACUTE);
      Check ("first zero gives the whole token", Text, 0, 0, Text);
      Check ("first zero with a range gives the whole token", Text, 0, 2, Text);
      Check ("first past the end gives the whole token", Text, 9, 9, Text);
      Check ("last below first gives the empty string", Text, 2, 1, "");
      Check ("an empty token", "", 1, 1, "");
      Check ("a byte order mark before the range", BOM & "a", 2, 2, "a");
      Check ("a single emoji", GRIN, 1, 1, GRIN);
   end Test_Clamp_And_Out_Of_Range;

   procedure Test_Ascii_Range (T : in out Slice_Test) is
      --@covers none: the code-point range of a location is stated by the study, section 3.8 (review round 3)
      pragma Unreferenced (T);
   begin
      Check ("an ASCII range", "abcdef", 2, 3, "bc");
   end Test_Ascii_Range;

   --  The octets of a slice are the octets between its bounds, byte for byte:
   --  "café ✓" is c a f C3 A9 20 E2 9C 93 (six code points, nine octets).
   procedure Test_Utf_8_Octets_Round_Trip (T : in out Slice_Test) is
      --@covers none: llr_8_parse.68 (octet slice between scalar bounds) is verified by proof only; no test clause
      pragma Unreferenced (T);
      Text             : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Accent_And_Check : constant String :=
        Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Check_Mark       : constant String := Character'Val (16#E2#) & Character'Val (16#9C#) & Character'Val (16#93#);
   begin
      Assert (Slices.Slice (Text, 1, 6) = Text, "the whole token gives its own octets");
      Assert (Slices.Slice (Text, 4, 6) = Accent_And_Check, "the accent through the check mark keeps its octets");
      Assert (Slices.Slice (Text, 6, 6) = Check_Mark, "the check mark alone keeps its three octets");
      Assert
        (Slices.Slice (Text, 4, 4) = Character'Val (16#C3#) & Character'Val (16#A9#),
         "the accent alone keeps its two octets");
   end Test_Utf_8_Octets_Round_Trip;

   --  A token whose last octet sits at Positive'Last: "a", e acute (C3 A9), euro (E2 82 AC), "b".
   procedure Test_High_Index_Bounds (T : in out Slice_Test) is
      --@covers none: index arithmetic at Positive'Last (a token whose last octet is the last index)
      pragma Unreferenced (T);
      Text : constant String (Positive'Last - 6 .. Positive'Last) :=
        "a"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#E2#)
        & Character'Val (16#82#)
        & Character'Val (16#AC#)
        & "b";
   begin
      Assert (Slices.Slice (Text, 4, 4) = "b", "the last code point, ending at Positive'Last");
      Assert (Slices.Slice (Text, 3, 4) = Text (Text'Last - 3 .. Text'Last), "the last two code points");
      Assert (Slices.Slice (Text, 4, 9) = "b", "Last past the end is clamped, the token ends at Positive'Last");
      Assert (Slices.Slice (Text, 1, 4) = Text, "the whole token");
      Assert (Slices.Slice (Text, 0, 4) = Text, "First = 0 keeps the whole token");
      Assert
        (Slices.Slice (Text, 2, 3) = Text (Text'First + 1 .. Text'First + 5), "a range that does not end the token");
      Assert (Slices.Slice (Text, 5, 6) = Text, "First past the end keeps the whole token");
      Assert (Slices.Slice (Text, 4, 3) = "", "Last below First is empty");
   end Test_High_Index_Bounds;

   package Caller is new AUnit.Test_Caller (Slice_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  KI-046 L6: Loc_Text and Token_Text take their slice here.
      Result.Add_Test
        (Caller.Create ("KI-046: code-point slice, multibyte before the range", Test_Multibyte_Before_Range'Access));
      Result.Add_Test
        (Caller.Create ("KI-046: code-point slice, multibyte inside the range", Test_Multibyte_Inside_Range'Access));
      Result.Add_Test
        (Caller.Create ("KI-046: code-point slice, clamp and out of range", Test_Clamp_And_Out_Of_Range'Access));
      Result.Add_Test (Caller.Create ("KI-046: code-point slice, ASCII range", Test_Ascii_Range'Access));
      Result.Add_Test
        (Caller.Create ("KI-046: code-point slice, UTF-8 octets round trip", Test_Utf_8_Octets_Round_Trip'Access));
      Result.Add_Test
        (Caller.Create ("code-point slice, token ending at Positive'Last", Test_High_Index_Bounds'Access));
      return Result;
   end Suite;

end Aclida_Code_Point_Slice_Tests;
