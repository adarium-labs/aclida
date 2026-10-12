-------------------------------------------------------------------------------
--  Aclida_Unicode_Error_Tests - Format_Error_Color Unicode survival (T8d)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  T8d (ADR-0019): asserts that a CLI_Error message carrying U+2026 and an
--  emoji ZWJ sequence flows byte-for-byte through Format_Error and
--  Format_Error_Color.

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Ada.Strings.Fixed;
with String_Types;     use String_Types;

with Aclida.CLI.Errors; use Aclida.CLI.Errors;

package body Aclida_Unicode_Error_Tests is

   --  UTF-8 byte sequences. See aclida_unicode_help_tests.adb for the
   --  rationale for the byte-by-byte encoding.
   function Ellipsis_Bytes return String
   is (Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#));

   function Emoji_ZWJ_Bytes return String
   is (Character'Val (16#F0#)
       & Character'Val (16#9F#)
       & Character'Val (16#91#)
       & Character'Val (16#A8#)
       & Character'Val (16#E2#)
       & Character'Val (16#80#)
       & Character'Val (16#8D#)
       & Character'Val (16#F0#)
       & Character'Val (16#9F#)
       & Character'Val (16#92#)
       & Character'Val (16#BB#));

   --  Simple substring check on Standard.String (output of Format_Error*).
   function Contains (Haystack, Needle : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Haystack, Needle) > 0;
   end Contains;

   --  Does the active anystrings backend losslessly round-trip the given
   --  UTF-8 byte sequence through String_Type and back via As_UTF_8?
   --
   --  Rationale: not every backend can represent every Unicode scalar.
   --  Notably, wide_string's Character_Type is 16-bit Wide_Character, so
   --  supplementary-plane code points (> U+FFFF) are unrepresentable and
   --  the round-trip is lossy for the emoji ZWJ payload. Assertions that
   --  depend on byte preservation must skip when this returns False;
   --  otherwise they conflate a real bug with a known backend
   --  limitation. The decision is encoded in the runtime behaviour of
   --  the backend's From_UTF_8 + As_UTF_8 pair, so the helper does not
   --  need to know which backend is active.
   function Survives_Round_Trip (Bytes : String) return Boolean is
      R : constant UTF_8_Decode_Result := From_UTF_8 (Bytes);
   begin
      if Is_Ok (R) then
         return As_UTF_8 (Get_Value (R)) = Bytes;
      end if;
      return As_UTF_8 (To_String_Type (Bytes)) = Bytes;
   end Survives_Round_Trip;

   --  Build a CLI_Error carrying the unicode payload in its main message.
   --
   --  Portability:
   --    * On backends whose Character_Type can hold > U+00FF (wide_string,
   --      wide_wide_string, vss, uxstring), From_UTF_8 decodes the bytes
   --      into a single codepoint, so the message carries U+2026 / the
   --      emoji ZWJ codepoints, and As_UTF_8 inside Format_Error*
   --      re-emits the same UTF-8 byte sequence.
   --    * On the standard backend, Character_Type is Latin-1 only and
   --      From_UTF_8 reports a decode error for U+2026. The fallback
   --      uses To_String_Type, which is byte-identity on standard
   --      (FUNC-CONV-001: "storage is UTF-8; emission is byte-identity"),
   --      so the original bytes survive the round-trip.
   function Make_Unicode_Error return CLI_Error is
      Ellipsis_R : constant UTF_8_Decode_Result := From_UTF_8 (Ellipsis_Bytes);
      Emoji_R    : constant UTF_8_Decode_Result := From_UTF_8 (Emoji_ZWJ_Bytes);

      Ellipsis_ST : constant String_Type :=
        (if Is_Ok (Ellipsis_R) then Get_Value (Ellipsis_R) else To_String_Type (Ellipsis_Bytes));

      Emoji_ST : constant String_Type :=
        (if Is_Ok (Emoji_R) then Get_Value (Emoji_R) else To_String_Type (Emoji_ZWJ_Bytes));

      Message : constant String_Type :=
        To_String_Type ("Could not load profile ") & Ellipsis_ST & To_String_Type (" assigned to ") & Emoji_ST;
   begin
      return Make_Error (Parsing_Error, Message);
   end Make_Unicode_Error;

   ---------------------------------------------------------------------------
   --  Test cases
   ---------------------------------------------------------------------------

   type Unicode_Error_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Unicode_Error_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Unicode_Error_Test_Case);

   procedure Test_Plain_Format_Survives (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Color_Format_Survives (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Color_Format_Has_ANSI (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Unicode_Error_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Unicode Error Formatter Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Unicode_Error_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Plain_Format_Survives'Access, AUnit.Format ("U+2026 and emoji ZWJ bytes survive Format_Error")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Color_Format_Survives'Access, AUnit.Format ("U+2026 and emoji ZWJ bytes survive Format_Error_Color")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Color_Format_Has_ANSI'Access,
          AUnit.Format ("Format_Error_Color still emits ANSI escapes (gate intact)")));
   end Register_Tests;

   procedure Test_Plain_Format_Survives (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: legacy Format_Error is not specified by any test-verified LLR (ADR-0019 byte preservation)
      pragma Unreferenced (T);
      Output : constant String := As_UTF_8 (Format_Error (Make_Unicode_Error));
   begin
      if Survives_Round_Trip (Ellipsis_Bytes) then
         Assert (Contains (Output, Ellipsis_Bytes), "Format_Error must preserve the U+2026 byte sequence");
      end if;
      if Survives_Round_Trip (Emoji_ZWJ_Bytes) then
         Assert (Contains (Output, Emoji_ZWJ_Bytes), "Format_Error must preserve the emoji ZWJ byte sequence");
      end if;
   end Test_Plain_Format_Survives;

   procedure Test_Color_Format_Survives (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: legacy Format_Error_Color is not specified by any test-verified LLR
      pragma Unreferenced (T);
      Output : constant String := As_UTF_8 (Format_Error_Color (Make_Unicode_Error));
   begin
      if Survives_Round_Trip (Ellipsis_Bytes) then
         Assert (Contains (Output, Ellipsis_Bytes), "Format_Error_Color must preserve the U+2026 byte sequence");
      end if;
      if Survives_Round_Trip (Emoji_ZWJ_Bytes) then
         Assert (Contains (Output, Emoji_ZWJ_Bytes), "Format_Error_Color must preserve the emoji ZWJ byte sequence");
      end if;
   end Test_Color_Format_Survives;

   procedure Test_Color_Format_Has_ANSI (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: legacy Format_Error_Color ANSI gate is not specified by any test-verified LLR
      pragma Unreferenced (T);
      Output : constant String := As_UTF_8 (Format_Error_Color (Make_Unicode_Error));
      ESC    : constant Character := Character'Val (16#1B#);
   begin
      Assert (Contains (Output, String'(1 => ESC)), "Format_Error_Color must still emit at least one ANSI escape byte");
   end Test_Color_Format_Has_ANSI;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Unicode_Error_Test_Case));
      return Result;
   end Suite;

end Aclida_Unicode_Error_Tests;
