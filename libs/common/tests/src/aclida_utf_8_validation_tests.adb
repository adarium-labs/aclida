-------------------------------------------------------------------------------
--  Aclida_UTF_8_Validation_Tests - Unit Tests for Aclida.UTF_8.Validation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;        use AUnit.Assertions;
with Aclida.UTF_8;            use Aclida.UTF_8;
with Aclida.UTF_8.Validation; use Aclida.UTF_8.Validation;

package body Aclida_UTF_8_Validation_Tests is

   use AUnit.Test_Cases.Registration;

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;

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

   --  Asserts that Validate (Input) is Ok, and that Is_Well_Formed agrees.
   procedure Check_Ok (Input : String; Label : String);

   procedure Check_Ok (Input : String; Label : String) is
      Result : constant Validation_Result := Validate (Input);
   begin
      Assert (Result.Is_Ok, Label & ": expected Ok");
      Assert (Is_Well_Formed (Input), Label & ": Is_Well_Formed disagrees with Ok");
   end Check_Ok;

   --  Asserts that Validate (Input) fails with Expected_Error at Expected_Offset,
   --  and that Is_Well_Formed is False.
   procedure Check_Error
     (Input           : String;
      Expected_Error  : UTF_8_Decode_Error;
      Expected_Offset : Integer;
      Label           : String);

   procedure Check_Error
     (Input           : String;
      Expected_Error  : UTF_8_Decode_Error;
      Expected_Offset : Integer;
      Label           : String)
   is
      Result : constant Validation_Result := Validate (Input);
   begin
      Assert (not Result.Is_Ok, Label & ": expected an error");
      Assert (not Is_Well_Formed (Input), Label & ": Is_Well_Formed disagrees with the error");
      if not Result.Is_Ok then
         Assert (Result.Error = Expected_Error, Label & ": wrong error class");
         Assert (Result.Offset = Expected_Offset, Label & ": wrong offset");
      end if;
   end Check_Error;

   type Validator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case);

   procedure Test_Well_Formed_Is_Ok (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Truncated (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Overlong (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Surrogate (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Invalid_Lead (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Invalid_Continuation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Offset_Inside_Input (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Lower_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("UTF-8 validator with the offset of the first ill-formed octet");
   end Name;

   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      Register_Routine (T, Test_Well_Formed_Is_Ok'Access, "Well-formed input is Ok");
      Register_Routine (T, Test_Truncated'Access, "A truncated sequence: offset of its lead");
      Register_Routine (T, Test_Overlong'Access, "An overlong encoding: offset of its lead");
      Register_Routine (T, Test_Surrogate'Access, "A surrogate code point: offset of its lead");
      Register_Routine (T, Test_Out_Of_Range'Access, "A scalar above U+10FFFF: offset of its lead");
      Register_Routine (T, Test_Invalid_Lead'Access, "A bare continuation or an invalid lead octet");
      Register_Routine (T, Test_Invalid_Continuation'Access, "An invalid continuation: offset of the lead");
      Register_Routine (T, Test_Offset_Inside_Input'Access, "The offset is the index of the first ill-formed octet");
      Register_Routine (T, Test_Lower_Bound'Access, "The offset is an index of the input, from its lower bound");
   end Register_Tests;

   procedure Test_Well_Formed_Is_Ok (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator verdict agrees with Is_Well_Formed)
      pragma Unreferenced (T);
   begin
      Check_Ok ("", "empty");
      Check_Ok ("abc", "ASCII");
      Check_Ok (Octets ([16#C3#, 16#A9#]), "U+00E9");
      Check_Ok (Octets ([16#E2#, 16#82#, 16#AC#]), "U+20AC");
      Check_Ok (Octets ([16#F0#, 16#9D#, 16#84#, 16#9E#]), "U+1D11E");
      Check_Ok (Octets ([16#ED#, 16#9F#, 16#BF#]), "U+D7FF, just below the surrogates");
      Check_Ok (Octets ([16#EE#, 16#80#, 16#80#]), "U+E000, just above the surrogates");
      Check_Ok (Octets ([16#F4#, 16#8F#, 16#BF#, 16#BF#]), "U+10FFFF");
      Check_Ok (Octets ([16#C2#, 16#80#]), "U+0080, the shortest 2-octet sequence");
   end Test_Well_Formed_Is_Ok;

   procedure Test_Truncated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator: truncated sequence at the end of the input)
      pragma Unreferenced (T);
   begin
      Check_Error (Octets ([16#C3#]), Truncated_Sequence, 1, "C3 alone");
      Check_Error (Octets ([16#E2#, 16#82#]), Truncated_Sequence, 1, "E2 82 at the end");
      Check_Error (Octets ([16#F0#, 16#9D#, 16#84#]), Truncated_Sequence, 1, "F0 9D 84 at the end");
      Check_Error (Octets ([16#61#, 16#E2#, 16#82#]), Truncated_Sequence, 2, "a, then E2 82 at the end");
   end Test_Truncated;

   procedure Test_Overlong (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator: overlong encodings of each length)
      pragma Unreferenced (T);
   begin
      Check_Error (Octets ([16#C0#, 16#80#]), Overlong_Encoding, 1, "C0 80, U+0000 in 2 octets");
      Check_Error (Octets ([16#C1#, 16#BF#]), Overlong_Encoding, 1, "C1 BF, U+007F in 2 octets");
      Check_Error (Octets ([16#E0#, 16#9F#, 16#BF#]), Overlong_Encoding, 1, "E0 9F BF, U+07FF in 3 octets");
      Check_Error (Octets ([16#61#, 16#E0#, 16#80#, 16#80#]), Overlong_Encoding, 2, "a, then E0 80 80");
      Check_Error (Octets ([16#F0#, 16#80#, 16#80#, 16#80#]), Overlong_Encoding, 1, "F0 80 80 80, U+0000 in 4");
      Check_Error (Octets ([16#F0#, 16#8F#, 16#BF#, 16#BF#]), Overlong_Encoding, 1, "F0 8F BF BF, U+FFFF in 4");
   end Test_Overlong;

   procedure Test_Surrogate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator: encoded surrogates)
      pragma Unreferenced (T);
   begin
      Check_Error (Octets ([16#ED#, 16#A0#, 16#80#]), Surrogate_Code_Point, 1, "ED A0 80, U+D800");
      Check_Error (Octets ([16#ED#, 16#BF#, 16#BF#]), Surrogate_Code_Point, 1, "ED BF BF, U+DFFF");
      Check_Error (Octets ([16#61#, 16#ED#, 16#B0#, 16#80#]), Surrogate_Code_Point, 2, "a, then ED B0 80, U+DC00");
   end Test_Surrogate;

   procedure Test_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator: scalars above U+10FFFF)
      pragma Unreferenced (T);
   begin
      Check_Error (Octets ([16#F4#, 16#90#, 16#80#, 16#80#]), Code_Point_Out_Of_Range, 1, "F4 90 80 80, U+110000");
      Check_Error (Octets ([16#F4#, 16#A0#, 16#80#, 16#80#]), Code_Point_Out_Of_Range, 1, "F4 A0 80 80");
   end Test_Out_Of_Range;

   procedure Test_Invalid_Lead (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator: bare continuation octets and lead octets above F4)
      pragma Unreferenced (T);
   begin
      Check_Error (Octets ([16#80#]), Invalid_Lead_Byte, 1, "a bare 80");
      Check_Error (Octets ([16#61#, 16#BF#]), Invalid_Lead_Byte, 2, "a, then a bare BF");
      Check_Error (Octets ([16#F5#, 16#80#, 16#80#, 16#80#]), Invalid_Lead_Byte, 1, "F5 80 80 80");
      Check_Error (Octets ([16#FF#]), Invalid_Lead_Byte, 1, "FF");
   end Test_Invalid_Lead;

   procedure Test_Invalid_Continuation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator: a non-continuation octet where one is expected)
      pragma Unreferenced (T);
   begin
      Check_Error (Octets ([16#C3#, 16#28#]), Invalid_Continuation, 1, "C3 28");
      Check_Error (Octets ([16#E2#, 16#28#, 16#A1#]), Invalid_Continuation, 1, "E2 28 A1");
      Check_Error (Octets ([16#61#, 16#E2#, 16#82#, 16#41#]), Invalid_Continuation, 2, "a, then E2 82 41");
      Check_Error (Octets ([16#F0#, 16#90#, 16#80#, 16#41#]), Invalid_Continuation, 1, "F0 90 80 41");
   end Test_Invalid_Continuation;

   procedure Test_Offset_Inside_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator: offset of the first error after valid sequences)
      pragma Unreferenced (T);
   begin
      --  h, U+00E9, l, then E2 82 at the end: the truncated sequence starts at octet 5.
      Check_Error
        (Octets ([16#68#, 16#C3#, 16#A9#, 16#6C#, 16#E2#, 16#82#]), Truncated_Sequence, 5, "h e-acute l, then E2 82");
   end Test_Offset_Inside_Input;

   procedure Test_Lower_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (validator: offsets are indexes of the input)
      pragma Unreferenced (T);
   begin
      Check_Error (Octets ([16#C3#, 16#28#], First => 3), Invalid_Continuation, 3, "C3 28 at 3..4");
      Check_Error (Octets ([16#61#, 16#80#], First => 10), Invalid_Lead_Byte, 11, "a, bare 80 at 10..11");
      Check_Ok (Octets ([16#E2#, 16#82#, 16#AC#], First => 1_000), "E2 82 AC from 1000");
   end Test_Lower_Bound;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      return Result;
   end Suite;

end Aclida_UTF_8_Validation_Tests;
