-------------------------------------------------------------------------------
--  Aclida.Style Color Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-005) @relation(FUNC-STYLE-006) @relation(FUNC-STYLE-007)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Termicap.Downsampling;
with Aclida.Style;

package body Aclida_Style_Color_Tests is

   package Style renames Aclida.Style;

   use type Termicap.Downsampling.Color_Component;
   use type Termicap.Downsampling.Color_Index_256;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Color_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Color_Test_Access is access all Color_Test;

   overriding
   function Name (T : Color_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Color_Test);

   ---------------------------------------------------------------------------
   --  Test Procedures
   ---------------------------------------------------------------------------

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-005: Hex Color Convenience Constructor
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Six_Digit_Lowercase (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Six_Digit_Uppercase (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Three_Digit_Expansion (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Three_Digit_Example_F80 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Missing_Hash_Prefix_Returns_Error (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Wrong_Length_Returns_Error (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Invalid_Digit_Returns_Error (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Black (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_White (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-006: Named 16-Color Convenience Constructors
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-006)
   procedure Test_Named_Colors_Are_Color_Index_16_Subtype (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Color_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Color Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Color_Test) is
   begin
      --  Hex constructor tests
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Six_Digit_Lowercase'Access,
          AUnit.Format ("Hex #rrggbb lowercase parsed correctly"))); --  @relation(FUNC-STYLE-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Six_Digit_Uppercase'Access,
          AUnit.Format ("Hex #RRGGBB uppercase parsed correctly"))); --  @relation(FUNC-STYLE-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Three_Digit_Expansion'Access,
          AUnit.Format ("Hex #RGB expands to #RRGGBB"))); --  @relation(FUNC-STYLE-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Three_Digit_Example_F80'Access,
          AUnit.Format ("Hex #f80 expands to #ff8800"))); --  @relation(FUNC-STYLE-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Missing_Hash_Prefix_Returns_Error'Access,
          AUnit.Format ("Hex without # prefix returns error"))); --  @relation(FUNC-STYLE-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Wrong_Length_Returns_Error'Access,
          AUnit.Format ("Hex with wrong length returns error"))); --  @relation(FUNC-STYLE-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Invalid_Digit_Returns_Error'Access,
          AUnit.Format ("Hex with invalid digit returns error"))); --  @relation(FUNC-STYLE-005)
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Hex_Black'Access, AUnit.Format ("Hex #000000 = black"))); --  @relation(FUNC-STYLE-005)
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Hex_White'Access, AUnit.Format ("Hex #ffffff = white"))); --  @relation(FUNC-STYLE-005)

      --  Named color tests
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Named_Colors_Are_Color_Index_16_Subtype'Access,
          AUnit.Format ("Named colors satisfy Color_Index_16 subtype constraint"))); --  @relation(FUNC-STYLE-006)
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-005 tests
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Six_Digit_Lowercase (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      --  Arrange: a valid lowercase 6-digit hex string "#ff8000"
      Input  : constant String_Type := To_String_Type ("#ff8000");
      --  Act
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      --  Assert: success, R=255, G=128, B=0
      Assert (Style.Hex_Results.Is_Ok (Result), "Hex #ff8000 should succeed");
      declare
         Color : constant Termicap.Downsampling.RGB := Style.Hex_Results.Unwrap (Result);
      begin
         Assert (Color.Red = 255, "Red component should be 255");
         Assert (Color.Green = 128, "Green component should be 128");
         Assert (Color.Blue = 0, "Blue component should be 0");
      end;
   end Test_Hex_Six_Digit_Lowercase;

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Six_Digit_Uppercase (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      --  Arrange: a valid uppercase 6-digit hex string "#FF8000"
      Input  : constant String_Type := To_String_Type ("#FF8000");
      --  Act
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      --  Assert: success, same RGB as lowercase (case-insensitive)
      Assert (Style.Hex_Results.Is_Ok (Result), "Hex #FF8000 should succeed (case-insensitive)");
      declare
         Color : constant Termicap.Downsampling.RGB := Style.Hex_Results.Unwrap (Result);
      begin
         Assert (Color.Red = 255, "Red component should be 255");
         Assert (Color.Green = 128, "Green component should be 128");
         Assert (Color.Blue = 0, "Blue component should be 0");
      end;
   end Test_Hex_Six_Digit_Uppercase;

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Three_Digit_Expansion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      --  Arrange: 3-digit "#abc" should expand to "#aabbcc"
      Input  : constant String_Type := To_String_Type ("#abc");
      --  Act
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      --  Assert: success, R=0xAA=170, G=0xBB=187, B=0xCC=204
      Assert (Style.Hex_Results.Is_Ok (Result), "Hex #abc should succeed");
      declare
         Color : constant Termicap.Downsampling.RGB := Style.Hex_Results.Unwrap (Result);
      begin
         Assert (Color.Red = 170, "Red component of #abc should be 170 (0xAA)");
         Assert (Color.Green = 187, "Green component of #abc should be 187 (0xBB)");
         Assert (Color.Blue = 204, "Blue component of #abc should be 204 (0xCC)");
      end;
   end Test_Hex_Three_Digit_Expansion;

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Three_Digit_Example_F80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      --  Arrange: spec example "#f80" => "#ff8800"
      Input  : constant String_Type := To_String_Type ("#f80");
      --  Act
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      --  Assert: success, R=255, G=136 (0x88), B=0
      Assert (Style.Hex_Results.Is_Ok (Result), "Hex #f80 should succeed");
      declare
         Color : constant Termicap.Downsampling.RGB := Style.Hex_Results.Unwrap (Result);
      begin
         Assert (Color.Red = 255, "Red component of #f80 should be 255");
         Assert (Color.Green = 136, "Green component of #f80 should be 136 (0x88)");
         Assert (Color.Blue = 0, "Blue component of #f80 should be 0");
      end;
   end Test_Hex_Three_Digit_Example_F80;

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Missing_Hash_Prefix_Returns_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      --  Arrange: missing '#' prefix
      Input  : constant String_Type := To_String_Type ("ff8000");
      --  Act
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      --  Assert: error returned (no exception raised)
      Assert (not Style.Hex_Results.Is_Ok (Result), "Hex without # prefix should return error");
   end Test_Hex_Missing_Hash_Prefix_Returns_Error;

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Wrong_Length_Returns_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      --  Arrange: wrong length (5 chars)
      Input  : constant String_Type := To_String_Type ("#ff800");
      --  Act
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      --  Assert: error returned
      Assert (not Style.Hex_Results.Is_Ok (Result), "Hex with wrong length should return error");
   end Test_Hex_Wrong_Length_Returns_Error;

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Invalid_Digit_Returns_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      --  Arrange: invalid hex digit 'G'
      Input  : constant String_Type := To_String_Type ("#ffG000");
      --  Act
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      --  Assert: error returned
      Assert (not Style.Hex_Results.Is_Ok (Result), "Hex with invalid digit G should return error");
   end Test_Hex_Invalid_Digit_Returns_Error;

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_Black (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      Input  : constant String_Type := To_String_Type ("#000000");
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      Assert (Style.Hex_Results.Is_Ok (Result), "Hex #000000 should succeed");
      declare
         Color : constant Termicap.Downsampling.RGB := Style.Hex_Results.Unwrap (Result);
      begin
         Assert (Color.Red = 0 and then Color.Green = 0 and then Color.Blue = 0, "Hex #000000 should be RGB (0, 0, 0)");
      end;
   end Test_Hex_Black;

   --  @relation(FUNC-STYLE-005)
   procedure Test_Hex_White (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.1
      pragma Unreferenced (T);
      Input  : constant String_Type := To_String_Type ("#ffffff");
      Result : constant Style.Hex_Result := Style.Hex (Input);
   begin
      Assert (Style.Hex_Results.Is_Ok (Result), "Hex #ffffff should succeed");
      declare
         Color : constant Termicap.Downsampling.RGB := Style.Hex_Results.Unwrap (Result);
      begin
         Assert
           (Color.Red = 255 and then Color.Green = 255 and then Color.Blue = 255,
            "Hex #ffffff should be RGB (255, 255, 255)");
      end;
   end Test_Hex_White;

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-006 tests
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-006)
   procedure Test_Named_Colors_Are_Color_Index_16_Subtype (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.2
      pragma Unreferenced (T);
      --  Color_Index_16 is 0..15; all named colors must be in that range
      Black_Val  : constant Termicap.Downsampling.Color_Index_16 := Style.Black;
      White_Val  : constant Termicap.Downsampling.Color_Index_16 := Style.White;
      Bright_Val : constant Termicap.Downsampling.Color_Index_16 := Style.Bright_White;
   begin
      Assert (Black_Val in Termicap.Downsampling.Color_Index_16, "Black within Color_Index_16 range");
      Assert (White_Val in Termicap.Downsampling.Color_Index_16, "White within Color_Index_16 range");
      Assert (Bright_Val in Termicap.Downsampling.Color_Index_16, "Bright_White within Color_Index_16 range");
   end Test_Named_Colors_Are_Color_Index_16_Subtype;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Color_Test_Access := new Color_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_Color_Tests;
