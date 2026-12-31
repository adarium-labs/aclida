-------------------------------------------------------------------------------
--  Aclida_UTF8_Test_Text_Tests - Latin-1 projection oracle of the test suites
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida_UTF8_Test_Text;

package body Aclida_UTF8_Test_Text_Tests is

   type Test_Text_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Test_Text_Test_Case) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Test_Text_Test_Case);

   procedure Test_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Isolated_Ill_Formed_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Truncated_And_Refused_Sequences (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Byte_Order_Mark_And_Noncharacters (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Offset_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Test_Text_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Latin-1 projection oracle (To_Latin_1)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Test_Text_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Well_Formed'Access, AUnit.Format ("ASCII and Latin-1 scalars project to their octet, others to '?'")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Isolated_Ill_Formed_Octets'Access, AUnit.Format ("an isolated FF or 80 octet gives one '?'")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncated_And_Refused_Sequences'Access,
          AUnit.Format ("a truncated sequence gives one '?', a refused continuation gives one '?' per subpart")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Byte_Order_Mark_And_Noncharacters'Access,
          AUnit.Format ("a leading byte order mark and EF BF BE give '?', not stripped")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Offset_Bounds'Access,
          AUnit.Format ("a text whose bounds do not start at 1 is projected, empty text gives empty")));
   end Register_Tests;

   function Latin_1 (Text : String) return String renames Aclida_UTF8_Test_Text.To_Latin_1;

   procedure Test_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: test-support helper, no LLR
      pragma Unreferenced (T);
   begin
      Assert (Latin_1 ("abc 123") = "abc 123", "ASCII is unchanged");
      Assert
        (Latin_1 (Character'Val (16#C3#) & Character'Val (16#BF#)) = "" & Character'Val (16#FF#), "C3 BF gives FF");
      Assert
        (Latin_1 (Character'Val (16#C3#) & Character'Val (16#A9#)) = "" & Character'Val (16#E9#), "C3 A9 gives E9");
      Assert (Latin_1 (Character'Val (16#C4#) & Character'Val (16#80#)) = "?", "U+0100 is above U+00FF");
      Assert
        (Latin_1 (Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#))
         = "?",
         "a four-octet scalar gives one '?'");
   end Test_Well_Formed;

   procedure Test_Isolated_Ill_Formed_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: test-support helper, no LLR
      pragma Unreferenced (T);
   begin
      Assert (Latin_1 ("" & Character'Val (16#FF#)) = "?", "a lone FF gives one '?'");
      Assert (Latin_1 ("" & Character'Val (16#80#)) = "?", "a lone 80 gives one '?'");
      Assert (Latin_1 ("a" & Character'Val (16#C1#) & "b") = "a?b", "C1 is never a lead octet");
   end Test_Isolated_Ill_Formed_Octets;

   procedure Test_Truncated_And_Refused_Sequences (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: test-support helper, no LLR
      pragma Unreferenced (T);
   begin
      Assert (Latin_1 ("" & Character'Val (16#E2#) & Character'Val (16#82#)) = "?", "E2 82 is one truncated subpart");
      Assert
        (Latin_1 ("" & Character'Val (16#ED#) & Character'Val (16#A0#) & Character'Val (16#80#)) = "???",
         "ED A0 80 (surrogate) gives three '?'");
      Assert
        (Latin_1
           ("" & Character'Val (16#F4#) & Character'Val (16#90#) & Character'Val (16#80#) & Character'Val (16#80#))
         = "????",
         "F4 90 80 80 (above U+10FFFF) gives four '?'");
      Assert (Latin_1 ("" & Character'Val (16#E2#) & "a") = "?a", "the refused octet is not consumed");
   end Test_Truncated_And_Refused_Sequences;

   procedure Test_Byte_Order_Mark_And_Noncharacters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: test-support helper, no LLR
      pragma Unreferenced (T);
      BOM : constant String := "" & Character'Val (16#EF#) & Character'Val (16#BB#) & Character'Val (16#BF#);
   begin
      Assert (Latin_1 (BOM) = "?", "EF BB BF gives one '?'");
      Assert (Latin_1 (BOM & "x") = "?x", "the byte order mark is not stripped");
      Assert
        (Latin_1 ("" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BE#)) = "?",
         "EF BF BE gives '?'");
   end Test_Byte_Order_Mark_And_Noncharacters;

   procedure Test_Offset_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: test-support helper, no LLR
      pragma Unreferenced (T);
      Source : constant String (5 .. 7) := Character'Val (16#C3#) & Character'Val (16#A9#) & Character'Val (16#E2#);
      Empty  : constant String (3 .. 2) := "";
   begin
      Assert (Latin_1 (Source) = Character'Val (16#E9#) & "?", "bounds 5 .. 7 are honoured");
      Assert (Latin_1 (Empty)'Length = 0, "an empty text gives an empty result");
   end Test_Offset_Bounds;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Test_Text_Test_Case));
      return Result;
   end Suite;

end Aclida_UTF8_Test_Text_Tests;
