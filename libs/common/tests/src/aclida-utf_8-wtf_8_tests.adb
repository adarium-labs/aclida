-------------------------------------------------------------------------------
--  Aclida.UTF_8.WTF_8_Tests - Unit Tests for WTF-8 and the UTF-16 walk
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.UTF_8.WTF_8;
with Aclida.UTF_16_Walk;

package body Aclida.UTF_8.WTF_8_Tests is

   use AUnit.Test_Cases.Registration;

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;
   type Unit_List is array (Positive range <>) of Natural range 0 .. 16#FFFF#;

   --  The String holding the given octets, with lower bound 1.
   function Octets (List : Octet_List) return String;

   --  The Wide_String holding the given code units, with lower bound 1.
   function Units (List : Unit_List) return Wide_String;

   function Octets (List : Octet_List) return String is
      Result : String (1 .. List'Length);
   begin
      for Index in List'Range loop
         Result (Index - List'First + 1) := Character'Val (List (Index));
      end loop;
      return Result;
   end Octets;

   function Units (List : Unit_List) return Wide_String is
      Result : Wide_String (1 .. List'Length);
   begin
      for Index in List'Range loop
         Result (Index - List'First + 1) := Wide_Character'Val (List (Index));
      end loop;
      return Result;
   end Units;

   --  The WTF-8 form of the units is the octets (lower bound 1).
   procedure Check_Encoding (Code_Units : Unit_List; Expected : Octet_List; Label : String);

   procedure Check_Encoding (Code_Units : Unit_List; Expected : Octet_List; Label : String) is
      Encoded : constant String := Aclida.UTF_8.WTF_8.From_UTF_16 (Units (Code_Units));
   begin
      Assert (Encoded = Octets (Expected), Label & ": the WTF-8 octets");
      Assert (Aclida.UTF_8.WTF_8.Is_WTF_8 (Encoded), Label & ": the result is WTF-8");
      Assert (Aclida.UTF_8.WTF_8.To_UTF_16 (Encoded) = Units (Code_Units), Label & ": To_UTF_16 gives the units back");
   end Check_Encoding;

   type WTF_8_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : WTF_8_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out WTF_8_Test_Case);

   procedure Test_Encoding_Exact_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_WTF_8_Cases (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Decoding_Exact_Units (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Round_Trip_Vectors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Walk_Text_And_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_WTF_8_Decision_Cases (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Octets_Before_Scalar_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : WTF_8_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("WTF-8 conversion and UTF-16 walk");
   end Name;

   procedure Register_Tests (T : in out WTF_8_Test_Case) is
   begin
      Register_Routine (T, Test_Encoding_Exact_Octets'Access, "From_UTF_16 gives the exact WTF-8 octets");
      Register_Routine (T, Test_Is_WTF_8_Cases'Access, "Is_WTF_8 accepts WTF-8 and rejects a split pair");
      Register_Routine (T, Test_Decoding_Exact_Units'Access, "To_UTF_16 gives the exact code units");
      Register_Routine (T, Test_Round_Trip_Vectors'Access, "WTF-8 and UTF-16 round trip on the vectors");
      Register_Routine (T, Test_Walk_Text_And_Octets'Access, "The walk gives the text, the count and the octets");
      Register_Routine
        (T, Test_Is_WTF_8_Decision_Cases'Access, "Is_WTF_8 decides each octet and each surrogate pair condition");
      Register_Routine
        (T, Test_Octets_Before_Scalar_Bounds'Access, "Octets_Before stops at the scalar count or at the units");
   end Register_Tests;

   procedure Test_Encoding_Exact_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.74
      pragma Unreferenced (T);
   begin
      Check_Encoding ([1 => 16#D800#], [16#ED#, 16#A0#, 16#80#], "lone high surrogate");
      Check_Encoding ([1 => 16#DC00#], [16#ED#, 16#B0#, 16#80#], "lone low surrogate");
      Check_Encoding ([16#D83D#, 16#DE00#], [16#F0#, 16#9F#, 16#98#, 16#80#], "pair U+1F600");
      Check_Encoding ([1 => 16#00E9#], [16#C3#, 16#A9#], "two-octet BMP");
      Check_Encoding ([1 => 16#20AC#], [16#E2#, 16#82#, 16#AC#], "three-octet BMP");
      Check_Encoding ([1 => 16#0041#], [16#41#], "one-octet ASCII");
      Check_Encoding ([], [], "empty");
      Check_Encoding ([16#0061#, 16#D800#], [16#61#, 16#ED#, 16#A0#, 16#80#], "high isolated at end");
      Check_Encoding ([16#DC00#, 16#0062#], [16#ED#, 16#B0#, 16#80#, 16#62#], "low isolated at head");
      Check_Encoding ([16#D800#, 16#D800#], [16#ED#, 16#A0#, 16#80#, 16#ED#, 16#A0#, 16#80#], "high followed by high");
   end Test_Encoding_Exact_Octets;

   procedure Test_Is_WTF_8_Cases (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.72
      --@covers llr_8_parse.73
      pragma Unreferenced (T);
      use Aclida.UTF_8.WTF_8;
   begin
      Assert (Is_WTF_8 (""), "the empty string is WTF-8");
      Assert (Is_WTF_8 (Octets ([16#ED#, 16#A0#, 16#80#])), "a high surrogate triplet is WTF-8");
      Assert (Is_WTF_8 (Octets ([16#ED#, 16#BF#, 16#BF#])), "the last surrogate triplet is WTF-8");
      Assert (Is_WTF_8 (Octets ([16#C3#, 16#A9#, 16#41#])), "valid UTF-8 is WTF-8");
      Assert (Is_WTF_8 (Octets ([16#F0#, 16#9F#, 16#98#, 16#80#])), "a pair in its four-octet form is WTF-8");
      Assert
        (not Is_WTF_8 (Octets ([16#ED#, 16#A0#, 16#80#, 16#ED#, 16#B0#, 16#80#])),
         "a pair written as two triplets is not WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#C0#, 16#80#])), "an overlong C0 80 is not WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#80#])), "an isolated continuation octet is not WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#C3#])), "a truncated sequence is not WTF-8");
      Assert
        (Is_WTF_8 (Octets ([16#ED#, 16#B0#, 16#80#, 16#ED#, 16#A0#, 16#80#])),
         "a low triplet then a high triplet is WTF-8");
      Assert
        (Is_WTF_8 (Octets ([16#ED#, 16#B0#, 16#80#, 16#ED#, 16#B0#, 16#80#])),
         "two low triplets are WTF-8");
      Assert
        (Is_WTF_8 (Octets ([16#ED#, 16#A0#, 16#80#, 16#41#, 16#ED#, 16#B0#, 16#80#])),
         "a high triplet, ASCII, then a low triplet is WTF-8");
      Assert
        (not Is_WTF_8 (Octets ([16#61#, 16#ED#, 16#A0#, 16#80#, 16#ED#, 16#B0#, 16#80#])),
         "a valid prefix then a high-low pair is not WTF-8");
      Assert
        (not Is_WTF_8 (Octets ([16#C3#, 16#A9#, 16#ED#, 16#A0#, 16#80#, 16#ED#, 16#B0#, 16#80#])),
         "a two-octet character then a high-low pair is not WTF-8");
   end Test_Is_WTF_8_Cases;

   procedure Test_Is_WTF_8_Decision_Cases (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.72
      pragma Unreferenced (T);
      use Aclida.UTF_8.WTF_8;
      High : constant String := Octets ([16#ED#, 16#A0#, 16#80#]);
      Low  : constant String := Octets ([16#ED#, 16#B0#, 16#80#]);
   begin
      --  Every octet is covered by a sequence or by a surrogate triplet (one octet at a time).
      Assert (Is_WTF_8 (Octets ([16#41#])), "one ASCII octet is WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#ED#])), "a lone lead ED is not WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#A0#, 16#80#])), "two continuation octets are not WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#41#, 16#A0#, 16#80#])), "a continuation after ASCII is not WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#ED#, 16#41#, 16#80#])), "ED then ASCII is not WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#ED#, 16#A0#, 16#41#])), "a high lead with a bad third octet is not WTF-8");
      Assert (Is_WTF_8 (Octets ([16#41#, 16#ED#, 16#A0#, 16#80#])), "ASCII then a high triplet is WTF-8");
      Assert (Is_WTF_8 (Low), "a lone low triplet is WTF-8");
      Assert (Is_WTF_8 (Low & High), "a low triplet then a high triplet is WTF-8");
      Assert
        (Is_WTF_8 (Octets ([16#41#, 16#41#, 16#41#, 16#41#, 16#41#, 16#41#, 16#41#])),
         "seven ASCII octets are WTF-8");
      --  No high triplet immediately followed by a low triplet, at any offset.
      Assert (Is_WTF_8 (High & Octets ([16#ED#, 16#9F#, 16#BF#])), "a high triplet then U+D7FF is WTF-8");
      Assert (Is_WTF_8 (High & Octets ([16#41#, 16#41#, 16#41#])), "a high triplet then ASCII is WTF-8");
      Assert (not Is_WTF_8 (High & Low), "a high triplet then a low triplet is not WTF-8");
      Assert (not Is_WTF_8 (Octets ([16#41#]) & High & Low), "a high-low pair after ASCII is not WTF-8");
   end Test_Is_WTF_8_Decision_Cases;

   procedure Test_Octets_Before_Scalar_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.76
      pragma Unreferenced (T);
      --  "a", a surrogate pair (U+1F600, four octets), "b": three scalars, six octets.
      Units : constant Wide_String :=
        [1 => 'a', 2 => Wide_Character'Val (16#D83D#), 3 => Wide_Character'Val (16#DE00#), 4 => 'b'];
   begin
      Assert (Aclida.UTF_16_Walk.Octets_Before (Units, 0) = 0, "no scalar, no octet");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Units, 1) = 1, "the first scalar is one octet");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Units, 2) = 5, "the pair ends at octet 5");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Units, 3) = 6, "the last scalar ends at the raw length");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Units, 4) = 6, "beyond the last scalar, the raw length");
   end Test_Octets_Before_Scalar_Bounds;

   procedure Test_Decoding_Exact_Units (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.71
      pragma Unreferenced (T);
      use Aclida.UTF_8.WTF_8;
   begin
      Assert (To_UTF_16 (Octets ([16#ED#, 16#A0#, 16#80#])) = Units ([1 => 16#D800#]), "ED A0 80 is D800");
      Assert (To_UTF_16 (Octets ([16#ED#, 16#B0#, 16#80#])) = Units ([1 => 16#DC00#]), "ED B0 80 is DC00");
      Assert
        (To_UTF_16 (Octets ([16#F0#, 16#9F#, 16#98#, 16#80#])) = Units ([16#D83D#, 16#DE00#]),
         "F0 9F 98 80 is the pair D83D DE00");
      Assert (To_UTF_16 (Octets ([16#C3#, 16#A9#])) = Units ([1 => 16#00E9#]), "C3 A9 is 00E9");
      Assert (To_UTF_16 ("") = Units ([]), "the empty string gives no unit");
      Assert (To_UTF_16 (Octets ([16#41#])) = Units ([1 => 16#0041#]), "41 is 0041");
   end Test_Decoding_Exact_Units;

   procedure Test_Round_Trip_Vectors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.75
      pragma Unreferenced (T);
      use Aclida.UTF_8.WTF_8;
   begin
      Assert
        (From_UTF_16 (To_UTF_16 (Octets ([16#ED#, 16#A0#, 16#80#]))) = Octets ([16#ED#, 16#A0#, 16#80#]),
         "ED A0 80 round trip");
      Assert
        (From_UTF_16 (To_UTF_16 (Octets ([16#F0#, 16#9F#, 16#98#, 16#80#])))
         = Octets ([16#F0#, 16#9F#, 16#98#, 16#80#]),
         "F0 9F 98 80 round trip");
      Assert
        (From_UTF_16 (To_UTF_16 (Octets ([16#C3#, 16#A9#, 16#41#]))) = Octets ([16#C3#, 16#A9#, 16#41#]),
         "C3 A9 41 round trip");
      Assert
        (From_UTF_16 (To_UTF_16 (Octets ([16#ED#, 16#BF#, 16#BF#]))) = Octets ([16#ED#, 16#BF#, 16#BF#]),
         "ED BF BF round trip");
   end Test_Round_Trip_Vectors;

   procedure Test_Walk_Text_And_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.76
      pragma Unreferenced (T);
      Mixed : constant Wide_String := Units ([16#0061#, 16#D800#, 16#0062#]);
      Pair  : constant Wide_String := Units ([16#D83D#, 16#DE00#]);
      Low   : constant Wide_String := Units ([16#0061#, 16#DC00#, 16#0062#]);
      Wrong : constant Wide_String := Units ([16#DE00#, 16#D83D#, 16#20AC#]);
   begin
      Assert
        (Aclida.UTF_16_Walk.Text (Mixed) = Octets ([16#61#, 16#EF#, 16#BF#, 16#BD#, 16#62#]),
         "a, lone high, b: text is a, U+FFFD, b");
      Assert (Aclida.UTF_16_Walk.Scalar_Count (Mixed) = 3, "three scalars");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Mixed, 0) = 0, "no scalar, no octet");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Mixed, 1) = 1, "a is one octet");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Mixed, 2) = 4, "a and the lone surrogate are four octets");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Mixed, 3) = 5, "the raw length of the units");
      Assert
        (Aclida.UTF_16_Walk.Text (Pair) = Octets ([16#F0#, 16#9F#, 16#98#, 16#80#]), "a pair is its four-octet text");
      Assert (Aclida.UTF_16_Walk.Scalar_Count (Pair) = 1, "a pair is one scalar");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Pair, 1) = 4, "a pair is four raw octets");
      Assert
        (Aclida.UTF_16_Walk.Text (Low) = Octets ([16#61#, 16#EF#, 16#BF#, 16#BD#, 16#62#]),
         "a, lone low, b: text is a, U+FFFD, b");
      Assert (Aclida.UTF_16_Walk.Scalar_Count (Low) = 3, "a lone low surrogate is one scalar");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Low, 1) = 1, "a is one octet, before a lone low surrogate");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Low, 2) = 4, "a and the lone low surrogate are four raw octets");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Low, 3) = 5, "the raw length of the units with a lone low surrogate");
      Assert
        (Aclida.UTF_16_Walk.Text (Wrong)
         = Octets ([16#EF#, 16#BF#, 16#BD#, 16#EF#, 16#BF#, 16#BD#, 16#E2#, 16#82#, 16#AC#]),
         "a low then a high surrogate are two lone ones, then the euro sign");
      Assert (Aclida.UTF_16_Walk.Scalar_Count (Wrong) = 3, "two lone surrogates and the euro sign are three scalars");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Wrong, 2) = 6, "each lone surrogate is three raw octets");
      Assert (Aclida.UTF_16_Walk.Octets_Before (Wrong, 3) = 9, "the euro sign is three raw octets");
   end Test_Walk_Text_And_Octets;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new WTF_8_Test_Case));
      return Result;
   end Suite;

end Aclida.UTF_8.WTF_8_Tests;
