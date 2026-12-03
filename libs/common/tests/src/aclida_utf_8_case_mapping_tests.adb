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

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Case_Mapping_Test_Case));
      return Result;
   end Suite;

end Aclida_UTF_8_Case_Mapping_Tests;
