-------------------------------------------------------------------------------
--  Aclida_Docgen_Unicode_Tests - Unit Tests for Aclida_Docgen.Unicode
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Unicode;

package body Aclida_Docgen_Unicode_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida_Docgen.Unicode;

   ---------------------------------------------------------------------------
   --  Byte-exact UTF-8 fixture sequences (constructed from Character'Val so
   --  the source file itself stays ASCII; the tool emits UTF-8 bytes).
   ---------------------------------------------------------------------------

   --  U+00E9 LATIN SMALL LETTER E WITH ACUTE: C3 A9.
   E_ACUTE : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);

   --  U+4E2D CJK UNIFIED IDEOGRAPH-4E2D: E4 B8 AD.
   CJK : constant String := Character'Val (16#E4#) & Character'Val (16#B8#) & Character'Val (16#AD#);

   --  U+1F600 GRINNING FACE: F0 9F 98 80.
   GRINNING : constant String :=
     Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);

   --  U+1D11E MUSICAL SYMBOL G CLEF: F0 9D 84 9E.
   G_CLEF : constant String :=
     Character'Val (16#F0#) & Character'Val (16#9D#) & Character'Val (16#84#) & Character'Val (16#9E#);

   ---------------------------------------------------------------------------
   --  Test case group: Is_Scalar (surrogate rejection)
   ---------------------------------------------------------------------------

   type Scalar_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Scalar_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Scalar_Test_Case);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Scalar_Accepts_Valid_Domain (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Scalar_Rejects_Surrogates (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Scalar_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Is_Scalar: Unicode scalar domain (surrogates rejected)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Scalar_Test_Case) is
   begin
      Register_Routine
        (T, Test_Scalar_Accepts_Valid_Domain'Access, "Scalar boundaries (0, 0xD7FF, 0xE000, 0xFFFF, astral) accepted");
      Register_Routine
        (T, Test_Scalar_Rejects_Surrogates'Access, "The whole UTF-16 surrogate block D800..DFFF is rejected");
   end Register_Tests;

   procedure Test_Scalar_Accepts_Valid_Domain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Is_Scalar (0), "U+0000 is a scalar");
      Assert (Is_Scalar (16#41#), "ASCII A is a scalar");
      Assert (Is_Scalar (16#D7FF#), "the code point before the surrogate block is a scalar");
      Assert (Is_Scalar (16#E000#), "the code point after the surrogate block is a scalar");
      Assert (Is_Scalar (16#FFFF#), "the BMP top is a scalar");
      Assert (Is_Scalar (16#10000#), "the astral range start is a scalar");
      Assert (Is_Scalar (16#10_FFFF#), "the Unicode maximum is a scalar");
   end Test_Scalar_Accepts_Valid_Domain;

   procedure Test_Scalar_Rejects_Surrogates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (not Is_Scalar (16#D800#), "the surrogate low edge is rejected");
      Assert (not Is_Scalar (16#DBFF#), "a high surrogate is rejected");
      Assert (not Is_Scalar (16#DC00#), "a low surrogate is rejected");
      Assert (not Is_Scalar (16#DFFF#), "the surrogate high edge is rejected");
   end Test_Scalar_Rejects_Surrogates;

   ---------------------------------------------------------------------------
   --  Test case group: Encode (shortest-form UTF-8)
   ---------------------------------------------------------------------------

   type Encode_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Encode_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Encode_Test_Case);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Encode_Ascii_And_Two_Byte (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Encode_Bmp_And_Astral (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Encode_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Encode: shortest-form UTF-8 (1..4 bytes)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Encode_Test_Case) is
   begin
      Register_Routine
        (T, Test_Encode_Ascii_And_Two_Byte'Access, "ASCII -> 1 byte; U+00E9 -> the 2-byte C3 A9 sequence");
      Register_Routine
        (T, Test_Encode_Bmp_And_Astral'Access, "U+4E2D -> 3 bytes; U+1F600 / U+1D11E -> the 4-byte sequences");
   end Register_Tests;

   procedure Test_Encode_Ascii_And_Two_Byte (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Encode (16#41#) = "A", "ASCII A encodes to one byte");
      Assert (Encode (16#00#) = [1 => Character'Val (0)], "U+0000 encodes to one NUL byte");
      Assert (Encode (16#7F#) = [1 => Character'Val (16#7F#)], "U+007F (DEL) is still the one-byte form");
      Assert (Encode (16#00E9#) = E_ACUTE, "U+00E9 encodes to C3 A9");
      Assert
        (Encode (16#0080#) = (Character'Val (16#C2#) & Character'Val (16#80#)),
         "U+0080 is the 2-byte lower edge (never overlong)");
   end Test_Encode_Ascii_And_Two_Byte;

   procedure Test_Encode_Bmp_And_Astral (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Encode (16#4E2D#) = CJK, "U+4E2D encodes to E4 B8 AD");
      Assert (Encode (16#1F600#) = GRINNING, "U+1F600 encodes to F0 9F 98 80");
      Assert (Encode (16#1D11E#) = G_CLEF, "U+1D11E encodes to F0 9D 84 9E");
      Assert (Encode (16#10_FFFF#)'Length = 4, "the Unicode maximum needs four bytes");
   end Test_Encode_Bmp_And_Astral;

   ---------------------------------------------------------------------------
   --  Test case group: Decode_Next (round-trips + malformed input)
   ---------------------------------------------------------------------------

   type Decode_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Decode_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Decode_Test_Case);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Decode_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Decode_Malformed_Is_Not_Ok (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Decode_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Decode_Next: scalar round-trips and malformed sequences");
   end Name;

   overriding
   procedure Register_Tests (T : in out Decode_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Decode_Round_Trips'Access,
         "Encode/Decode_Next round-trips every length; index advances past the scalar");
      Register_Routine
        (T, Test_Decode_Malformed_Is_Not_Ok'Access, "Truncated/overlong/surrogate/stray sequences report Ok = False");
   end Register_Tests;

   procedure Test_Decode_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      procedure Check (Scalar : Code_Point; Context : String) is
         Encoded : constant String := Encode (Scalar);
         Index   : Positive := 1;
         Code    : Code_Point;
         Ok      : Boolean;
      begin
         Decode_Next (Encoded, Index, Code, Ok);
         Assert (Ok, Context & ": the encoded scalar must decode");
         Assert (Code = Scalar, Context & ": the decoded scalar must round-trip");
         Assert (Index = Encoded'Length + 1, Context & ": the index advances past the whole scalar");
      end Check;
   begin
      Check (16#41#, "ASCII");
      Check (16#00E9#, "2-byte");
      Check (16#4E2D#, "3-byte BMP");
      Check (16#1F600#, "4-byte astral");
      Check (16#1D11E#, "4-byte astral (G clef)");
   end Test_Decode_Round_Trips;

   procedure Test_Decode_Malformed_Is_Not_Ok (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      procedure Reject (Bytes : String; Context : String) is
         Index : Positive := 1;
         Code  : Code_Point;
         Ok    : Boolean;
      begin
         Decode_Next (Bytes, Index, Code, Ok);
         Assert (not Ok, Context & ": malformed input must report Ok = False");
      end Reject;
   begin
      Reject ([1 => Character'Val (16#C3#)], "a truncated 2-byte lead");
      Reject (Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#), "a truncated 4-byte sequence");
      Reject (Character'Val (16#C0#) & Character'Val (16#80#), "an overlong 2-byte encoding of NUL");
      Reject
        (Character'Val (16#ED#) & Character'Val (16#A0#) & Character'Val (16#80#),
         "UTF-8 bytes encoding the surrogate U+D800");
      Reject ([1 => Character'Val (16#80#)], "a stray continuation byte");
      Reject ([1 => Character'Val (16#FF#)], "an invalid lead byte");
   end Test_Decode_Malformed_Is_Not_Ok;

   ---------------------------------------------------------------------------
   --  Test case group: Is_Valid_UTF8 (whole-string well-formedness)
   ---------------------------------------------------------------------------

   type Validity_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validity_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validity_Test_Case);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Valid_UTF8_Accepts_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Valid_UTF8_Rejects_Malformed (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Validity_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Is_Valid_UTF8: whole-string well-formedness");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validity_Test_Case) is
   begin
      Register_Routine
        (T, Test_Valid_UTF8_Accepts_Well_Formed'Access, "Empty, ASCII, and every encoded scalar length are valid");
      Register_Routine
        (T, Test_Valid_UTF8_Rejects_Malformed'Access, "Truncated/overlong/surrogate/stray bytes are invalid");
   end Register_Tests;

   procedure Test_Valid_UTF8_Accepts_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Is_Valid_UTF8 (""), "the empty string is valid UTF-8");
      Assert (Is_Valid_UTF8 ("hello world 123"), "pure ASCII is valid UTF-8");
      Assert (Is_Valid_UTF8 (E_ACUTE), "the 2-byte sequence is valid");
      Assert (Is_Valid_UTF8 (CJK), "the 3-byte sequence is valid");
      Assert (Is_Valid_UTF8 (GRINNING), "the 4-byte sequence is valid");
      Assert (Is_Valid_UTF8 ("caf" & E_ACUTE & " " & GRINNING), "mixed ASCII + 2-byte + 4-byte content is valid");
   end Test_Valid_UTF8_Accepts_Well_Formed;

   procedure Test_Valid_UTF8_Rejects_Malformed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (not Is_Valid_UTF8 ([1 => Character'Val (16#C3#)]), "a truncated 2-byte sequence is invalid");
      Assert (not Is_Valid_UTF8 (Character'Val (16#C0#) & Character'Val (16#80#)), "an overlong encoding is invalid");
      Assert
        (not Is_Valid_UTF8 (Character'Val (16#ED#) & Character'Val (16#A0#) & Character'Val (16#80#)),
         "a UTF-8-encoded surrogate is invalid");
      Assert (not Is_Valid_UTF8 ([1 => Character'Val (16#80#)]), "an orphaned continuation byte is invalid");
      Assert (not Is_Valid_UTF8 ([1 => Character'Val (16#FF#)]), "an invalid lead byte is invalid");
   end Test_Valid_UTF8_Rejects_Malformed;

   ---------------------------------------------------------------------------
   --  Test case group: Roff_Image (golden-preserving man image)
   ---------------------------------------------------------------------------

   type Roff_Image_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Roff_Image_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Roff_Image_Test_Case);

   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Roff_Image_Bmp_Zero_Padded (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Roff_Image_Astral_Minimal (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Roff_Image_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Roff_Image: BMP zero-padded to 4, astral minimal-width");
   end Name;

   overriding
   procedure Register_Tests (T : in out Roff_Image_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Roff_Image_Bmp_Zero_Padded'Access,
         "BMP scalars render as \[uXXXX] zero-padded to four lowercase hex digits");
      Register_Routine
        (T,
         Test_Roff_Image_Astral_Minimal'Access,
         "Astral scalars render as \[uXXXXX] with minimal-width lowercase hex");
   end Register_Tests;

   procedure Test_Roff_Image_Bmp_Zero_Padded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Roff_Image (16#00E9#) = "\[u00e9]", "the golden form pins zero-padded lowercase hex (caf\[u00e9])");
      Assert (Roff_Image (16#0080#) = "\[u0080]", "the pinned corpus proves the 4-digit zero-pad (U+0080)");
      Assert (Roff_Image (16#0094#) = "\[u0094]", "U+0094 zero-padded");
      Assert (Roff_Image (16#00E2#) = "\[u00e2]", "U+00E2 zero-padded lowercase");
      Assert (Roff_Image (16#007F#) = "\[u007f]", "DEL is zero-padded too");
      Assert (Roff_Image (16#0041#) = "\[u0041]", "even a printable BMP scalar uses the 4-digit image");
      Assert (Roff_Image (16#FFFF#) = "\[uffff]", "the BMP top is four digits");
   end Test_Roff_Image_Bmp_Zero_Padded;

   procedure Test_Roff_Image_Astral_Minimal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Roff_Image (16#1F600#) = "\[u1f600]", "U+1F600 renders with minimal-width hex (the golden \[u1f600])");
      Assert (Roff_Image (16#1D11E#) = "\[u1d11e]", "U+1D11E renders with minimal-width lowercase hex");
      Assert (Roff_Image (16#10000#) = "\[u10000]", "the astral range start needs five digits");
   end Test_Roff_Image_Astral_Minimal;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Scalar_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Encode_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Decode_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validity_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Roff_Image_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Unicode_Tests;
