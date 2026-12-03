-------------------------------------------------------------------------------
--  Aclida_UTF_8_Case_Mapping_Tests - Unit Tests for Aclida.UTF_8.Case_Mapping
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;          use AUnit.Assertions;
with Aclida.UTF_8;
with Aclida.UTF_8.Case_Mapping; use Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8.Simple_Case;
with Aclida.UTF_8.UCD_Case_Tables;

package body Aclida_UTF_8_Case_Mapping_Tests is

   use AUnit.Test_Cases.Registration;

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;

   type Code_Point_List is array (Positive range <>) of Natural;

   --  The String holding the given octets, with lower bound First.
   function Octets (List : Octet_List; First : Positive := 1) return String;

   function Octets (List : Octet_List; First : Positive := 1) return String is
      Result : String (First .. First + List'Length - 1);
   begin
      for Index in List'Range loop
         Result (First + Index - List'First) := Character'Val (List (Index));
      end loop;
      return Result;
   end Octets;

   --  The UTF-8 octets of one code point. A test-only encoder: its output is
   --  checked by Test_Encoder_Sanity against octets written by hand.
   function Encode (Code_Point : Natural) return String;

   function Encode (Code_Point : Natural) return String is
   begin
      if Code_Point < 16#80# then
         return [1 => Character'Val (Code_Point)];
      elsif Code_Point < 16#800# then
         return [Character'Val (16#C0# + Code_Point / 16#40#), Character'Val (16#80# + Code_Point mod 16#40#)];
      elsif Code_Point < 16#10000# then
         return
           [Character'Val (16#E0# + Code_Point / 16#1000#),
            Character'Val (16#80# + (Code_Point / 16#40#) mod 16#40#),
            Character'Val (16#80# + Code_Point mod 16#40#)];
      else
         return
           [Character'Val (16#F0# + Code_Point / 16#40000#),
            Character'Val (16#80# + (Code_Point / 16#1000#) mod 16#40#),
            Character'Val (16#80# + (Code_Point / 16#40#) mod 16#40#),
            Character'Val (16#80# + Code_Point mod 16#40#)];
      end if;
   end Encode;

   --  The UTF-8 text of the code points, lower bound 1.
   function Text (Points : Code_Point_List) return String;

   function Text (Points : Code_Point_List) return String is
   begin
      if Points'Length = 0 then
         return "";
      end if;
      return Encode (Points (Points'First)) & Text (Points (Points'First + 1 .. Points'Last));
   end Text;

   --  Equality of two strings, computed at run time: a comparison of two constants
   --  would be folded by the compiler (warning -gnatwc).
   function Same (Left, Right : String) return Boolean;

   function Same (Left, Right : String) return Boolean is
   begin
      return Left = Right;
   end Same;

   --  The octets of S in hexadecimal, for failure messages.
   function Hex (S : String) return String;

   function Hex (S : String) return String is
      Digits_Of : constant String := "0123456789ABCDEF";
      Result    : String (1 .. 3 * S'Length);
   begin
      for Index in S'Range loop
         declare
            Code : constant Natural := Character'Pos (S (Index));
            At_C : constant Positive := 3 * (Index - S'First) + 1;
         begin
            Result (At_C) := Digits_Of (Code / 16 + 1);
            Result (At_C + 1) := Digits_Of (Code mod 16 + 1);
            Result (At_C + 2) := ' ';
         end;
      end loop;
      return Result;
   end Hex;

   --  Asserts that Case_Map (Input, Upper) is Expected, and that Case_Length
   --  predicts its length.
   procedure Expect_Map (Input : String; Expected : String; Upper : Boolean; Label : String);

   procedure Expect_Map (Input : String; Expected : String; Upper : Boolean; Label : String) is
      Result : constant String := Case_Map (Input, Upper);
   begin
      Assert (Result = Expected, Label & ": got [" & Hex (Result) & "], expected [" & Hex (Expected) & "]");
      Assert (Long_Long_Integer (Result'Length) = Case_Length (Input, Upper), Label & ": Case_Length disagrees");
   end Expect_Map;

   type Case_Mapping_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Case_Mapping_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Case_Mapping_Test_Case);

   procedure Test_Encoder_Sanity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shared_Expectations (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Final_Sigma (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ill_Formed_Kept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Overlong_Surrogate_Out_Of_Range_Kept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Mapped_In_Unicode_18_0 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Simple_Lower_Keeps_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unicode_Version (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Decode_Ill_Formed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Simple_Lower_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Simple_Case_Units (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Case_Mapping_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("UTF-8 case mapping (UCD 18.0.0)");
   end Name;

   procedure Register_Tests (T : in out Case_Mapping_Test_Case) is
   begin
      Register_Routine (T, Test_Encoder_Sanity'Access, "The test encoder gives the octets of known code points");
      Register_Routine (T, Test_ASCII'Access, "ASCII is mapped and the empty string maps to itself");
      Register_Routine (T, Test_Shared_Expectations'Access, "Shared expectations: sharp s, dotted I, Greek, Cyrillic");
      Register_Routine (T, Test_Round_Trip'Access, "To_Upper (To_Lower (x)) = x");
      Register_Routine (T, Test_Final_Sigma'Access, "Final_Sigma: word-final, before a space, medial, isolated");
      Register_Routine (T, Test_Ill_Formed_Kept'Access, "Ill-formed octets are kept unchanged");
      Register_Routine
        (T,
         Test_Overlong_Surrogate_Out_Of_Range_Kept'Access,
         "Overlong, surrogate and out-of-range sequences are kept");
      Register_Routine (T, Test_Mapped_In_Unicode_18_0'Access, "Mappings added or changed by UCD 18.0.0");
      Register_Routine (T, Test_Simple_Lower_Keeps_Length'Access, "Simple_Lower keeps the length of the sequence");
      Register_Routine (T, Test_Unicode_Version'Access, "The Unicode version constants are 18.0.0");
      Register_Routine
        (T,
         Test_Decode_Ill_Formed'Access,
         "Decode: ill-formed sequences give U+FFFD with the step the caller resynchronises with");
      Register_Routine
        (T, Test_Simple_Lower_Shapes'Access, "Simple_Lower: empty, several code points, ill-formed octets");
      Register_Routine
        (T,
         Test_Simple_Case_Units'Access,
         "Simple_Case: out-of-range and surrogate values, Final_Sigma context, sizes, full maps");
   end Register_Tests;

   procedure Test_Encoder_Sanity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (test-only encoder; empty run of Decode_Run)
      pragma Unreferenced (T);
   begin
      Assert (Encode (16#41#) = Octets ([16#41#]), "U+0041");
      Assert (Encode (16#E9#) = Octets ([16#C3#, 16#A9#]), "U+00E9");
      Assert (Encode (16#20AC#) = Octets ([16#E2#, 16#82#, 16#AC#]), "U+20AC");
      Assert (Encode (16#1D11E#) = Octets ([16#F0#, 16#9D#, 16#84#, 16#9E#]), "U+1D11E");
      --  The decoding of an empty run is empty: Decode_Run's first branch.
      Assert (Decode_Run ("")'Length = 0, "Decode_Run of the empty string is empty");
   end Test_Encoder_Sanity;

   procedure Test_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (ASCII mapping of the case tables)
      pragma Unreferenced (T);
   begin
      Expect_Map ("Hello, World 123!", "hello, world 123!", Upper => False, Label => "ASCII lower");
      Expect_Map ("Hello, World 123!", "HELLO, WORLD 123!", Upper => True, Label => "ASCII upper");
      Expect_Map ("", "", Upper => False, Label => "empty lower");
      Expect_Map ("", "", Upper => True, Label => "empty upper");
   end Test_ASCII;

   procedure Test_Shared_Expectations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (full and simple mappings of UCD 15.1.0 entries, kept in 18.0.0)
      pragma Unreferenced (T);
   begin
      --  "ECOLE" and "ecole" with an acute accent on the first letter.
      Expect_Map
        (Text ([16#C9#, 16#43#, 16#4F#, 16#4C#, 16#45#]),
         Text ([16#E9#, 16#63#, 16#6F#, 16#6C#, 16#65#]),
         Upper => False,
         Label => "ECOLE lower");
      Expect_Map
        (Text ([16#E9#, 16#63#, 16#6F#, 16#6C#, 16#65#]),
         Text ([16#C9#, 16#43#, 16#4F#, 16#4C#, 16#45#]),
         Upper => True,
         Label => "ecole upper");
      --  Sharp s: the full upper mapping has two code points.
      Expect_Map (Text ([1 => 16#DF#]), Text ([16#53#, 16#53#]), Upper => True, Label => "sharp s upper");
      --  Dotted capital I: the full lower mapping has two code points.
      Expect_Map (Text ([1 => 16#130#]), Text ([16#69#, 16#307#]), Upper => False, Label => "dotted I lower");
      --  Greek and Cyrillic, one code point each.
      Expect_Map
        (Text ([16#391#, 16#392#, 16#393#, 16#394#]),
         Text ([16#3B1#, 16#3B2#, 16#3B3#, 16#3B4#]),
         Upper => False,
         Label => "Greek lower");
      Expect_Map
        (Text ([16#3B1#, 16#3B2#, 16#3B3#, 16#3B4#]),
         Text ([16#391#, 16#392#, 16#393#, 16#394#]),
         Upper => True,
         Label => "Greek upper");
      Expect_Map
        (Text ([16#41F#, 16#420#, 16#418#, 16#412#, 16#415#, 16#422#]),
         Text ([16#43F#, 16#440#, 16#438#, 16#432#, 16#435#, 16#442#]),
         Upper => False,
         Label => "Cyrillic lower");
      --  Deseret, a supplementary-plane letter: four octets on each side.
      Expect_Map (Text ([1 => 16#10400#]), Text ([1 => 16#10428#]), Upper => False, Label => "Deseret lower");
      Expect_Map (Text ([1 => 16#10428#]), Text ([1 => 16#10400#]), Upper => True, Label => "Deseret upper");
   end Test_Shared_Expectations;

   procedure Test_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (round trip of the case mapping)
      pragma Unreferenced (T);
      Input   : constant String := Text ([16#C0#, 16#C9#, 16#CE#]);
      Lowered : constant String := Case_Map (Input, Upper => False);
   begin
      Expect_Map (Input, Text ([16#E0#, 16#E9#, 16#EE#]), Upper => False, Label => "U+00C0 U+00C9 U+00CE lower");
      Assert (Case_Map (Lowered, Upper => True) = Input, "To_Upper (To_Lower (x)) /= x");
   end Test_Round_Trip;

   procedure Test_Final_Sigma (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (Final_Sigma context from Cased and Case_Ignorable)
      pragma Unreferenced (T);
   begin
      --  Odysseus: the last sigma is U+03C2, the others U+03C3.
      Expect_Map
        (Text ([16#39F#, 16#394#, 16#3A5#, 16#3A3#, 16#3A3#, 16#395#, 16#3A5#, 16#3A3#]),
         Text ([16#3BF#, 16#3B4#, 16#3C5#, 16#3C3#, 16#3C3#, 16#3B5#, 16#3C5#, 16#3C2#]),
         Upper => False,
         Label => "Odysseus lower");
      --  Word-final after a cased letter: U+03C2.
      Expect_Map (Text ([16#39F#, 16#3A3#]), Text ([16#3BF#, 16#3C2#]), Upper => False, Label => "word-final");
      --  Followed by a space, which is not cased: U+03C2.
      Expect_Map
        (Text ([16#39F#, 16#3A3#, 16#20#, 16#391#]),
         Text ([16#3BF#, 16#3C2#, 16#20#, 16#3B1#]),
         Upper => False,
         Label => "before space");
      --  Medial: followed by a cased letter, so U+03C3.
      Expect_Map
        (Text ([16#391#, 16#3A3#, 16#391#]), Text ([16#3B1#, 16#3C3#, 16#3B1#]), Upper => False, Label => "medial");
      --  Isolated: no cased letter before it, so U+03C3.
      Expect_Map (Text ([1 => 16#3A3#]), Text ([1 => 16#3C3#]), Upper => False, Label => "isolated");
   end Test_Final_Sigma;

   procedure Test_Ill_Formed_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (case mapping copies the ill-formed sequences it does not map)
      pragma Unreferenced (T);
   begin
      --  C9 C0: C9 starts a two-octet sequence that C0 cannot continue.
      Expect_Map
        (Octets ([16#61#, 16#C9#, 16#C0#, 16#62#]),
         Octets ([16#61#, 16#C9#, 16#C0#, 16#62#]),
         Upper => False,
         Label => "ill-formed kept, lower");
      Expect_Map
        (Octets ([16#61#, 16#C9#, 16#C0#, 16#62#]),
         Octets ([16#41#, 16#C9#, 16#C0#, 16#42#]),
         Upper => True,
         Label => "ill-formed kept, upper");
   end Test_Ill_Formed_Kept;

   procedure Test_Overlong_Surrogate_Out_Of_Range_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (overlong, surrogate and out-of-range sequences are not mapped)
      pragma Unreferenced (T);
   begin
      --  C1 81 is an overlong U+0041: it is not mapped to a.
      Expect_Map (Octets ([16#C1#, 16#81#]), Octets ([16#C1#, 16#81#]), Upper => False, Label => "overlong C1 81");
      Expect_Map
        (Octets ([16#ED#, 16#A0#, 16#80#]),
         Octets ([16#ED#, 16#A0#, 16#80#]),
         Upper => True,
         Label => "surrogate U+D800");
      Expect_Map
        (Octets ([16#F4#, 16#90#, 16#80#, 16#80#]),
         Octets ([16#F4#, 16#90#, 16#80#, 16#80#]),
         Upper => False,
         Label => "U+110000");
   end Test_Overlong_Surrogate_Out_Of_Range_Kept;

   procedure Test_Mapped_In_Unicode_18_0 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (mappings added to the case tables between UCD 15.1.0 and 18.0.0)
      pragma Unreferenced (T);
   begin
      --  U+A7CB (3 octets) lower to U+0264 (2 octets): the length changes.
      Expect_Map (Text ([1 => 16#A7CB#]), Text ([1 => 16#264#]), Upper => False, Label => "A7CB lower");
      --  U+0264 upper to U+A7CB: the length changes the other way.
      Expect_Map (Text ([1 => 16#264#]), Text ([1 => 16#A7CB#]), Upper => True, Label => "0264 upper");
      --  Same length: U+1C89 lower to U+1C8A.
      Expect_Map (Text ([1 => 16#1C89#]), Text ([1 => 16#1C8A#]), Upper => False, Label => "1C89 lower");
      --  Garay, four octets on each side.
      Expect_Map (Text ([1 => 16#10D50#]), Text ([1 => 16#10D70#]), Upper => False, Label => "10D50 lower");
      --  Special upper mapping: U+1DF95 upper to two sharp-s-like code points.
      Expect_Map (Text ([1 => 16#1DF95#]), Text ([16#53#, 16#53#]), Upper => True, Label => "1DF95 upper");
      --  U+019B upper to U+A7DC, and back.
      Expect_Map (Text ([1 => 16#19B#]), Text ([1 => 16#A7DC#]), Upper => True, Label => "019B upper");
      Expect_Map (Text ([1 => 16#A7DC#]), Text ([1 => 16#19B#]), Upper => False, Label => "A7DC lower");
   end Test_Mapped_In_Unicode_18_0;

   procedure Test_Simple_Lower_Keeps_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (simple mapping applied only when the byte length is unchanged)
      pragma Unreferenced (T);
   begin
      --  U+00C9 to U+00E9: both two octets, mapped.
      Assert (Simple_Lower (Text ([1 => 16#C9#])) = Text ([1 => 16#E9#]), "C9 simple lower");
      --  U+A7CB lower is U+0264, two octets against three: kept unchanged.
      Assert
        (Simple_Lower (Text ([1 => 16#A7CB#])) = Text ([1 => 16#A7CB#]),
         "A7CB simple lower is kept: the length would change");
   end Test_Simple_Lower_Keeps_Length;

   procedure Test_Unicode_Version (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (UNICODE_VERSION equals the generated UCD_Version and umwi)
      pragma Unreferenced (T);
   begin
      Assert (Same (Aclida.UTF_8.UNICODE_VERSION, "18.0.0"), "UNICODE_VERSION");
      Assert (Same (Aclida.UTF_8.UCD_Case_Tables.UCD_Version, "18.0.0"), "UCD_Version of the case tables");
   end Test_Unicode_Version;

   procedure Test_Decode_Ill_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (ill-formed sequences decode to U+FFFD and a step)
      pragma Unreferenced (T);

      procedure Expect_Decode (Input : Octet_List; Step : Positive; Label : String) is
         D : constant Decoded := Decode (Octets (Input), 1);
      begin
         Assert (D.Code_Point = 16#FFFD#, Label & ": code point is U+FFFD");
         Assert (D.Step = Step, Label & ": step");
      end Expect_Decode;
   begin
      --  A lead octet with no room for its second octet.
      Expect_Decode ([16#C3#], 1, "C3 at the end");
      --  A 3-octet lead with one octet present, then with the second one not a continuation.
      Expect_Decode ([16#E2#, 16#82#], 1, "E2 82 truncated");
      Expect_Decode ([16#E2#, 16#28#, 16#AC#], 1, "E2 28 AC: second octet not a continuation");
      Expect_Decode ([16#E2#, 16#82#, 16#28#], 1, "E2 82 28: third octet not a continuation");
      --  A surrogate, an overlong 3-octet form (1 octet step), and the same with 4 octets.
      Expect_Decode ([16#ED#, 16#A0#, 16#80#], 3, "ED A0 80: encoded surrogate, replaced, 3 octets");
      Expect_Decode ([16#E0#, 16#80#, 16#80#], 1, "E0 80 80: overlong 3-octet form");
      --  A 4-octet lead with too few octets, with a non-continuation in each position.
      Expect_Decode ([16#F0#, 16#90#, 16#80#], 1, "F0 90 80 truncated");
      Expect_Decode ([16#F0#, 16#28#, 16#80#, 16#80#], 1, "F0 28 80 80: second octet not a continuation");
      Expect_Decode ([16#F0#, 16#90#, 16#28#, 16#80#], 1, "F0 90 28 80: third octet not a continuation");
      Expect_Decode ([16#F0#, 16#90#, 16#80#, 16#28#], 1, "F0 90 80 28: fourth octet not a continuation");
      --  Above U+10FFFF, overlong 4-octet form, and a lead above F4.
      Expect_Decode ([16#F4#, 16#90#, 16#80#, 16#80#], 4, "F4 90 80 80: above U+10FFFF, 4 octets consumed");
      Expect_Decode ([16#F0#, 16#80#, 16#80#, 16#80#], 1, "F0 80 80 80: overlong 4-octet form");
      Expect_Decode ([16#F5#, 16#80#, 16#80#, 16#80#], 1, "F5 80 80 80: lead above F4");
      --  A bare continuation octet and a lead of C0 (always overlong).
      Expect_Decode ([16#80#], 1, "80: bare continuation");
      Expect_Decode ([16#C0#, 16#80#], 1, "C0 80: overlong 2-octet lead");
      --  Sanity: a well-formed 4-octet sequence is decoded, not replaced.
      declare
         D : constant Decoded := Decode (Octets ([16#F0#, 16#9F#, 16#98#, 16#80#]), 1);
      begin
         Assert (D.Code_Point = 16#1F600#, "F0 9F 98 80: code point U+1F600");
         Assert (D.Step = 4, "F0 9F 98 80: step 4");
      end;
   end Test_Decode_Ill_Formed;

   procedure Test_Simple_Lower_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (simple lower case: empty, several code points, ill-formed octets)
      pragma Unreferenced (T);
   begin
      Assert (Simple_Lower ("") = "", "the empty string is returned as it is");
      Assert (Simple_Lower (Text ([16#41#, 16#42#])) = Text ([16#61#, 16#62#]), "AB lower-cases to ab");
      Assert (Simple_Lower (Text ([1 => 16#61#])) = Text ([1 => 16#61#]), "a is unchanged");
      Assert (Simple_Lower (Octets ([16#C3#, 16#28#])) = Octets ([16#C3#, 16#28#]), "ill-formed C3 28 is kept");
   end Test_Simple_Lower_Shapes;

   procedure Test_Simple_Case_Units (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.13 (Simple_Case: scalar checks, Final_Sigma context, sizes, full maps)
      pragma Unreferenced (T);

      package SC renames Aclida.UTF_8.Simple_Case;

      function WWC (Code : Natural) return Wide_Wide_Character
      is (Wide_Wide_Character'Val (Code));

      Upper_Sharp_Dotted : constant SC.Mapping := SC.Map_At ([1 => WWC (16#390#)], 1, Upper => True);
   begin
      --  Values that are not scalar values are returned unchanged.
      Assert (SC.Simple_Lower_Code_Point (16#D800#) = 16#D800#, "surrogate is returned unchanged");
      Assert (SC.Simple_Lower_Code_Point (16#11_0000#) = 16#11_0000#, "value above U+10FFFF is returned unchanged");
      Assert (SC.Simple_Lower_Code_Point (16#41#) = 16#61#, "A lower-cases to a");
      Assert (SC.Lower (WWC (16#C9#)) = WWC (16#E9#), "Lower of C9");
      Assert (SC.Lower (WWC (16#D800#)) = WWC (16#D800#), "Lower of a surrogate");
      Assert (SC.Lower (WWC (16#11_0000#)) = WWC (16#11_0000#), "Lower above U+10FFFF");
      Assert (SC.Is_Valid (""), "the empty run is valid");
      Assert (SC.Is_Valid ([1 => WWC (16#D800#)]), "a surrogate is within U+10FFFF");
      Assert (not SC.Is_Valid ([1 => WWC (16#11_0000#)]), "a value above U+10FFFF is not valid");

      --  A lone surrogate and a value above U+10FFFF map to themselves, one code point.
      declare
         M : constant SC.Mapping := SC.Map_At ([1 => WWC (16#D800#)], 1, Upper => False);
      begin
         Assert (M.Count = 1 and then M.Chars (1) = WWC (16#D800#), "Map_At of a surrogate is the surrogate");
      end;

      --  Final_Sigma: the value above U+10FFFF before the sigma is not cased, so the sigma is medial.
      declare
         M : constant SC.Mapping := SC.Map_At ([WWC (16#11_0000#), WWC (16#3A3#)], 2, Upper => False);
      begin
         Assert (M.Count = 1 and then M.Chars (1) = WWC (16#3C3#), "sigma after an out-of-range value is medial");
      end;

      --  Final_Sigma: a case-ignorable character (U+0301) between a cased letter and the sigma.
      Assert
        (SC.Map_At ([WWC (16#61#), WWC (16#301#), WWC (16#3A3#)], 3, Upper => False).Chars (1) = WWC (16#3C2#),
         "sigma after a cased letter and a combining mark is final");
      --  Final_Sigma: the scan forward skips a case-ignorable character, then finds a cased letter: medial.
      Assert
        (SC.Map_At ([WWC (16#61#), WWC (16#3A3#), WWC (16#301#), WWC (16#62#)], 2, Upper => False).Chars (1)
         = WWC (16#3C3#),
         "sigma before a combining mark and a cased letter is medial");
      --  Final_Sigma: a space after the sigma is not cased: final.
      Assert
        (SC.Map_At ([WWC (16#61#), WWC (16#3A3#), WWC (16#20#)], 2, Upper => False).Chars (1) = WWC (16#3C2#),
         "sigma before a space is final");

      --  A three-code-point upper-case mapping (U+0390).
      Assert (Upper_Sharp_Dotted.Count = 3, "U+0390 upper-cases to three code points");
      Assert
        (Upper_Sharp_Dotted.Chars (1) = WWC (16#399#)
         and then Upper_Sharp_Dotted.Chars (2) = WWC (16#308#)
         and then Upper_Sharp_Dotted.Chars (3) = WWC (16#301#),
         "U+0390 upper-cases to U+0399 U+0308 U+0301");
      Assert (SC.Partial_Size (Upper_Sharp_Dotted, 0, SC.Code_Points) = 0, "Partial_Size of no characters");
      Assert (SC.Partial_Size (Upper_Sharp_Dotted, 1, SC.Code_Points) = 1, "Partial_Size of one code point");
      Assert (SC.Partial_Size (Upper_Sharp_Dotted, 2, SC.Code_Points) = 2, "Partial_Size of two code points");
      Assert (SC.Partial_Size (Upper_Sharp_Dotted, 3, SC.Code_Points) = 3, "Partial_Size of three code points");
      Assert (SC.Partial_Size (Upper_Sharp_Dotted, 2, SC.UTF_8_Bytes) = 4, "Partial_Size of two in UTF-8 bytes");
      Assert (SC.Partial_Size (Upper_Sharp_Dotted, 3, SC.UTF_8_Bytes) = 6, "Partial_Size of three in UTF-8 bytes");
      Assert (SC.Partial_Size (Upper_Sharp_Dotted, 3, SC.UTF_16_Units) = 3, "Partial_Size of three in UTF-16 units");

      --  Units of one code point in each kind: one UTF-16 unit up to U+FFFF, two above.
      Assert (SC.Size_Of (WWC (16#41#), SC.UTF_16_Units) = 1, "A is one UTF-16 unit");
      Assert (SC.Size_Of (WWC (16#1_0400#), SC.UTF_16_Units) = 2, "U+10400 is two UTF-16 units");
      Assert (SC.Size_Of (WWC (16#1_0400#), SC.Code_Points) = 1, "U+10400 is one code point");
      Assert (SC.Size_Of (WWC (16#1_0400#), SC.UTF_8_Bytes) = 4, "U+10400 is four UTF-8 bytes");
      Assert (SC.Size_At ([1 => WWC (16#1_0400#)], 1, False, SC.UTF_16_Units) = 2, "Size_At of U+10400 in UTF-16");
      Assert (SC.Size_At ([1 => WWC (16#41#)], 1, False, SC.UTF_16_Units) = 1, "Size_At of A in UTF-16");

      --  Sizes of whole runs.
      Assert (SC.Mapped_Code_Points ("", False) = 0, "empty run has no code points");
      Assert (SC.Mapped_Code_Points ([1 => WWC (16#130#)], False) = 2, "U+0130 lower-cases to two code points");
      Assert (SC.Mapped_UTF_16_Units ([1 => WWC (16#1_0400#)], False) = 2, "U+10400 lower-cases to two UTF-16 units");
      Assert (SC.Mapped_UTF_16_Units ([1 => WWC (16#41#)], False) = 1, "A lower-cases to one UTF-16 unit");

      --  Full maps: exact content, including the surrogate copied unchanged and an out-of-range value.
      Assert
        (SC.Full_Map ([1 => WWC (16#130#)], False) = [WWC (16#69#), WWC (16#307#)],
         "U+0130 full lower map is i followed by the combining dot");
      Assert
        (SC.Full_Map ([1 => WWC (16#DF#)], True) = [WWC (16#53#), WWC (16#53#)],
         "sharp s full upper map is SS");
      Assert (SC.Full_Map ("", False) = "", "empty run maps to the empty string");
      Assert (SC.Full_Map ([1 => WWC (16#D800#)], False) = [1 => WWC (16#D800#)], "surrogate is copied");
      Assert
        (SC.Full_Map ([WWC (16#41#), WWC (16#11_0000#)], False) = [WWC (16#61#), WWC (16#11_0000#)],
         "value above U+10FFFF is copied");
      Assert
        (SC.Full_Map_UTF_16 ([1 => WWC (16#1_0400#)], False)
         = Wide_String'(Wide_Character'Val (16#D801#), Wide_Character'Val (16#DC28#)),
         "U+10400 lower-cases to the surrogate pair D801 DC28");
      Assert
        (SC.Full_Map_UTF_16 ([1 => WWC (16#41#)], False) = Wide_String'(1 => Wide_Character'Val (16#61#)),
         "A lower-cases to one UTF-16 unit 0061");
   end Test_Simple_Case_Units;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Case_Mapping_Test_Case));
      return Result;
   end Suite;

end Aclida_UTF_8_Case_Mapping_Tests;
