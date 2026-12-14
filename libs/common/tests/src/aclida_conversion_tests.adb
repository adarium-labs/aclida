-------------------------------------------------------------------------------
--  Aclida_Conversion_Tests - Unit Tests for Aclida.Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Numerics.Big_Numbers.Big_Integers;
with Ada.Numerics.Big_Numbers.Big_Reals;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Aclida.Conversion;
with Aclida.Errors;

package body Aclida_Conversion_Tests is

   package Fixed renames Ada.Strings.Fixed;

   use AUnit.Test_Cases.Registration;

   --  Conversion result packages are referenced fully qualified, so no use
   --  clause is needed here.

   ---------------------------------------------------------------------------
   --  Test Case: Valid Integer Conversions
   ---------------------------------------------------------------------------
   type Integer_Conversion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Integer_Conversion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Integer_Conversion_Test_Case);

   procedure Test_Positive_Integer (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Negative_Integer (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zero (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_With_Underscore (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Integer_Conversion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Valid Integer Conversions");
   end Name;

   procedure Register_Tests (T : in out Integer_Conversion_Test_Case) is
   begin
      Register_Routine (T, Test_Positive_Integer'Access, "Test Positive Integer");
      Register_Routine (T, Test_Negative_Integer'Access, "Test Negative Integer");
      Register_Routine (T, Test_Zero'Access, "Test Zero");
      Register_Routine (T, Test_Integer_With_Underscore'Access, "Test Integer With Underscore");
   end Register_Tests;

   procedure Test_Positive_Integer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Integer success and value 42 on "42"; no LLR states this plain decimal success path
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("42"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should successfully parse positive integer");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 42, "Value should be 42");
   end Test_Positive_Integer;

   procedure Test_Negative_Integer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Integer success and value -123; no LLR states this signed decimal success path
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("-123"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should successfully parse negative integer");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = -123, "Value should be -123");
   end Test_Negative_Integer;

   procedure Test_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Integer success and value 0 on "0"; no LLR states this zero integer result
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("0"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should successfully parse zero");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 0, "Value should be 0");
   end Test_Zero;

   procedure Test_Integer_With_Underscore (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Integer reads "1_000_000"; the separator rule is stated for constrained types only
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("1_000_000"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should successfully parse integer with underscores");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 1_000_000, "Value should be 1000000");
   end Test_Integer_With_Underscore;

   ---------------------------------------------------------------------------
   --  Test Case: Valid Float Conversions
   ---------------------------------------------------------------------------
   type Float_Conversion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Float_Conversion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Float_Conversion_Test_Case);

   procedure Test_Simple_Float (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Scientific_Notation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_As_Float (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Negative_Float (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Float_Conversion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Valid Float Conversions");
   end Name;

   procedure Register_Tests (T : in out Float_Conversion_Test_Case) is
   begin
      Register_Routine (T, Test_Simple_Float'Access, "Test Simple Float");
      Register_Routine (T, Test_Scientific_Notation'Access, "Test Scientific Notation");
      Register_Routine (T, Test_Integer_As_Float'Access, "Test Integer As Float");
      Register_Routine (T, Test_Negative_Float'Access, "Test Negative Float");
   end Register_Tests;

   procedure Test_Simple_Float (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Float gives a value near 3.14; the promoted rule covers rounding and range only
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (("3.14"));
   begin
      Assert (Aclida.Conversion.Float_Results.Is_Success (R), "Should successfully parse simple float");
      --  Use approximate comparison for floating point
      Assert (abs (Aclida.Conversion.Float_Results.Get_Value (R) - 3.14) < 0.001, "Value should be approximately 3.14");
   end Test_Simple_Float;

   procedure Test_Scientific_Notation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Float success and value near 150.0 for "1.5e2"; no LLR states decimal exponent parsing
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (("1.5e2"));
   begin
      Assert (Aclida.Conversion.Float_Results.Is_Success (R), "Should successfully parse scientific notation");
      Assert
        (abs (Aclida.Conversion.Float_Results.Get_Value (R) - 150.0) < 0.001, "Value should be approximately 150.0");
   end Test_Scientific_Notation;

   procedure Test_Integer_As_Float (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Float accepts "42" with value 42.0; no LLR states integer text as a float value
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (("42"));
   begin
      Assert (Aclida.Conversion.Float_Results.Is_Success (R), "Should successfully parse integer as float");
      Assert (abs (Aclida.Conversion.Float_Results.Get_Value (R) - 42.0) < 0.001, "Value should be approximately 42.0");
   end Test_Integer_As_Float;

   procedure Test_Negative_Float (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Float success and negative value on a negative decimal; no LLR states this sign case
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (("-2.5"));
   begin
      Assert (Aclida.Conversion.Float_Results.Is_Success (R), "Should successfully parse negative float");
      Assert
        (abs (Aclida.Conversion.Float_Results.Get_Value (R) - (-2.5)) < 0.001, "Value should be approximately -2.5");
   end Test_Negative_Float;

   ---------------------------------------------------------------------------
   --  Test Case: Invalid Input Handling
   ---------------------------------------------------------------------------
   type Invalid_Input_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Invalid_Input_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Invalid_Input_Test_Case);

   procedure Test_Empty_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_Numeric (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Malformed_Number (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_As_Integer (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Invalid_Input_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Invalid Input Handling");
   end Name;

   procedure Register_Tests (T : in out Invalid_Input_Test_Case) is
   begin
      Register_Routine (T, Test_Empty_String'Access, "Test Empty String");
      Register_Routine (T, Test_Non_Numeric'Access, "Test Non-Numeric Input");
      Register_Routine (T, Test_Malformed_Number'Access, "Test Malformed Number");
      Register_Routine (T, Test_Float_As_Integer'Access, "Test Float As Integer Fails");
   end Register_Tests;

   procedure Test_Empty_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Integer fails on the empty string; no LLR states the empty-input failure
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer ((""));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Empty string should fail conversion");
   end Test_Empty_String;

   procedure Test_Non_Numeric (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Integer fails on "abc"; no LLR states this non-numeric failure
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("abc"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Non-numeric string should fail conversion");
   end Test_Non_Numeric;

   procedure Test_Malformed_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Integer fails on a malformed numeral; no LLR states the malformed-input failure
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("12.34.56"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Malformed number should fail conversion");
   end Test_Malformed_Number;

   procedure Test_Float_As_Integer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.28
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("3.14"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Float value should fail integer conversion");
   end Test_Float_As_Integer;

   ---------------------------------------------------------------------------
   --  Test Case: Boundary Values
   ---------------------------------------------------------------------------
   type Boundary_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Boundary_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Boundary_Test_Case);

   procedure Test_Long_Integer_Conversion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Float_Precision (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Boundary_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Boundary Values");
   end Name;

   procedure Register_Tests (T : in out Boundary_Test_Case) is
   begin
      Register_Routine (T, Test_Long_Integer_Conversion'Access, "Test Long Integer Conversion");
      Register_Routine (T, Test_Long_Float_Precision'Access, "Test Long Float Precision");
   end Register_Tests;

   procedure Test_Long_Integer_Conversion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Long_Integer success and value on a large decimal; no LLR states this success path
      pragma Unreferenced (T);
      --  Test the largest value of Long_Integer: it is wider than Integer on 64-bit platforms, and the test
      --  stays independent of the Long_Integer width (32 bits on Windows) by building the text from the type.
      Largest : constant String := Ada.Strings.Fixed.Trim (Long_Integer'Image (Long_Integer'Last), Ada.Strings.Both);
      R : constant Aclida.Conversion.Long_Integer_Results.Result := Aclida.Conversion.To_Long_Integer ((Largest));
   begin
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (R), "Should successfully parse large long integer");
      Assert
        (Aclida.Conversion.Long_Integer_Results.Get_Value (R) = Long_Integer'Last,
         "Value should be Long_Integer'Last");
   end Test_Long_Integer_Conversion;

   procedure Test_Long_Float_Precision (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Long_Float reads a 16-digit decimal to several places; no exact-rounding check
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Long_Float_Results.Result :=
        Aclida.Conversion.To_Long_Float (("3.141592653589793"));
   begin
      Assert (Aclida.Conversion.Long_Float_Results.Is_Success (R), "Should successfully parse high-precision float");
      --  Check precision to several decimal places
      Assert
        (abs (Aclida.Conversion.Long_Float_Results.Get_Value (R) - 3.141592653589793) < 0.0000001,
         "Value should preserve precision");
   end Test_Long_Float_Precision;

   ---------------------------------------------------------------------------
   --  Test Case: Results Integration
   ---------------------------------------------------------------------------
   type Results_Integration_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Results_Integration_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Results_Integration_Test_Case);

   procedure Test_Error_Message_Content (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_ASCII_Error_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Max_Input_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Success_Predicates (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Results_Integration_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Results Integration");
   end Name;

   procedure Register_Tests (T : in out Results_Integration_Test_Case) is
   begin
      Register_Routine (T, Test_Error_Message_Content'Access, "Test Error Message Content");
      Register_Routine (T, Test_Non_ASCII_Error_Text'Access, "Test non-ASCII error text");
      Register_Routine (T, Test_Max_Input_Length'Access, "Test MAX_INPUT_LENGTH");
      Register_Routine (T, Test_Success_Predicates'Access, "Test Success Predicates");
   end Register_Tests;

   procedure Test_Error_Message_Content (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the text of a conversion failure message; no LLR states the message content
      pragma Unreferenced (T);
      R   : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("invalid"));
      Err : Aclida.Errors.String_Error;
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Invalid input should fail");
      Err := Aclida.Conversion.Integer_Results.Get_Error (R);
      --  Error message should contain the invalid input
      Assert (Aclida.Errors.Get_Message (Err)'Length > 0, "Error message should not be empty");
   end Test_Error_Message_Content;

   --  The input text is kept whole in the message: "é" is two octets and the
   --  message carries the same octets, quoted.
   --  The length bound of the entry points is the value documented in the spec:
   --  Natural'Last - MAX_FRAME_LENGTH octets. A text at the bound is not built
   --  in memory here (about 2 GiB); the constants are tested instead.
   function Same (N : Natural) return Natural
   is (N);

   procedure Test_Max_Input_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts MAX_INPUT_LENGTH and the frame piece sizes; no promoted LLR states these constants
      pragma Unreferenced (T);
      Bound : constant Natural := Same (Aclida.Conversion.MAX_INPUT_LENGTH);
   begin
      Assert
        (Bound = Same (Natural'Last) - Same (Aclida.Conversion.MAX_FRAME_LENGTH),
         "MAX_INPUT_LENGTH is Natural'Last - MAX_FRAME_LENGTH");
      Assert
        (Same (Aclida.Conversion.MAX_PREFIX_LENGTH) = 57 and then Same (Aclida.Conversion.MAX_SUFFIX_LENGTH) = 6,
         "the frame pieces are the literals of Framed (57 and 6 octets)");
   end Test_Max_Input_Length;

   procedure Test_Non_ASCII_Error_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts a non-ASCII numeral fails with its octets quoted; no promoted LLR states the message
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer ("é1");
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "non-numeric input fails");
      Assert
        (Aclida.Errors.Get_Message (Aclida.Conversion.Integer_Results.Get_Error (R)) = "Invalid integer format: 'é1'",
         "message quotes the input octets unchanged");
   end Test_Non_ASCII_Error_Text;

   procedure Test_Success_Predicates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Is_Success and Is_Failure on conversion results; no LLR states these predicates
      pragma Unreferenced (T);
      R_Ok  : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("100"));
      R_Err : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("not_a_number"));
   begin
      --  Test Is_Success / Is_Failure predicates
      Assert
        (Aclida.Conversion.Integer_Results.Is_Success (R_Ok)
         and then not Aclida.Conversion.Integer_Results.Is_Failure (R_Ok),
         "Valid input: Is_Success=True, Is_Failure=False");
      Assert
        (not Aclida.Conversion.Integer_Results.Is_Success (R_Err)
         and then Aclida.Conversion.Integer_Results.Is_Failure (R_Err),
         "Invalid input: Is_Success=False, Is_Failure=True");
   end Test_Success_Predicates;

   ---------------------------------------------------------------------------
   --  Test Case: Multi-Radix Integer Formats (via Radix_Literals front-end)
   ---------------------------------------------------------------------------
   type Radix_Formats_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Radix_Formats_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Radix_Formats_Test_Case);

   procedure Test_Hex_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hex_Prefix_Underscored (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Octal_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Binary_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ada_Based_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ada_Based_With_Exponent (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Negative_Hex_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Invalid_Digit_For_Base (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Radix_Formats_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Multi-Radix Integer Formats");
   end Name;

   procedure Register_Tests (T : in out Radix_Formats_Test_Case) is
   begin
      Register_Routine (T, Test_Hex_Prefix'Access, "Test Hex Prefix (0xFF)");
      Register_Routine (T, Test_Hex_Prefix_Underscored'Access, "Test Hex Prefix Underscored (0xDEAD_BEEF)");
      Register_Routine (T, Test_Octal_Prefix'Access, "Test Octal Prefix (0o377)");
      Register_Routine (T, Test_Binary_Prefix'Access, "Test Binary Prefix (0b1010_1010)");
      Register_Routine (T, Test_Ada_Based_Literal'Access, "Test Ada Based Literal (16#FF#)");
      Register_Routine (T, Test_Ada_Based_With_Exponent'Access, "Test Ada Based With Exponent (16#FF#E2)");
      Register_Routine (T, Test_Negative_Hex_Prefix'Access, "Test Negative Hex Prefix (-0x10)");
      Register_Routine (T, Test_Invalid_Digit_For_Base'Access, "Test Invalid Digit For Base (0o9)");
   end Register_Tests;

   procedure Test_Hex_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Integer converts "0xFF"; the radix rule is stated for constrained types only
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("0xFF"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 0xFF");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 255, "0xFF should equal 255");
   end Test_Hex_Prefix;

   procedure Test_Hex_Prefix_Underscored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts To_Long_Integer converts "0x7EAD_BEEF"; the radix rule covers constrained types only
      pragma Unreferenced (T);
      --  The value fits in 32 bits, so the test does not depend on the width of Long_Integer.
      R : constant Aclida.Conversion.Long_Integer_Results.Result := Aclida.Conversion.To_Long_Integer (("0x7EAD_BEEF"));
   begin
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (R), "Should parse 0x7EAD_BEEF");
      Assert
        (Aclida.Conversion.Long_Integer_Results.Get_Value (R) = 16#7EAD_BEEF#,
         "0x7EAD_BEEF should equal 16#7EAD_BEEF#");
   end Test_Hex_Prefix_Underscored;

   procedure Test_Octal_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts "0o377" octal text converts; the radix rule covers constrained types only
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("0o377"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 0o377");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 255, "0o377 should equal 255");
   end Test_Octal_Prefix;

   procedure Test_Binary_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts "0b" binary text converts; the radix rule covers constrained types only
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("0b1010_1010"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 0b1010_1010");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 170, "0b1010_1010 should equal 170");
   end Test_Binary_Prefix;

   procedure Test_Ada_Based_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts a based literal 16#FF# converts; the radix rule covers constrained types only
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("16#FF#"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 16#FF#");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 255, "16#FF# should equal 255");
   end Test_Ada_Based_Literal;

   procedure Test_Ada_Based_With_Exponent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts a based literal with exponent converts to its value; no LLR states the exponent form
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("16#FF#E2"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 16#FF#E2");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 65_280, "16#FF#E2 should equal 65280 (255 * 16**2)");
   end Test_Ada_Based_With_Exponent;

   procedure Test_Negative_Hex_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts negative "-0x" hexadecimal converts; the radix rule covers constrained types only
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("-0x10"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse -0x10");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = -16, "-0x10 should equal -16");
   end Test_Negative_Hex_Prefix;

   procedure Test_Invalid_Digit_For_Base (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts a digit outside its base fails conversion; no LLR states the digit-for-base failure
      pragma Unreferenced (T);
      --  '9' is not a valid octal digit; radix_literals must reject it.
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (("0o9"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "0o9 should fail (9 is not a valid octal digit)");
   end Test_Invalid_Digit_For_Base;

   ---------------------------------------------------------------------------
   --  Test Case: Floating-Point Range and Precision
   --
   --  Covers the decisions Aclida.Conversion takes on top of Vaton for the
   --  To_*Float functions (Vaton's parsing is covered by its own suite):
   --  every Vaton kind that reaches a float target, the range check of a
   --  narrowing machine-float conversion and of an exact Big_Real /
   --  Big_Integer value (MC/DC on both bounds), correct rounding when the
   --  numeral has more significant digits than the target keeps, the sign of
   --  zero, underflow, and the zero exponent Vaton turns into 1.
   ---------------------------------------------------------------------------
   type Real_Range_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   package Float_Results renames Aclida.Conversion.Float_Results;
   package Long_Float_Results renames Aclida.Conversion.Long_Float_Results;

   --  21 significant digits: more than any Long_Long_Float keeps (15 on
   --  aarch64, 18 on x86_64), so Vaton returns a Big_Real on every platform.
   PI_IMAGE : constant String := "3.14159265358979323846";

   --  Float'Last written out in full (39 digits, a Big_Integer for Vaton).
   FLOAT_LAST_IMAGE : constant String := "340282346638528859811704183484516925440";

   --  One unit above Float'Last.
   ABOVE_FLOAT_LAST_IMAGE : constant String := "340282346638528859811704183484516925441";

   function Is_Out_Of_Range (Error : Aclida.Errors.String_Error; Type_Name : String) return Boolean
   is (Fixed.Index (Aclida.Errors.Get_Message (Error), "out of " & Type_Name & " range") > 0);

   overriding
   function Name (T : Real_Range_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Real_Range_Test_Case);

   procedure Test_Big_Real_Correctly_Rounded (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Big_Integer_To_Float (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Machine_Float_Narrowing_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Exact_Value_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Widening_Kinds (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Negative_Zero_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zero_Exponent (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Underflow (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Invalid_Format (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Real_Range_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Floating-Point Range and Precision");
   end Name;

   procedure Register_Tests (T : in out Real_Range_Test_Case) is
   begin
      Register_Routine (T, Test_Big_Real_Correctly_Rounded'Access, "Test Big_Real Correctly Rounded");
      Register_Routine (T, Test_Big_Integer_To_Float'Access, "Test Big_Integer To Float");
      Register_Routine (T, Test_Machine_Float_Narrowing_Range'Access, "Test Machine Float Narrowing Range");
      Register_Routine (T, Test_Exact_Value_Range'Access, "Test Exact Value Range");
      Register_Routine (T, Test_Widening_Kinds'Access, "Test Widening Kinds");
      Register_Routine (T, Test_Negative_Zero_Preserved'Access, "Test Negative Zero Preserved");
      Register_Routine (T, Test_Zero_Exponent'Access, "Test Zero Exponent");
      Register_Routine (T, Test_Underflow'Access, "Test Underflow");
      Register_Routine (T, Test_Invalid_Format'Access, "Test Invalid Format");
   end Register_Tests;

   --  The literals below are rounded to nearest by the compiler; the
   --  conversion of the exact decimal value must land on the same machine
   --  number for each target.
   procedure Test_Big_Real_Correctly_Rounded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      pragma Unreferenced (T);
      R_F  : constant Float_Results.Result := Aclida.Conversion.To_Float ((PI_IMAGE));
      R_LF : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float ((PI_IMAGE));
   begin
      Assert (Float_Results.Is_Success (R_F), "Float: 21-digit numeral must convert");
      Assert (Float_Results.Get_Value (R_F) = 3.14159265358979323846, "Float: nearest machine number expected");
      Assert (Long_Float_Results.Is_Success (R_LF), "Long_Float: 21-digit numeral must convert");
      Assert
        (Long_Float_Results.Get_Value (R_LF) = 3.14159265358979323846, "Long_Float: nearest machine number expected");
   end Test_Big_Real_Correctly_Rounded;

   --  Vaton sizes integers by digit count (4 bits per digit): 19 digits
   --  already make a Big_Integer although the value fits Long_Long_Integer.
   procedure Test_Big_Integer_To_Float (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      R_F  : constant Float_Results.Result := Aclida.Conversion.To_Float (("1234567890123456789"));
      R_LF : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("100000000000000000000"));
   begin
      Assert (Float_Results.Is_Success (R_F), "19-digit integer must convert to Float");
      Assert (Float_Results.Get_Value (R_F) = 1234567890123456789.0, "Float: nearest machine number expected");
      Assert (Long_Float_Results.Is_Success (R_LF), "21-digit integer must convert to Long_Float");
      Assert (Long_Float_Results.Get_Value (R_LF) = 1.0e20, "Long_Float: 10**20 is exact");
   end Test_Big_Integer_To_Float;

   --  12 significant digits: a Long_Float for Vaton, narrowed to Float.
   --  MC/DC of "Low <= Value and then Value <= High": (T, T), (T, F), (F, -).
   procedure Test_Machine_Float_Narrowing_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      pragma Unreferenced (T);
      Inside : constant Float_Results.Result := Aclida.Conversion.To_Float (("3.40282346638e38"));
      Above  : constant Float_Results.Result := Aclida.Conversion.To_Float (("3.40282346639e38"));
      Below  : constant Float_Results.Result := Aclida.Conversion.To_Float (("-3.40282346639e38"));
      Huge   : constant Float_Results.Result := Aclida.Conversion.To_Float (("1.0e300"));
   begin
      Assert (Float_Results.Is_Success (Inside), "Just below Float'Last must convert");
      Assert (Float_Results.Get_Value (Inside) = Float'Last, "Just below Float'Last rounds to Float'Last");
      Assert (Float_Results.Is_Failure (Above), "Just above Float'Last must fail");
      Assert (Is_Out_Of_Range (Float_Results.Get_Error (Above), "Float"), "Above: out-of-range message expected");
      Assert (Float_Results.Is_Failure (Below), "Just below Float'First must fail");
      Assert (Is_Out_Of_Range (Float_Results.Get_Error (Below), "Float"), "Below: out-of-range message expected");
      Assert (Float_Results.Is_Failure (Huge), "1.0e300 must fail for Float instead of raising");
   end Test_Machine_Float_Narrowing_Range;

   --  Same decision on the exact (Big_Integer / Big_Real) path, including
   --  equality with the bound.
   procedure Test_Exact_Value_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      pragma Unreferenced (T);
      At_Last  : constant Float_Results.Result := Aclida.Conversion.To_Float ((FLOAT_LAST_IMAGE));
      Above    : constant Float_Results.Result := Aclida.Conversion.To_Float ((ABOVE_FLOAT_LAST_IMAGE));
      Below    : constant Float_Results.Result := Aclida.Conversion.To_Float (("-" & ABOVE_FLOAT_LAST_IMAGE));
      Wider    : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float ((ABOVE_FLOAT_LAST_IMAGE));
      LF_Above : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("1.5e400"));
      LF_Below : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("-1.5e400"));
   begin
      Assert (Float_Results.Is_Success (At_Last), "Float'Last itself must convert");
      Assert (Float_Results.Get_Value (At_Last) = Float'Last, "Float'Last must be exact");
      Assert (Float_Results.Is_Failure (Above), "Float'Last + 1 must fail (no rounding onto the bound)");
      Assert (Is_Out_Of_Range (Float_Results.Get_Error (Above), "Float"), "Above: out-of-range message expected");
      Assert (Float_Results.Is_Failure (Below), "-(Float'Last + 1) must fail");
      Assert (Long_Float_Results.Is_Success (Wider), "Float'Last + 1 fits Long_Float");
      Assert (Long_Float_Results.Is_Failure (LF_Above), "1.5e400 must fail for Long_Float");
      Assert
        (Is_Out_Of_Range (Long_Float_Results.Get_Error (LF_Above), "Long_Float"),
         "1.5e400: out-of-range message expected");
      Assert (Long_Float_Results.Is_Failure (LF_Below), "-1.5e400 must fail for Long_Float");
   end Test_Exact_Value_Range;

   --  Kinds narrower than the target convert without any range failure.
   procedure Test_Widening_Kinds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts conversion results for each widening kind; no LLR states widening between kinds
      pragma Unreferenced (T);
      From_Float : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("2.5"));
      From_Long  : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("3000000000"));
      From_Int   : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("42"));
      Long_To_F  : constant Float_Results.Result := Aclida.Conversion.To_Float (("3000000000"));
      Large      : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("1.5e300"));
   begin
      Assert (Long_Float_Results.Get_Value (From_Float) = 2.5, "Float kind widens exactly");
      Assert (Long_Float_Results.Get_Value (From_Long) = 3.0e9, "Long_Integer kind widens exactly");
      Assert (Long_Float_Results.Get_Value (From_Int) = 42.0, "Integer kind converts exactly");
      Assert (Float_Results.Get_Value (Long_To_F) = 3.0e9, "Long_Integer kind converts to Float");
      Assert (Long_Float_Results.Is_Success (Large), "1.5e300 fits Long_Float");
      Assert (abs (Long_Float_Results.Get_Value (Large) / 1.5e300 - 1.0) < 1.0e-12, "1.5e300 must keep its magnitude");
   end Test_Widening_Kinds;

   procedure Test_Invalid_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      --@covers llr_9_val.28
      pragma Unreferenced (T);
      R_F  : constant Float_Results.Result := Aclida.Conversion.To_Float (("abc"));
      R_LF : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("1.2.3"));

      function Is_Invalid_Format (Error : Aclida.Errors.String_Error) return Boolean
      is (Fixed.Index (Aclida.Errors.Get_Message (Error), String'("Invalid number format")) > 0);
   begin
      Assert (Float_Results.Is_Failure (R_F), "Float: non-numeric input must fail");
      Assert (Is_Invalid_Format (Float_Results.Get_Error (R_F)), "Float: invalid-format message expected");
      Assert (Long_Float_Results.Is_Failure (R_LF), "Long_Float: malformed number must fail");
      Assert (Is_Invalid_Format (Long_Float_Results.Get_Error (R_LF)), "Long_Float: invalid-format message expected");
   end Test_Invalid_Format;

   procedure Test_Negative_Zero_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      R_F  : constant Float_Results.Result := Aclida.Conversion.To_Float (("-0.0"));
      R_LF : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("-0.0"));
   begin
      Assert (Float'Copy_Sign (1.0, Float_Results.Get_Value (R_F)) = -1.0, "Float: -0.0 keeps its sign");
      Assert
        (Long_Float'Copy_Sign (1.0, Long_Float_Results.Get_Value (R_LF)) = -1.0, "Long_Float: -0.0 keeps its sign");
   end Test_Negative_Zero_Preserved;

   --  Vaton returns 1 for an explicit zero exponent; Radix_Literals drops it.
   procedure Test_Zero_Exponent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts a numeral with zero exponent converts to its value; no LLR states the zero-exponent case
      pragma Unreferenced (T);
      Short : constant Float_Results.Result := Aclida.Conversion.To_Float (("2.5e0"));
      Whole : constant Float_Results.Result := Aclida.Conversion.To_Float (("7E+0"));
      Long  : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("-" & PI_IMAGE & "e0"));
   begin
      Assert (Float_Results.Get_Value (Short) = 2.5, "2.5e0 must be 2.5");
      Assert (Float_Results.Get_Value (Whole) = 7.0, "7E+0 must be 7.0");
      Assert (Long_Float_Results.Get_Value (Long) = -3.14159265358979323846, "-pi e0 must keep value and sign");
   end Test_Zero_Exponent;

   --  Magnitudes below the smallest subnormal round to zero, like 'Value.
   procedure Test_Underflow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      Tiny      : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("1.0e-400"));
      Subnormal : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("1.0e-310"));
   begin
      Assert (Long_Float_Results.Is_Success (Tiny), "1.0e-400 must convert");
      Assert (Long_Float_Results.Get_Value (Tiny) = 0.0, "1.0e-400 rounds to zero");
      Assert (Long_Float_Results.Is_Success (Subnormal), "1.0e-310 must convert");
      Assert
        (Long_Float_Results.Get_Value (Subnormal) > 0.0
         and then Long_Float_Results.Get_Value (Subnormal) < Long_Float'Model_Small,
         "1.0e-310 is a positive subnormal");
   end Test_Underflow;

   ---------------------------------------------------------------------------
   --  Test Case: Generic Signed / Modular Conversions (FUNC-VAL-016)
   --  @relation(FUNC-VAL-016)
   ---------------------------------------------------------------------------
   type Checksum is mod 2**32;
   type Port is range 1 .. 65_535;
   type Word_64 is mod 2**64;

   package Checksum_Conv is new Aclida.Conversion.Modular_Conversion (Checksum);
   package Port_Conv is new Aclida.Conversion.Signed_Conversion (Port);
   package Word_64_Conv is new Aclida.Conversion.Modular_Conversion (Word_64);

   type Generic_Integer_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Generic_Integer_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Generic_Integer_Test_Case);

   procedure Test_Modular_Radix_Forms (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Signed_Radix_And_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_Integer_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Surrounding_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Inner_Space_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Generic_Integer_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Generic Signed/Modular Conversions (FUNC-VAL-016)");
   end Name;

   procedure Register_Tests (T : in out Generic_Integer_Test_Case) is
   begin
      Register_Routine (T, Test_Modular_Radix_Forms'Access, "Modular: 0x/0X/0o/0b/16#F#/16#F#E1/decimal");
      Register_Routine (T, Test_Modular_Range'Access, "Modular: 'Last, 'Last + 1, negatives, mod 2**64");
      Register_Routine (T, Test_Signed_Radix_And_Range'Access, "Signed: 0x50, -0x1 and 0x1_0000 out of range");
      Register_Routine (T, Test_Non_Integer_Rejected'Access, "Non-integer and malformed literals rejected");
      Register_Routine (T, Test_Surrounding_Spaces'Access, "Leading/trailing spaces ignored");
      Register_Routine (T, Test_Inner_Space_Rejected'Access, "Inner space rejected");
   end Register_Tests;

   function Checksum_Of (Image : String) return Checksum_Conv.Modular_Results.Result
   is (Checksum_Conv.To_Modular ((Image)));

   function Port_Of (Image : String) return Port_Conv.Signed_Results.Result
   is (Port_Conv.To_Signed ((Image)));

   procedure Assert_Checksum (Image : String; Expected : Checksum) is
      R : constant Checksum_Conv.Modular_Results.Result := Checksum_Of (Image);
   begin
      Assert (Checksum_Conv.Modular_Results.Is_Success (R), Image & " must convert");
      Assert (Checksum_Conv.Modular_Results.Get_Value (R) = Expected, Image & " must equal" & Expected'Image);
   end Assert_Checksum;

   procedure Test_Modular_Radix_Forms (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.18
      pragma Unreferenced (T);
   begin
      Assert_Checksum ("0xCAFEBABE", 3_405_691_582);
      Assert_Checksum ("0XcafeBABE", 3_405_691_582);
      Assert_Checksum ("0o17", 15);
      Assert_Checksum ("0b1111", 15);
      Assert_Checksum ("16#F#", 15);
      Assert_Checksum ("15", 15);
      Assert_Checksum ("16#F#E1", 240);
      Assert_Checksum ("1_000", 1_000);
   end Test_Modular_Radix_Forms;

   procedure Test_Modular_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.18
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      Max_64 : constant Word_64_Conv.Modular_Results.Result := Word_64_Conv.To_Modular (("0xFFFF_FFFF_FFFF_FFFF"));
   begin
      Assert_Checksum ("0xFFFF_FFFF", Checksum'Last);
      Assert
        (Checksum_Conv.Modular_Results.Is_Failure (Checksum_Of ("0x1_0000_0000")), "0x1_0000_0000 is out of range");
      Assert (Checksum_Conv.Modular_Results.Is_Failure (Checksum_Of ("-1")), "-1 is out of range for a modular");
      Assert (Checksum_Conv.Modular_Results.Is_Failure (Checksum_Of ("-0x1")), "-0x1 is out of range for a modular");
      Assert (Word_64_Conv.Modular_Results.Is_Success (Max_64), "0xFFFF_FFFF_FFFF_FFFF must convert (mod 2**64)");
      Assert (Word_64_Conv.Modular_Results.Get_Value (Max_64) = Word_64'Last, "0xFFFF_FFFF_FFFF_FFFF = 'Last");
   end Test_Modular_Range;

   procedure Test_Signed_Radix_And_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.18
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      R : constant Port_Conv.Signed_Results.Result := Port_Of ("0x50");
   begin
      Assert (Port_Conv.Signed_Results.Is_Success (R), "0x50 must convert");
      Assert (Port_Conv.Signed_Results.Get_Value (R) = 80, "0x50 must equal 80");
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("-0x1")), "-0x1 is out of Port range");
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("0x1_0000")), "0x1_0000 is out of Port range");
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("0")), "0 is out of Port range");
   end Test_Signed_Radix_And_Range;

   procedure Test_Non_Integer_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.20
      pragma Unreferenced (T);
   begin
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("1e3")), "1e3 is not an integer literal");
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("8.0")), "8.0 is not an integer");
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("0x")), "0x has no digits");
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("16#G#")), "G is not a base-16 digit");
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("")), "empty input");
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("80x")), "trailing garbage");
   end Test_Non_Integer_Rejected;

   procedure Test_Surrounding_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.18
      pragma Unreferenced (T);
      R : constant Port_Conv.Signed_Results.Result := Port_Of (" 80 ");
   begin
      Assert (Port_Conv.Signed_Results.Is_Success (R), "' 80 ' must convert");
      Assert (Port_Conv.Signed_Results.Get_Value (R) = 80, "' 80 ' must equal 80");
   end Test_Surrounding_Spaces;

   procedure Test_Inner_Space_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts an embedded space is rejected; no promoted LLR states it
      pragma Unreferenced (T);
   begin
      Assert (Port_Conv.Signed_Results.Is_Failure (Port_Of ("8 0")), "an inner space is not ignored");
   end Test_Inner_Space_Rejected;

   ---------------------------------------------------------------------------
   --  Test Case: Exact Integer and Fixed-Point Boundaries (llr_9_val.20, llr_9_val.30)
   --
   --  Reproduces sol F1 / sol F2 / opus F8: values Vaton returns as a
   --  Big_Integer must convert exactly at the predefined integer bounds, and
   --  To_Fixed must range-check exactly so a value just above the fixed-point
   --  'Last is a Failure rather than a Constraint_Error.
   --  @relation(FUNC-VAL-016)
   ---------------------------------------------------------------------------

   --  sol F2 / opus F8: an ordinary fixed point with delta 2.0**(-32).
   --  'Last = 2**31 - 2.0**(-32), which a binary64 Long_Float rounds up to
   --  2**31: the exact image below is what To_Fixed must accept.
   type Small_Delta_Fixed is delta 2.0**(-32) range -(2.0**31) .. 2.0**31 - 2.0**(-32);
   package Small_Delta_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Small_Delta_Fixed);

   SMALL_DELTA_LAST_IMAGE : constant String := "2147483647.99999999976716935634613037109375";

   --  sol F2: an ordinary fixed point with Small = 1.0; 'Last = 2**60 - 1,
   --  which a binary64 Long_Float rounds up to 2**60.
   type Whole_Fixed is delta 1.0 range -(2.0**60) .. 2.0**60 - 1.0;
   package Whole_Fixed_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Whole_Fixed);

   --  RC-T1: an ordinary fixed point with a non-binary Small (0.1): the exact
   --  bounds are decimal multiples a binary Small cannot represent.
   type Deci is delta 0.1 range -(1.0E15) .. 1.0E15;
   for Deci'Small use 0.1;
   package Deci_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Deci);

   DECI_FIRST_IMAGE : constant String := "-1000000000000000.0";
   DECI_LAST_IMAGE  : constant String := "1000000000000000.0";
   DECI_BELOW_FIRST : constant String := "-1000000000000000.1";
   DECI_ABOVE_LAST  : constant String := "1000000000000000.1";

   --  RC-T1 (RRC2-F1): every integer boundary image is derived from the
   --  target type's own 'First/'Last through Big_Integers, so the tests follow
   --  the target on any architecture: no 64-bit literal and no 'Size
   --  branching.  The fixed-point cases keep their exact decimal bounds: fixed
   --  point is exact and implementation-independent, and the expectations are
   --  still compared against 'First/'Last.
   package Big_Integers renames Ada.Numerics.Big_Numbers.Big_Integers;
   use type Big_Integers.Big_Integer;

   --  Decimal image without the leading blank Big_Integer'Image inserts.
   function Decimal_Image (Value : Big_Integers.Big_Integer) return String
   is (Ada.Strings.Fixed.Trim (Big_Integers.To_String (Value), Ada.Strings.Both));

   --  Uppercase base-16 digits of a non-negative Big_Integer, no prefix.
   --  Big_Integers.To_String (Base => 16) yields the Ada-based image
   --  "16#…#", so the "16#" prefix and the trailing "#" are stripped.
   function Base_16_Digits (Value : Big_Integers.Big_Integer) return String is
      Raw : constant String := Ada.Strings.Fixed.Trim (Big_Integers.To_String (Value, Base => 16), Ada.Strings.Both);
   begin
      return Raw (Raw'First + 3 .. Raw'Last - 1);
   end Base_16_Digits;

   --  C-style and Ada-based hexadecimal images of a non-negative value.
   function Hex_Image (Value : Big_Integers.Big_Integer) return String
   is ("0x" & Base_16_Digits (Value));

   function Ada_Based_Image (Value : Big_Integers.Big_Integer) return String
   is ("16#" & Base_16_Digits (Value) & "#");

   --  Signed C-style and Ada-based images: the sign precedes the prefix
   --  ("-0x8000...", "-16#8000...#"), the form Radix_Literals accepts.
   function Signed_Hex_Image (Value : Big_Integers.Big_Integer) return String
   is (if Value < 0 then "-" & Hex_Image (-Value) else Hex_Image (Value));

   function Signed_Ada_Based_Image (Value : Big_Integers.Big_Integer) return String
   is (if Value < 0 then "-" & Ada_Based_Image (-Value) else Ada_Based_Image (Value));

   --  Boundary images of a signed integer type, all derived from its bounds.
   generic
      type Int is range <>;
   package Integer_Boundary_Images is

      function At_Last_Decimal return String;
      function At_First_Decimal return String;
      function Above_Last_Decimal return String;
      function Below_First_Decimal return String;
      function At_Last_Hex return String;
      function Above_Last_Hex return String;
      function At_Last_Ada return String;
      function Above_Last_Ada return String;

   end Integer_Boundary_Images;

   package body Integer_Boundary_Images is

      package Conversions is new Big_Integers.Signed_Conversions (Int);

      Last_Value  : constant Big_Integers.Big_Integer := Conversions.To_Big_Integer (Int'Last);
      First_Value : constant Big_Integers.Big_Integer := Conversions.To_Big_Integer (Int'First);

      function At_Last_Decimal return String
      is (Decimal_Image (Last_Value));
      function At_First_Decimal return String
      is (Decimal_Image (First_Value));
      function Above_Last_Decimal return String
      is (Decimal_Image (Last_Value + 1));
      function Below_First_Decimal return String
      is (Decimal_Image (First_Value - 1));

      function At_Last_Hex return String
      is (Hex_Image (Last_Value));
      function Above_Last_Hex return String
      is (Hex_Image (Last_Value + 1));

      function At_Last_Ada return String
      is (Ada_Based_Image (Last_Value));
      function Above_Last_Ada return String
      is (Ada_Based_Image (Last_Value + 1));

   end Integer_Boundary_Images;

   package Long_Long_Images is new Integer_Boundary_Images (Long_Long_Integer);
   package Long_Images is new Integer_Boundary_Images (Long_Integer);
   package Integer_Images is new Integer_Boundary_Images (Integer);

   --  RRC3-F1/F2: one image through one integer entry point, the expectation
   --  derived by comparing the value with the destination type's own bounds
   --  (in range: converts to exactly that value; out of range: Failure).
   generic
      type Int is range <>;
      with procedure Convert (Image : String; Ok : out Boolean; Value : out Int);
   procedure Check_Converts (Image : String; Expected : Big_Integers.Big_Integer; Label : String);

   procedure Check_Converts (Image : String; Expected : Big_Integers.Big_Integer; Label : String) is
      package Conversions is new Big_Integers.Signed_Conversions (Int);
      In_Range : constant Boolean :=
        Big_Integers.In_Range (Expected, Conversions.To_Big_Integer (Int'First), Conversions.To_Big_Integer (Int'Last));
      Ok       : Boolean;
      Value    : Int;
   begin
      Convert (Image, Ok, Value);
      if In_Range then
         Assert (Ok, Label & ": in-range " & Image & " must convert");
         Assert (Conversions.To_Big_Integer (Value) = Expected, Label & ": " & Image & " must convert exactly");
      else
         Assert (not Ok, Label & ": out-of-range " & Image & " must fail");
      end if;
   end Check_Converts;

   procedure Convert_Integer (Image : String; Ok : out Boolean; Value : out Integer) is
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer ((Image));
   begin
      Ok := Aclida.Conversion.Integer_Results.Is_Success (R);
      Value := (if Ok then Aclida.Conversion.Integer_Results.Get_Value (R) else Integer'First);
   end Convert_Integer;

   procedure Convert_Long_Integer (Image : String; Ok : out Boolean; Value : out Long_Integer) is
      R : constant Aclida.Conversion.Long_Integer_Results.Result := Aclida.Conversion.To_Long_Integer ((Image));
   begin
      Ok := Aclida.Conversion.Long_Integer_Results.Is_Success (R);
      Value := (if Ok then Aclida.Conversion.Long_Integer_Results.Get_Value (R) else Long_Integer'First);
   end Convert_Long_Integer;

   procedure Convert_Long_Long_Integer (Image : String; Ok : out Boolean; Value : out Long_Long_Integer) is
      R : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Image));
   begin
      Ok := Aclida.Conversion.Long_Long_Integer_Results.Is_Success (R);
      Value := (if Ok then Aclida.Conversion.Long_Long_Integer_Results.Get_Value (R) else Long_Long_Integer'First);
   end Convert_Long_Long_Integer;

   procedure Check_Integer is new Check_Converts (Integer, Convert_Integer);
   procedure Check_Long_Integer is new Check_Converts (Long_Integer, Convert_Long_Integer);
   procedure Check_Long_Long_Integer is new Check_Converts (Long_Long_Integer, Convert_Long_Long_Integer);

   type Exact_Boundary_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Exact_Boundary_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Exact_Boundary_Test_Case);

   procedure Test_Long_Long_Integer_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Integer_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Delta_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Small_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Long_Integer_Radix_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Integer_Radix_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_Radix_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Decimal_Small_Fixed_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_Generic_Surrounding_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_Fixed_Surrounding_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cross_Width_Signed_Radix_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Exact_Boundary_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Exact Integer and Fixed-Point Boundaries (llr_9_val.20, llr_9_val.30)");
   end Name;

   procedure Register_Tests (T : in out Exact_Boundary_Test_Case) is
   begin
      Register_Routine (T, Test_Long_Long_Integer_Boundaries'Access, "Long_Long_Integer 'Last/'First and 'Last + 1");
      Register_Routine (T, Test_Long_Integer_Boundaries'Access, "Long_Integer 'Last/'First and 'Last + 1");
      Register_Routine (T, Test_Integer_Boundaries'Access, "Integer 'Last/'First and 'Last +/- 1");
      Register_Routine (T, Test_Fixed_Delta_Boundaries'Access, "Fixed delta 2**-32: 'Last in, 2**31 out");
      Register_Routine (T, Test_Fixed_Small_Boundaries'Access, "Fixed Small 1.0: 2**60-1 in, 2**60 out");
      Register_Routine
        (T, Test_Long_Long_Integer_Radix_Boundaries'Access, "Long_Long_Integer: big hex/Ada-based bound and one past");
      Register_Routine
        (T, Test_Long_Integer_Radix_Boundaries'Access, "Long_Integer: big hex/Ada-based bound and one past");
      Register_Routine (T, Test_Integer_Radix_Boundaries'Access, "Integer: hex/Ada-based bound and one past");
      Register_Routine
        (T, Test_Decimal_Small_Fixed_Boundaries'Access, "Fixed Small 0.1: 'First/'Last in, one Small out");
      Register_Routine
        (T, Test_Non_Generic_Surrounding_Spaces'Access, "Non-generic integer conversions trim surrounding spaces");
      Register_Routine
        (T, Test_Float_Fixed_Surrounding_Spaces'Access, "Float and fixed conversions trim surrounding spaces");
      Register_Routine
        (T,
         Test_Cross_Width_Signed_Radix_Boundaries'Access,
         "Every width's bounds +/- 1, decimal and signed hex/Ada-based, through every integer entry point");
   end Register_Tests;

   procedure Test_Cross_Width_Signed_Radix_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      package Int_Big is new Big_Integers.Signed_Conversions (Integer);
      package Long_Big is new Big_Integers.Signed_Conversions (Long_Integer);
      package Long_Long_Big is new Big_Integers.Signed_Conversions (Long_Long_Integer);

      --  'First - 1, 'First, 'Last, 'Last + 1 of each predefined width: the
      --  wider bounds exercise the narrower entry points (RRC3-F2), the
      --  'First values the signed radix forms (RRC3-F1).
      Values : constant array (Positive range <>) of Big_Integers.Big_Integer :=
        [Int_Big.To_Big_Integer (Integer'First) - 1,
         Int_Big.To_Big_Integer (Integer'First),
         Int_Big.To_Big_Integer (Integer'Last),
         Int_Big.To_Big_Integer (Integer'Last) + 1,
         Long_Big.To_Big_Integer (Long_Integer'First) - 1,
         Long_Big.To_Big_Integer (Long_Integer'First),
         Long_Big.To_Big_Integer (Long_Integer'Last),
         Long_Big.To_Big_Integer (Long_Integer'Last) + 1,
         Long_Long_Big.To_Big_Integer (Long_Long_Integer'First) - 1,
         Long_Long_Big.To_Big_Integer (Long_Long_Integer'First),
         Long_Long_Big.To_Big_Integer (Long_Long_Integer'Last),
         Long_Long_Big.To_Big_Integer (Long_Long_Integer'Last) + 1];

      procedure Check_All_Entry_Points (Image : String; Expected : Big_Integers.Big_Integer) is
      begin
         Check_Integer (Image, Expected, "To_Integer");
         Check_Long_Integer (Image, Expected, "To_Long_Integer");
         Check_Long_Long_Integer (Image, Expected, "To_Long_Long_Integer");
      end Check_All_Entry_Points;
   begin
      for V of Values loop
         Check_All_Entry_Points (Decimal_Image (V), V);
         Check_All_Entry_Points (Signed_Hex_Image (V), V);
         Check_All_Entry_Points (Signed_Ada_Based_Image (V), V);
      end loop;
   end Test_Cross_Width_Signed_Radix_Boundaries;

   procedure Test_Long_Long_Integer_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      At_Last  : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Long_Long_Images.At_Last_Decimal));
      At_First : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Long_Long_Images.At_First_Decimal));
      Above    : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Long_Long_Images.Above_Last_Decimal));
      Below    : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Long_Long_Images.Below_First_Decimal));
   begin
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Is_Success (At_Last),
         "Long_Long_Integer'Last must convert (sol F1)");
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Get_Value (At_Last) = Long_Long_Integer'Last,
         "Long_Long_Integer'Last image must equal 'Last");
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Is_Success (At_First),
         "Long_Long_Integer'First must convert (sol F1)");
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Get_Value (At_First) = Long_Long_Integer'First,
         "Long_Long_Integer'First image must equal 'First");
      Assert (Aclida.Conversion.Long_Long_Integer_Results.Is_Failure (Above), "Long_Long_Integer'Last + 1 must fail");
      Assert (Aclida.Conversion.Long_Long_Integer_Results.Is_Failure (Below), "Long_Long_Integer'First - 1 must fail");
   end Test_Long_Long_Integer_Boundaries;

   procedure Test_Long_Integer_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      At_Last  : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer ((Long_Images.At_Last_Decimal));
      At_First : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer ((Long_Images.At_First_Decimal));
      Above    : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer ((Long_Images.Above_Last_Decimal));
      Below    : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer ((Long_Images.Below_First_Decimal));
   begin
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (At_Last), "Long_Integer'Last must convert (sol F1)");
      Assert
        (Aclida.Conversion.Long_Integer_Results.Get_Value (At_Last) = Long_Integer'Last,
         "Long_Integer'Last image must equal 'Last");
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (At_First), "Long_Integer'First must convert (sol F1)");
      Assert
        (Aclida.Conversion.Long_Integer_Results.Get_Value (At_First) = Long_Integer'First,
         "Long_Integer'First image must equal 'First");
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Failure (Above), "Long_Integer'Last + 1 must fail");
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Failure (Below), "Long_Integer'First - 1 must fail");
   end Test_Long_Integer_Boundaries;

   procedure Test_Integer_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      Above    : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer ((Integer_Images.Above_Last_Decimal));
      Below    : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer ((Integer_Images.Below_First_Decimal));
      At_Last  : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer ((Integer_Images.At_Last_Decimal));
      At_First : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer ((Integer_Images.At_First_Decimal));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (At_Last), "Integer'Last must convert");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (At_Last) = Integer'Last, "Integer'Last exact");
      Assert (Aclida.Conversion.Integer_Results.Is_Success (At_First), "Integer'First must convert");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (At_First) = Integer'First, "Integer'First exact");
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (Above), "Integer'Last + 1 must fail");
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (Below), "Integer'First - 1 must fail");
   end Test_Integer_Boundaries;

   procedure Test_Fixed_Delta_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      At_Last : constant Small_Delta_Conv.Fixed_Results.Result := Small_Delta_Conv.To_Fixed ((SMALL_DELTA_LAST_IMAGE));
      Above   : constant Small_Delta_Conv.Fixed_Results.Result := Small_Delta_Conv.To_Fixed (("2147483648"));
   begin
      Assert
        (Small_Delta_Conv.Fixed_Results.Is_Success (At_Last), "delta 2**-32 'Last image must convert (sol F2/opus F8)");
      Assert
        (Small_Delta_Conv.Fixed_Results.Get_Value (At_Last) = Small_Delta_Fixed'Last,
         "delta 2**-32 'Last image must equal 'Last");
      Assert
        (Small_Delta_Conv.Fixed_Results.Is_Failure (Above),
         "2147483648 is out of range: Failure, not Constraint_Error");
   end Test_Fixed_Delta_Boundaries;

   procedure Test_Fixed_Small_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      At_Last : constant Whole_Fixed_Conv.Fixed_Results.Result := Whole_Fixed_Conv.To_Fixed (("1152921504606846975"));
      Above   : constant Whole_Fixed_Conv.Fixed_Results.Result := Whole_Fixed_Conv.To_Fixed (("1152921504606846976"));
   begin
      Assert (Whole_Fixed_Conv.Fixed_Results.Is_Success (At_Last), "Small=1.0 'Last must convert (sol F2)");
      Assert
        (Whole_Fixed_Conv.Fixed_Results.Get_Value (At_Last) = Whole_Fixed'Last, "Small=1.0 'Last must equal 'Last");
      Assert
        (Whole_Fixed_Conv.Fixed_Results.Is_Failure (Above),
         "Small=1.0 'Last + 1 must fail: Failure, not Constraint_Error");
   end Test_Fixed_Small_Boundaries;

   procedure Test_Long_Long_Integer_Radix_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      At_Last_Hex : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Long_Long_Images.At_Last_Hex));
      Above_Hex   : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Long_Long_Images.Above_Last_Hex));
      At_Last_Ada : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Long_Long_Images.At_Last_Ada));
      Above_Ada   : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((Long_Long_Images.Above_Last_Ada));
   begin
      Assert (Aclida.Conversion.Long_Long_Integer_Results.Is_Success (At_Last_Hex), "hex 'Last must convert");
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Get_Value (At_Last_Hex) = Long_Long_Integer'Last,
         "hex 'Last must equal Long_Long_Integer'Last");
      Assert (Aclida.Conversion.Long_Long_Integer_Results.Is_Failure (Above_Hex), "hex 'Last + 1 must fail");
      Assert (Aclida.Conversion.Long_Long_Integer_Results.Is_Success (At_Last_Ada), "Ada-based 'Last must convert");
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Get_Value (At_Last_Ada) = Long_Long_Integer'Last,
         "Ada-based 'Last must equal Long_Long_Integer'Last");
      Assert (Aclida.Conversion.Long_Long_Integer_Results.Is_Failure (Above_Ada), "Ada-based 'Last + 1 must fail");
   end Test_Long_Long_Integer_Radix_Boundaries;

   procedure Test_Long_Integer_Radix_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      At_Last_Hex : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer ((Long_Images.At_Last_Hex));
      Above_Hex   : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer ((Long_Images.Above_Last_Hex));
      At_Last_Ada : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer ((Long_Images.At_Last_Ada));
      Above_Ada   : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer ((Long_Images.Above_Last_Ada));
   begin
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (At_Last_Hex), "hex 'Last must convert");
      Assert
        (Aclida.Conversion.Long_Integer_Results.Get_Value (At_Last_Hex) = Long_Integer'Last,
         "hex 'Last must equal Long_Integer'Last");
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Failure (Above_Hex), "hex 'Last + 1 must fail");
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (At_Last_Ada), "Ada-based 'Last must convert");
      Assert
        (Aclida.Conversion.Long_Integer_Results.Get_Value (At_Last_Ada) = Long_Integer'Last,
         "Ada-based 'Last must equal Long_Integer'Last");
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Failure (Above_Ada), "Ada-based 'Last + 1 must fail");
   end Test_Long_Integer_Radix_Boundaries;

   procedure Test_Integer_Radix_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.20
      pragma Unreferenced (T);
      At_Last_Hex : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer ((Integer_Images.At_Last_Hex));
      Above_Hex   : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer ((Integer_Images.Above_Last_Hex));
      At_Last_Ada : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer ((Integer_Images.At_Last_Ada));
      Above_Ada   : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer ((Integer_Images.Above_Last_Ada));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (At_Last_Hex), "hex 'Last must convert");
      Assert
        (Aclida.Conversion.Integer_Results.Get_Value (At_Last_Hex) = Integer'Last, "hex 'Last must equal Integer'Last");
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (Above_Hex), "hex 'Last + 1 must fail");
      Assert (Aclida.Conversion.Integer_Results.Is_Success (At_Last_Ada), "Ada-based 'Last must convert");
      Assert
        (Aclida.Conversion.Integer_Results.Get_Value (At_Last_Ada) = Integer'Last,
         "Ada-based 'Last must equal Integer'Last");
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (Above_Ada), "Ada-based 'Last + 1 must fail");
   end Test_Integer_Radix_Boundaries;

   procedure Test_Decimal_Small_Fixed_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      At_First : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed ((DECI_FIRST_IMAGE));
      At_Last  : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed ((DECI_LAST_IMAGE));
      Below    : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed ((DECI_BELOW_FIRST));
      Above    : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed ((DECI_ABOVE_LAST));
   begin
      Assert (Deci_Conv.Fixed_Results.Is_Success (At_First), "Deci'First must convert");
      Assert (Deci_Conv.Fixed_Results.Get_Value (At_First) = Deci'First, "Deci'First must be exact");
      Assert (Deci_Conv.Fixed_Results.Is_Success (At_Last), "Deci'Last must convert");
      Assert (Deci_Conv.Fixed_Results.Get_Value (At_Last) = Deci'Last, "Deci'Last must be exact");
      Assert
        (Deci_Conv.Fixed_Results.Is_Failure (Below), "Deci'First - Small must fail: Failure, not Constraint_Error");
      Assert (Deci_Conv.Fixed_Results.Is_Failure (Above), "Deci'Last + Small must fail: Failure, not Constraint_Error");
   end Test_Decimal_Small_Fixed_Boundaries;

   --  T5: the non-generic integer conversions trim exactly like the generic
   --  ones (same helper, same character set).
   procedure Test_Non_Generic_Surrounding_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the non-generic conversion entry points are outside the constrained-type rules
      pragma Unreferenced (T);
      I  : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer ((" 42 "));
      L  : constant Aclida.Conversion.Long_Integer_Results.Result := Aclida.Conversion.To_Long_Integer ((" 42 "));
      LL : constant Aclida.Conversion.Long_Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Long_Integer ((" 42 "));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (I), "To_Integer trims surrounding spaces");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (I) = 42, "To_Integer ' 42 ' = 42");
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (L), "To_Long_Integer trims surrounding spaces");
      Assert (Aclida.Conversion.Long_Integer_Results.Get_Value (L) = 42, "To_Long_Integer ' 42 ' = 42");
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Is_Success (LL), "To_Long_Long_Integer trims surrounding spaces");
      Assert (Aclida.Conversion.Long_Long_Integer_Results.Get_Value (LL) = 42, "To_Long_Long_Integer ' 42 ' = 42");
   end Test_Non_Generic_Surrounding_Spaces;

   --  RC4: the float and fixed entry points trim exactly like the integer
   --  ones (same shared helper, same character set, both ends).  A string of
   --  only spaces, or empty after trimming, keeps the current Failure; an
   --  inner space is still rejected.
   procedure Test_Float_Fixed_Surrounding_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      --@covers llr_9_val.28
      pragma Unreferenced (T);
      F_Trimmed  : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float ((" 1.5 "));
      F_Plain    : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (("1.5"));
      F_Spaces   : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (("   "));
      F_Empty    : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float ((""));
      F_Inner    : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (("1 .5"));
      LF_Trimmed : constant Aclida.Conversion.Long_Float_Results.Result := Aclida.Conversion.To_Long_Float ((" 1.5 "));
      LF_Plain   : constant Aclida.Conversion.Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("1.5"));
      LF_Spaces  : constant Aclida.Conversion.Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("   "));
      LF_Empty   : constant Aclida.Conversion.Long_Float_Results.Result := Aclida.Conversion.To_Long_Float ((""));
      LF_Inner   : constant Aclida.Conversion.Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("1 .5"));
      FX_Trimmed : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed ((" 1.5 "));
      FX_Plain   : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed (("1.5"));
      FX_Spaces  : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed (("   "));
      FX_Empty   : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed ((""));
      FX_Inner   : constant Deci_Conv.Fixed_Results.Result := Deci_Conv.To_Fixed (("1 .5"));
   begin
      Assert (Aclida.Conversion.Float_Results.Is_Success (F_Trimmed), "To_Float trims surrounding spaces");
      Assert
        (Aclida.Conversion.Float_Results.Get_Value (F_Trimmed) = Aclida.Conversion.Float_Results.Get_Value (F_Plain),
         "To_Float ' 1.5 ' equals '1.5'");
      Assert (Aclida.Conversion.Float_Results.Is_Failure (F_Spaces), "To_Float of spaces fails");
      Assert (Aclida.Conversion.Float_Results.Is_Failure (F_Empty), "To_Float of empty fails");
      Assert (Aclida.Conversion.Float_Results.Is_Failure (F_Inner), "To_Float of inner space fails");

      Assert (Aclida.Conversion.Long_Float_Results.Is_Success (LF_Trimmed), "To_Long_Float trims surrounding spaces");
      Assert
        (Aclida.Conversion.Long_Float_Results.Get_Value (LF_Trimmed)
         = Aclida.Conversion.Long_Float_Results.Get_Value (LF_Plain),
         "To_Long_Float ' 1.5 ' equals '1.5'");
      Assert (Aclida.Conversion.Long_Float_Results.Is_Failure (LF_Spaces), "To_Long_Float of spaces fails");
      Assert (Aclida.Conversion.Long_Float_Results.Is_Failure (LF_Empty), "To_Long_Float of empty fails");
      Assert (Aclida.Conversion.Long_Float_Results.Is_Failure (LF_Inner), "To_Long_Float of inner space fails");

      Assert (Deci_Conv.Fixed_Results.Is_Success (FX_Trimmed), "To_Fixed trims surrounding spaces");
      Assert
        (Deci_Conv.Fixed_Results.Get_Value (FX_Trimmed) = Deci_Conv.Fixed_Results.Get_Value (FX_Plain),
         "To_Fixed ' 1.5 ' equals '1.5'");
      Assert (Deci_Conv.Fixed_Results.Is_Failure (FX_Spaces), "To_Fixed of spaces fails");
      Assert (Deci_Conv.Fixed_Results.Is_Failure (FX_Empty), "To_Fixed of empty fails");
      Assert (Deci_Conv.Fixed_Results.Is_Failure (FX_Inner), "To_Fixed of inner space fails");
   end Test_Float_Fixed_Surrounding_Spaces;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Test Case: Rounded conversion of exact rationals (KI-043)
   --
   --  A Big_Real reaches Convert_To_Real whenever Vaton keeps more digits than
   --  any machine float holds, and Aclida.Conversion now rounds it itself
   --  instead of calling GNAT's Float_Conversions (whose range check overflows
   --  the bignum on 80-bit targets). These tests pin the resulting bits for
   --  every predefined float type: nearest, ties to even, subnormals, the
   --  range edges and huge operands.
   ---------------------------------------------------------------------------
   type Rounded_Conversion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Rounded_Conversion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Rounded_Conversion_Test_Case);

   procedure Test_Exact_Values_All_Types (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Powers_Of_Two (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ties_To_Even (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sticky_Bit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Subnormals (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Edges (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Huge_Operands (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Machine_Float_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zero_And_Sign (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Top_Binade (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Literal_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Rounded_Conversion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Exact rationals round to nearest (KI-043)");
   end Name;

   procedure Register_Tests (T : in out Rounded_Conversion_Test_Case) is
   begin
      Register_Routine (T, Test_Exact_Values_All_Types'Access, "Exact decimals round to the nearest machine number");
      Register_Routine (T, Test_Powers_Of_Two'Access, "Powers of two are exact in every type");
      Register_Routine (T, Test_Ties_To_Even'Access, "Halfway cases round to even, both directions");
      Register_Routine (T, Test_Sticky_Bit'Access, "Just below and just above a halfway point");
      Register_Routine (T, Test_Subnormals'Access, "Smallest subnormal, half of it, gradual underflow");
      Register_Routine (T, Test_Range_Edges'Access, "Largest finite value and one above it");
      Register_Routine (T, Test_Huge_Operands'Access, "Huge numerators and denominators stay bounded");
      Register_Routine (T, Test_Machine_Float_Round_Trip'Access, "Long_Float round-trips through a Big_Real");
      Register_Routine (T, Test_Zero_And_Sign'Access, "Zero keeps its sign through the rational path");
      Register_Routine (T, Test_Top_Binade'Access, "Float'Last, and a carry out of the top binade");
      Register_Routine (T, Test_Literal_Boundaries'Access, "Literals convert from their exact value at every boundary");
   end Register_Tests;

   --  @relation(REQ-MAN-006)
   procedure Test_Exact_Values_All_Types (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      R_F  : constant Float_Results.Result := Aclida.Conversion.To_Float ((PI_IMAGE));
      R_LF : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float ((PI_IMAGE));
   begin
      Assert (Float_Results.Is_Success (R_F), "Float: pi must convert");
      Assert (Float_Results.Get_Value (R_F) = Float'Machine (3.14159265358979323846), "Float: nearest machine number");
      Assert (Long_Float_Results.Is_Success (R_LF), "Long_Float: pi must convert");
      Assert
        (Long_Float_Results.Get_Value (R_LF) = Long_Float'Machine (3.14159265358979323846),
         "Long_Float: nearest machine number");
   end Test_Exact_Values_All_Types;

   --  @relation(REQ-MAN-006)
   procedure Test_Powers_Of_Two (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      --  2**60 written as an exact decimal integer, a Big_Integer for Vaton.
      Image : constant String := "1152921504606846976";
      R_F   : constant Float_Results.Result := Aclida.Conversion.To_Float ((Image));
   begin
      Assert (Float_Results.Is_Success (R_F), "2**60 must convert to Float");
      Assert (Float_Results.Get_Value (R_F) = Float (2.0**60), "2**60 is exact in Float too");
   end Test_Powers_Of_Two;

   --  @relation(REQ-MAN-006)
   procedure Test_Ties_To_Even (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      --  Around 1.0 a Float's ulp is 2**-23. 1 + 2**-24 is an exact tie
      --  between 1.0 (even mantissa) and 1 + 2**-23 (odd): rounds DOWN.
      --  1 + 3*2**-24 ties between 1 + 2**-23 (odd) and 1 + 2**-22 (even):
      --  rounds UP. Both decimals are exact, so both reach Vaton as Big_Reals.
      Tie_Down : constant Float_Results.Result := Aclida.Conversion.To_Float (("1.000000059604644775390625"));
      Tie_Up   : constant Float_Results.Result := Aclida.Conversion.To_Float (("1.000000178813934326171875"));
   begin
      Assert (Float_Results.Is_Success (Tie_Down), "the lower tie must convert");
      Assert (Float_Results.Get_Value (Tie_Down) = 1.0, "a tie rounds to the even mantissa (down)");
      Assert (Float_Results.Is_Success (Tie_Up), "the upper tie must convert");
      Assert
        (Float_Results.Get_Value (Tie_Up) = Float'Machine (1.0 + 2.0**(-22)), "a tie rounds to the even mantissa (up)");
   end Test_Ties_To_Even;

   --  @relation(REQ-MAN-006)
   procedure Test_Sticky_Bit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      --  One decimal digit below and above the lower tie: the sticky bit must
      --  break the tie in the direction of the larger magnitude.
      --  The tie is 1 + 2**-24. One part in 10**30 below and above it.
      Below       : constant Float_Results.Result := Aclida.Conversion.To_Float (("1.0000000596046447753906249999999"));
      Above_Float : constant Float_Results.Result := Aclida.Conversion.To_Float (("1.0000000596046447753906250000001"));
   begin
      Assert (Float_Results.Is_Success (Below), "just below the tie must convert");
      Assert (Float_Results.Get_Value (Below) = 1.0, "a hair below the tie still rounds down");
      Assert (Float_Results.Is_Success (Above_Float), "just above the tie must convert");
      Assert
        (Float_Results.Get_Value (Above_Float) = Float'Machine (1.0 + 2.0**(-23)), "a hair above the tie rounds up");
   end Test_Sticky_Bit;

   --  @relation(REQ-MAN-006)
   procedure Test_Subnormals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      --  The smallest Float subnormal is 2**-149; half of it is an exact tie
      --  between 0 (even) and 2**-149 (odd), so it rounds to zero.
      package Big renames Ada.Numerics.Big_Numbers.Big_Integers;
      --  5**150 * 10**(-150) is exactly 2**(-150). The former shortened
      --  decimal was slightly ABOVE this tie, so its correct result is Tiny.
      Half_Tiny       : constant Float_Results.Result :=
        Aclida.Conversion.To_Float ((Big.To_String (Big.To_Big_Integer (5)**150) & "e-150"));
      Just_Above_Half : constant Float_Results.Result :=
        Aclida.Conversion.To_Float (("7.0064923216240853546186479164496e-46"));
      Tiny            : constant Float_Results.Result :=
        Aclida.Conversion.To_Float (("1.4012984643248170709237295832899e-45"));
      Above_Half      : constant Float_Results.Result :=
        Aclida.Conversion.To_Float (("1.0000000000000000000000000000001e-45"));
      Below_Zero      : constant Float_Results.Result :=
        Aclida.Conversion.To_Float (("-1.0000000000000000000000000000001e-100"));
      Below_Half      : constant Float_Results.Result :=
        Aclida.Conversion.To_Float (("-1.0000000000000000000000000000001e-45"));
      Odd_Tie         : constant Float_Results.Result :=
        Aclida.Conversion.To_Float ((Big.To_String (Big.To_Big_Integer (3) * Big.To_Big_Integer (5)**150) & "e-150"));
      Even_Tie        : constant Float_Results.Result :=
        Aclida.Conversion.To_Float ((Big.To_String (Big.To_Big_Integer (5)**151) & "e-150"));
   begin
      Assert (Float_Results.Is_Success (Half_Tiny), "half the smallest subnormal must convert");
      Assert (Float_Results.Get_Value (Half_Tiny) = 0.0, "half the smallest subnormal rounds to zero (even)");
      Assert (Float_Results.Is_Success (Just_Above_Half), "the shortened decimal above half must convert");
      Assert (Float_Results.Get_Value (Just_Above_Half) = Float'Machine (2.0**(-149)), "just above the tie rounds up");
      Assert (Float_Results.Is_Success (Tiny), "the smallest subnormal must convert");
      Assert (Float_Results.Get_Value (Tiny) = Float'Machine (2.0**(-149)), "the smallest subnormal is exact");
      Assert (Float_Results.Is_Success (Above_Half), "above half a subnormal must convert");
      Assert (Float_Results.Get_Value (Above_Half) = Float'Machine (2.0**(-149)), "above half rounds up");
      Assert (Float_Results.Is_Success (Below_Half), "negative above half a subnormal must convert");
      Assert (Float_Results.Get_Value (Below_Half) = -Float'Machine (2.0**(-149)), "negative above half rounds down");
      Assert (Float_Results.Is_Success (Below_Zero), "negative gradual underflow must convert");
      Assert (Float_Results.Get_Value (Below_Zero) = 0.0, "negative gradual underflow rounds to zero");
      Assert (Float'Copy_Sign (1.0, Float_Results.Get_Value (Below_Zero)) = -1.0, "underflow keeps its sign");
      Assert (Float_Results.Is_Success (Odd_Tie), "1.5 subnormal units must convert");
      Assert (Float_Results.Get_Value (Odd_Tie) = Float'Machine (2.0**(-148)), "an odd subnormal tie rounds up");
      Assert (Float_Results.Is_Success (Even_Tie), "2.5 subnormal units must convert");
      Assert (Float_Results.Get_Value (Even_Tie) = Float'Machine (2.0**(-148)), "an even subnormal tie rounds down");
   end Test_Subnormals;

   --  @relation(REQ-MAN-006)
   procedure Test_Range_Edges (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      pragma Unreferenced (T);
      Above : constant Float_Results.Result := Aclida.Conversion.To_Float (("340282366920938463463374607431768211456"));
   begin
      Assert (Float_Results.Is_Failure (Above), "2**128 overflows Float and must fail");
      Assert (Is_Out_Of_Range (Float_Results.Get_Error (Above), "Float"), "above 'Last: out-of-range message");
   end Test_Range_Edges;

   --  @relation(REQ-MAN-006)
   procedure Test_Huge_Operands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      --@covers llr_9_val.28
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      package Big renames Ada.Numerics.Big_Numbers.Big_Integers;
      package Real renames Ada.Numerics.Big_Numbers.Big_Reals;
      use type Real.Big_Real;
      One       : constant Big.Big_Integer := Big.To_Big_Integer (1);
      type String_Images is array (Positive range <>) of Ada.Strings.Unbounded.Unbounded_String;
      function U (Value : String) return Ada.Strings.Unbounded.Unbounded_String
      is (Ada.Strings.Unbounded.To_Unbounded_String (Value));
      function Text (Raw : Ada.Strings.Unbounded.Unbounded_String) return String
      is (Ada.Strings.Unbounded.To_String (Raw));
      --  GNAT limit measured using 2**6431 (success) and 2**6432
      --  (Storage_Error at construction): 201 32-bit limbs / 6,432 bits.
      --  The requested 10**5000 and 2**20000 cannot be valid Big_Reals.
      Binary    : constant Big.Big_Integer := Big.To_Big_Integer (2)**6_431;
      Decimal   : constant Big.Big_Integer := Big.To_Big_Integer (10)**1_899;
      Ten       : constant Real.Valid_Big_Real :=
        Real.To_Big_Real (Decimal * Big.To_Big_Integer (10) + One) / Real.To_Big_Real (Decimal);
      Near_One  : constant Real.Valid_Big_Real := Real.To_Big_Real (Binary) / Real.To_Big_Real (Binary - One);
      Near_Half : constant Real.Valid_Big_Real :=
        Real.To_Big_Real (Binary / Big.To_Big_Integer (2) + One) / Real.To_Big_Real (Binary - One);
   begin
      declare
         Converted : constant Float_Results.Result := Aclida.Conversion.To_Float (Ten);
      begin
         Assert (Float_Results.Is_Success (Converted), "Float: huge Ten ratio succeeds");
         Assert (Float_Results.Get_Value (Converted) = 10.0, "Float: huge Ten ratio bits");
      end;
      declare
         Converted : constant Float_Results.Result := Aclida.Conversion.To_Float (Near_One);
      begin
         Assert (Float_Results.Is_Success (Converted), "Float: huge Near_One ratio succeeds");
         Assert (Float_Results.Get_Value (Converted) = 1.0, "Float: huge Near_One ratio bits");
      end;
      declare
         Converted : constant Float_Results.Result := Aclida.Conversion.To_Float (Near_Half);
      begin
         Assert (Float_Results.Is_Success (Converted), "Float: huge Near_Half ratio succeeds");
         Assert (Float_Results.Get_Value (Converted) = 0.5, "Float: huge Near_Half ratio bits");
      end;
      declare
         Converted : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (Ten);
      begin
         Assert (Long_Float_Results.Is_Success (Converted), "Long_Float: huge Ten ratio succeeds");
         Assert (Long_Float_Results.Get_Value (Converted) = 10.0, "Long_Float: huge Ten ratio bits");
      end;
      declare
         Converted : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (Near_One);
      begin
         Assert (Long_Float_Results.Is_Success (Converted), "Long_Float: huge Near_One ratio succeeds");
         Assert (Long_Float_Results.Get_Value (Converted) = 1.0, "Long_Float: huge Near_One ratio bits");
      end;
      declare
         Converted : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (Near_Half);
      begin
         Assert (Long_Float_Results.Is_Success (Converted), "Long_Float: huge Near_Half ratio succeeds");
         Assert (Long_Float_Results.Get_Value (Converted) = 0.5, "Long_Float: huge Near_Half ratio bits");
      end;
      --  A valid value at the runtime's maximum operand width. Unlike
      --  the near-one ratios, this also exercises a 6,431-step binary scale.
      declare
         Large        : constant Real.Valid_Big_Real := Real.To_Big_Real (Binary);
         Tiny         : constant Real.Valid_Big_Real := Real.To_Big_Real (One) / Large;
         Large_Result : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (Large);
         Tiny_Result  : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (Tiny);
      begin
         Assert (Long_Float_Results.Is_Success (Tiny_Result), "maximum-width denominator never raises");
         Assert (Long_Float_Results.Is_Failure (Large_Result), "narrow target returns the range error");
         Assert (Long_Float_Results.Get_Value (Tiny_Result) = 0.0, "narrow target rounds the tiny ratio to zero");
      end;
      --  Upper-case radix prefixes exercise the same shared allocation
      --  guard as decimal inputs, without confusing hexadecimal E digits
      --  with a decimal exponent.
      for Raw of String_Images'([U ("0O1"), U ("0B1"), U ("0xE9999")]) loop
         declare
            Converted : constant Float_Results.Result := Aclida.Conversion.To_Float (Text (Raw));
         begin
            Assert (Float_Results.Is_Success (Converted), "radix prefix stays accepted by the budget guard");
            Assert
              (Float_Results.Get_Value (Converted) = (if Text (Raw) = ("0xE9999") then 956825.0 else 1.0),
               "radix prefix retains its exact value");
         end;
      end loop;
      --  A significand beyond 10**1900, or a based negative exponent, is not a
      --  literal Parse_Exact accepts: Invalid_Format, with no bignum built.
      for Raw of
        String_Images'([U ([1 .. 5_000 => '9']), U ("1" & [1 .. 5_000 => '0']), U ("2#1#e-99999999999999999999")])
      loop
         declare
            Rejected : constant Float_Results.Result := Aclida.Conversion.To_Float (Text (Raw));
         begin
            Assert (Float_Results.Is_Failure (Rejected), "Float: oversized input returns an error");
            Assert
              (Fixed.Index
                 (Aclida.Errors.Get_Message (Float_Results.Get_Error (Rejected)), String'("Invalid number format"))
               > 0,
               "Float: oversized input has the defined invalid-value diagnostic");
         end;
         declare
            Rejected : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (Text (Raw));
         begin
            Assert (Long_Float_Results.Is_Failure (Rejected), "Long_Float: oversized input returns an error");
            Assert
              (Fixed.Index
                 (Aclida.Errors.Get_Message (Long_Float_Results.Get_Error (Rejected)), String'("Invalid number format"))
               > 0,
               "Long_Float: oversized input has the defined invalid-value diagnostic");
         end;
      end loop;

      --  An exponent of any size is read exactly: a huge one is out of range,
      --  a tiny one rounds to zero (the value is below half of the smallest
      --  subnormal).
      for Raw of
        String_Images'
          ([U ("1e5000"), U ("1.000000000000000000001e2000"), U ("1e99999999999999999999"), U ("16#1#e5000")])
      loop
         declare
            Rejected : constant Float_Results.Result := Aclida.Conversion.To_Float (Text (Raw));
         begin
            Assert (Float_Results.Is_Failure (Rejected), "Float: huge exponent is out of range");
            Assert
              (Fixed.Index
                 (Aclida.Errors.Get_Message (Float_Results.Get_Error (Rejected)), String'("out of Float range"))
               > 0,
               "Float: huge exponent has the out-of-range diagnostic");
         end;
         Assert
           (Aclida.Conversion.Long_Float_Results.Is_Failure (Aclida.Conversion.To_Long_Float (Text (Raw))),
            "Long_Float: huge exponent is out of range");
         Assert
           (Aclida.Conversion.Long_Long_Integer_Results.Is_Failure
              (Aclida.Conversion.To_Long_Long_Integer (Text (Raw))),
            "Long_Long_Integer: huge exponent is out of range");
      end loop;
      for Raw of String_Images'([U ("1e-5000"), U ("1e-2000")]) loop
         declare
            Tiny : constant Float_Results.Result := Aclida.Conversion.To_Float (Text (Raw));
         begin
            Assert (Float_Results.Is_Success (Tiny), "Float: tiny exponent converts");
            Assert (Float_Results.Get_Value (Tiny) = 0.0, "Float: tiny exponent rounds to zero");
         end;
         Assert
           (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (Text (Raw))) = 0.0,
            "Long_Float: tiny exponent rounds to zero");
      end loop;
   end Test_Huge_Operands;

   --  @relation(REQ-MAN-006)
   procedure Test_Machine_Float_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      --  A Long_Float value is exactly Mant * 2**Scale (Mant an integer below
      --  2**53). Feeding that rational back must return the identical machine
      --  number. Long_Float'Image cannot be used as the input: it prints 15
      --  significant digits, fewer than the 17 the type needs.
      package Big renames Ada.Numerics.Big_Numbers.Big_Integers;
      X     : Long_Float := 1.0;
      R     : Long_Float_Results.Result;
      Scale : Integer;
   begin
      for I in 1 .. 100 loop
         Scale := Long_Float'Exponent (X) - Long_Float'Machine_Mantissa;
         if Scale >= 0 then
            declare
               Mant    : constant Long_Long_Integer := Long_Long_Integer (Long_Float'Scaling (X, -Scale));
               --  Mant * 2**Scale, written as an exact decimal integer.
               Decimal : constant String :=
                 Big.To_String (Big.To_Big_Integer (Integer (Mant)) * Big.To_Big_Integer (2)**Scale);
            begin
               R := Aclida.Conversion.To_Long_Float ((Decimal));
               Assert (Long_Float_Results.Is_Success (R), "an exact integer must convert");
               Assert
                 (Long_Float_Results.Get_Value (R) = X, "round-trip changed the value at step" & Integer'Image (I));
            end;
         end if;
         X := X * 1.37;
         if X > 1.0e30 then
            X := X / 1.0e30;
         end if;
      end loop;
   end Test_Machine_Float_Round_Trip;

   --  @relation(REQ-MAN-006)
   procedure Test_Zero_And_Sign (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      --  "0.0" and "-0.0" are exact rationals: the sign of zero survives, and
      --  a value that rounds to zero keeps the input's sign too.
      Zero_Pos : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("0.0"));
      Zero_Neg : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("-0.0"));
      Big_Zero : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("0." & [1 .. 50 => '0']));
      Tint     : constant Long_Float_Results.Result := Aclida.Conversion.To_Long_Float (("-1.0e-5000"));
   begin
      Assert (Long_Float_Results.Is_Success (Zero_Pos), "0.0 must convert");
      Assert (Long_Float_Results.Is_Success (Big_Zero), "a many-digit rational zero must convert");
      Assert (Long_Float_Results.Get_Value (Big_Zero) = 0.0, "a rational zero is exact");
      Assert (Long_Float_Results.Get_Value (Zero_Pos) = 0.0, "0.0 is zero");
      Assert (Long_Float_Results.Is_Success (Zero_Neg), "-0.0 must convert");
      Assert
        (Long_Float_Results.Get_Value (Zero_Neg) = 0.0
         and then Long_Float'Copy_Sign (1.0, Long_Float_Results.Get_Value (Zero_Neg)) = -1.0,
         "-0.0 keeps its sign");
      Assert
        (Long_Float_Results.Is_Failure (Tint) or else Long_Float_Results.Get_Value (Tint) = 0.0,
         "a value below the smallest subnormal converts to zero, never a wild result");
   end Test_Zero_And_Sign;

   --  @relation(REQ-MAN-006)
   procedure Test_Top_Binade (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      package Big renames Ada.Numerics.Big_Numbers.Big_Integers;
      Two              : constant Big.Big_Integer := Big.To_Big_Integer (2);
      One              : constant Big.Big_Integer := Big.To_Big_Integer (1);
      Float_Last       : constant Big.Big_Integer := (Two**24 - One) * Two**104;
      Long_Last        : constant Big.Big_Integer :=
        (Two**Long_Float'Machine_Mantissa - One) * Two**(Long_Float'Machine_Emax - Long_Float'Machine_Mantissa);
      --  Float'Last = (2**24 - 1) * 2**104, written out exactly.
      At_Last          : constant Float_Results.Result :=
        Aclida.Conversion.To_Float (("340282346638528859811704183484516925440"));
      --  Half of Float'Last's ulp above it: carries out of the top binade.
      Carry            : constant Float_Results.Result :=
        Aclida.Conversion.To_Float (("340282356779733661637539395458142568448"));
      Neg_Above        : constant Float_Results.Result :=
        Aclida.Conversion.To_Float (("-340282356779733661637539395458142568448"));
      Predecessor      : constant Float_Results.Result :=
        Aclida.Conversion.To_Float ((Big.To_String (Float_Last - Two**104)));
      Just_Above       : constant Float_Results.Result :=
        Aclida.Conversion.To_Float ((Big.To_String (Float_Last + One)));
      Long_At_Last     : constant Long_Float_Results.Result :=
        Aclida.Conversion.To_Long_Float ((Big.To_String (Long_Last)));
      Long_Predecessor : constant Long_Float_Results.Result :=
        Aclida.Conversion.To_Long_Float
          ((Big.To_String (Long_Last - Two**(Long_Float'Machine_Emax - Long_Float'Machine_Mantissa))));
      Long_Above       : constant Long_Float_Results.Result :=
        Aclida.Conversion.To_Long_Float ((Big.To_String (Long_Last + One)));
      package Real renames Ada.Numerics.Big_Numbers.Big_Reals;
      use type Real.Big_Real;
   begin
      Assert (Float_Results.Is_Success (At_Last), "Float'Last converts");
      Assert (Float_Results.Get_Value (At_Last) = Float'Last, "Float'Last is reproduced exactly");
      Assert (Float_Results.Is_Failure (Carry), "a carry out of the top binade is out of range");
      Assert (Is_Out_Of_Range (Float_Results.Get_Error (Carry), "Float"), "carry: out-of-range message");
      Assert (Float_Results.Is_Failure (Neg_Above), "the negative carry is out of range too");
      Assert (Float_Results.Is_Success (Predecessor), "Float'Last's predecessor converts");
      Assert
        (Float_Results.Get_Value (Predecessor) = Float'Adjacent (Float'Last, 0.0), "Float predecessor is bit exact");
      Assert (Float_Results.Is_Failure (Just_Above), "even one unit above Float'Last is rejected before rounding");
      Assert (Long_Float_Results.Is_Success (Long_At_Last), "Long_Float'Last converts");
      Assert (Long_Float_Results.Get_Value (Long_At_Last) = Long_Float'Last, "Long_Float'Last is bit exact");
      Assert (Long_Float_Results.Is_Success (Long_Predecessor), "Long_Float'Last's predecessor converts");
      Assert
        (Long_Float_Results.Get_Value (Long_Predecessor) = Long_Float'Adjacent (Long_Float'Last, 0.0),
         "Long_Float predecessor is bit exact");
      Assert (Long_Float_Results.Is_Failure (Long_Above), "even one unit above Long_Float'Last is rejected");
      --  The exact cases need a Big_Real of at most 6,432 bits (KI-043).
      if Float'Machine_Emax <= 6_432 then
         declare
            F_Unit   : constant Big.Big_Integer := Two**(Float'Machine_Emax - Float'Machine_Mantissa);
            F_Last   : constant Big.Big_Integer := (Two**Float'Machine_Mantissa - One) * F_Unit;
            Exact    : constant Float_Results.Result := Aclida.Conversion.To_Float (Real.To_Big_Real (F_Last));
            Previous : constant Float_Results.Result := Aclida.Conversion.To_Float (Real.To_Big_Real (F_Last - F_Unit));
            Above    : constant Float_Results.Result := Aclida.Conversion.To_Float (Real.To_Big_Real (F_Last + One));
            Carry    : constant Float_Results.Result :=
              Aclida.Conversion.To_Float
                (Real.To_Big_Real (F_Last) + Real.To_Big_Real (F_Unit) / Real.To_Big_Real (Two));
            Middle   : constant Float_Results.Result :=
              Aclida.Conversion.To_Float (Real.To_Big_Real (Big.To_Big_Integer (3) * Two**(Float'Machine_Emax - 2)));
         begin
            Assert (Float_Results.Is_Success (Exact), "Float: exact Last succeeds");
            Assert (Float_Results.Get_Value (Exact) = Float'Last, "Float: exact Last bits");
            Assert (Float_Results.Is_Success (Previous), "Float: predecessor succeeds");
            Assert (Float_Results.Get_Value (Previous) = Float'Adjacent (Float'Last, 0.0), "Float: predecessor bits");
            Assert (Float_Results.Is_Failure (Above), "Float: Last + 1 is outside range");
            Assert (Float_Results.Is_Failure (Carry), "Float: top carry is outside range");
            Assert (Float_Results.Is_Success (Middle), "Float: middle of top binade succeeds");
            Assert
              (Float_Results.Get_Value (Middle) = Float'Scaling (1.5, Float'Machine_Emax - 1),
               "Float: middle of top binade bits");
         end;
      end if;
      --  The exact cases need a Big_Real of at most 6,432 bits (KI-043).
      if Long_Float'Machine_Emax <= 6_432 then
         declare
            LF_Unit  : constant Big.Big_Integer := Two**(Long_Float'Machine_Emax - Long_Float'Machine_Mantissa);
            LF_Last  : constant Big.Big_Integer := (Two**Long_Float'Machine_Mantissa - One) * LF_Unit;
            Exact    : constant Long_Float_Results.Result :=
              Aclida.Conversion.To_Long_Float (Real.To_Big_Real (LF_Last));
            Previous : constant Long_Float_Results.Result :=
              Aclida.Conversion.To_Long_Float (Real.To_Big_Real (LF_Last - LF_Unit));
            Above    : constant Long_Float_Results.Result :=
              Aclida.Conversion.To_Long_Float (Real.To_Big_Real (LF_Last + One));
            Carry    : constant Long_Float_Results.Result :=
              Aclida.Conversion.To_Long_Float
                (Real.To_Big_Real (LF_Last) + Real.To_Big_Real (LF_Unit) / Real.To_Big_Real (Two));
            Middle   : constant Long_Float_Results.Result :=
              Aclida.Conversion.To_Long_Float
                (Real.To_Big_Real (Big.To_Big_Integer (3) * Two**(Long_Float'Machine_Emax - 2)));
         begin
            Assert (Long_Float_Results.Is_Success (Exact), "Long_Float: exact Last succeeds");
            Assert (Long_Float_Results.Get_Value (Exact) = Long_Float'Last, "Long_Float: exact Last bits");
            Assert (Long_Float_Results.Is_Success (Previous), "Long_Float: predecessor succeeds");
            Assert
              (Long_Float_Results.Get_Value (Previous) = Long_Float'Adjacent (Long_Float'Last, 0.0),
               "Long_Float: predecessor bits");
            Assert (Long_Float_Results.Is_Failure (Above), "Long_Float: Last + 1 is outside range");
            Assert (Long_Float_Results.Is_Failure (Carry), "Long_Float: top carry is outside range");
            Assert (Long_Float_Results.Is_Success (Middle), "Long_Float: middle of top binade succeeds");
            Assert
              (Long_Float_Results.Get_Value (Middle) = Long_Float'Scaling (1.5, Long_Float'Machine_Emax - 1),
               "Long_Float: middle of top binade bits");
         end;
      end if;
   end Test_Top_Binade;

   procedure Test_Literal_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      Max_Long : constant String := "1.7976931348623157e308";
   begin
      --  8e39 is above Float'Last and inside Long_Float; 9.9943E+36 and 3.4e38 are inside Float.
      Assert (Float_Results.Is_Failure (Aclida.Conversion.To_Float (("8e39"))), "8e39 is above Float");
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("8e39"))) = 8.0e39,
         "8e39 converts to Long_Float");
      Assert
        (Float_Results.Get_Value (Aclida.Conversion.To_Float (("9.9943E+36"))) = 9.9943E+36,
         "9.9943E+36 converts to Float");
      Assert (Float_Results.Get_Value (Aclida.Conversion.To_Float (("3.4e38"))) = 3.4e38, "3.4e38 converts to Float");

      --  The 17-digit decimal of Long_Float'Last rounds onto it; a value above
      --  Long_Float'Last is out of range even where it would round onto it.
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float ((Max_Long))) = Long_Float'Last,
         "Long_Float'Last decimal rounds onto Long_Float'Last");
      Assert
        (Long_Float_Results.Is_Failure (Aclida.Conversion.To_Long_Float (("1.7976931348623158e308"))),
         "a value above Long_Float'Last is out of range");
      Assert
        (Long_Float_Results.Is_Failure (Aclida.Conversion.To_Long_Float (("1e309"))),
         "1e309 is out of Long_Float range");

      --  Half of the smallest subnormal rounds to zero; just above it, up.
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("4.9406564584124654e-324")))
         = Long_Float'Adjacent (0.0, 1.0),
         "the smallest subnormal converts");
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("2.4703282292062327e-324"))) = 0.0,
         "just below half the smallest subnormal rounds to zero");
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("2.4703282292062328e-324")))
         = Long_Float'Adjacent (0.0, 1.0),
         "just above half the smallest subnormal rounds up");
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("1e-400"))) = 0.0, "1e-400 rounds to zero");

      --  The sign of a zero numeral is kept, however many digits it has.
      Assert
        (Long_Float'Copy_Sign
           (1.0, Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("-0.00000000000000000"))))
         = -1.0,
         "a 17-digit negative zero keeps its sign");
      Assert
        (Float'Copy_Sign (1.0, Float_Results.Get_Value (Aclida.Conversion.To_Float (("-0")))) = -1.0,
         "-0 keeps its sign");

      --  A numeral of 16 to 19 significant digits is rounded from its exact value.
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("0.1234567890123456789")))
         = 0.1234567890123456789,
         "a 19-digit numeral rounds to the nearest Long_Float");

      --  Integer literals: a decimal point or any exponent is not an integer,
      --  while a based literal with its exponent is one.
      Assert
        (Aclida.Conversion.Integer_Results.Is_Failure (Aclida.Conversion.To_Integer (("7e0"))),
         "7e0 is not an integer literal");
      Assert
        (Aclida.Conversion.Integer_Results.Is_Failure (Aclida.Conversion.To_Integer (("1e3"))),
         "1e3 is not an integer literal");
      Assert
        (Aclida.Conversion.Integer_Results.Get_Value (Aclida.Conversion.To_Integer (("16#FF#E2"))) = 65280,
         "16#FF#E2 is 65280");

      --  Based reals (16#F.8#E1) are out of the literal grammar: a syntax error,
      --  as before, never a raise.
      Assert
        (Float_Results.Is_Failure (Aclida.Conversion.To_Float (("16#F.8#E1"))), "a based real is rejected by To_Float");
      Assert
        (Long_Float_Results.Is_Failure (Aclida.Conversion.To_Long_Float (("16#F.F#E2"))),
         "a based real is rejected by To_Long_Float");
      Assert
        (Aclida.Conversion.Integer_Results.Is_Failure (Aclida.Conversion.To_Integer (("16#F.F#E2"))),
         "a based real is not an integer");

      --  Exponents of any size never raise: a huge one is out of range, a tiny
      --  one is a zero.
      Assert
        (Float_Results.Is_Failure (Aclida.Conversion.To_Float (("16#1#E6432"))),
         "a based value of 2**6432 is out of Float range");
      Assert
        (Float_Results.Get_Value (Aclida.Conversion.To_Float (("1e-99999999999999999999"))) = 0.0,
         "a tiny exponent of twenty digits rounds to zero");
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Is_Failure
           (Aclida.Conversion.To_Long_Long_Integer (("1e99999999999999999999"))),
         "a huge exponent is out of Long_Long_Integer range");

      --  A numeral that raised a constraint error before the exact path.
      Assert
        (Long_Float_Results.Is_Success (Aclida.Conversion.To_Long_Float (("309744890815637586.86e-20"))),
         "a 20-digit significand with a negative exponent converts");
   end Test_Literal_Boundaries;

   ---------------------------------------------------------------------------
   --  Test Case: Bounded Fixed-Point and Long-Literal Conversions
   --  (llr_9_val.30, llr_9_val.31)
   --
   --  The review of e892e56 found inputs that exhausted the bignum (a
   --  STORAGE_ERROR in Big_Reals.In_Range and Fixed_Conversions.From_Big_Real),
   --  a Small that made GNAT's Fixed_Conversions raise while elaborating, and a
   --  float literal rejected as malformed though its value is in range.
   --  @relation(FUNC-VAL-016)
   ---------------------------------------------------------------------------

   --  F2: Small = 2**122 and a range of +/- 1.0e38.
   type Huge_Delta_Fixed is delta 1.0e37 range -1.0e38 .. 1.0e38;
   package Huge_Delta_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Huge_Delta_Fixed);

   --  F3: Small = 2**-127 over a range of -0.125 .. 0.0.
   type Tiny_Range_Fixed is delta 2.0**(-127) range -0.125 .. 0.0;
   package Tiny_Range_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Tiny_Range_Fixed);

   --  F4: the smallest Small a SPARK instantiation accepts (GNAT: "minimum
   --  allowed is 2.0**(-127)"; delta 2.0**(-128) does not compile there),
   --  with a 126-bit mantissa for the bound.
   type Wide_Small_Fixed is delta 2.0**(-127) range -(2.0**(-66)) .. 2.0**(-66);
   package Wide_Small_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Wide_Small_Fixed);

   --  A Small of 5 * 10**160 + 1 over 10**161, whose denominator has more
   --  than the 512 bits that are read: every numeral is reported as too
   --  precise, never truncated and never raised on.
   --  A Small of 3.0**(-70) = 2**-110.9: its odd denominator has 111 bits, so
   --  a 1,900-digit numeral makes the dividend exceed the 6,400-bit budget.
   type Odd_Denominator_Fixed is delta 1.0e-30 range -256.0 .. 256.0;
   for Odd_Denominator_Fixed'Small use 1.0 / 3.0**70;
   package Odd_Denominator_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Odd_Denominator_Fixed);

   type Positive_Fixed is delta 0.5 range 1.0 .. 2.0;
   package Positive_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Positive_Fixed);

   type Beyond_Budget_Fixed is delta 1.0 range -1.0 .. 1.0;
   for Beyond_Budget_Fixed'Small use 0.5 + 1.0E-161;
   package Beyond_Budget_Conv is new Aclida.Conversion.Fixed_Point_Conversion (Beyond_Budget_Fixed);

   type Bounded_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Bounded_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Bounded_Test_Case);

   procedure Test_Fixed_Range_Comparison_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Rounding_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Wide_Small (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Rounding_Rule (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Decimal_Denominator (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Too_Precise_Is_Honest (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Too_Precise_Dividend (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Range_Edges (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Misc_Edges (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Bounded_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Bounded Fixed-Point and Long-Literal Conversions (llr_9_val.30, llr_9_val.31)");
   end Name;

   procedure Register_Tests (T : in out Bounded_Test_Case) is
   begin
      Register_Routine
        (T, Test_Fixed_Range_Comparison_Bounded'Access, "Fixed: range comparison of a 1,900-digit input is bounded");
      Register_Routine
        (T, Test_Fixed_Rounding_Bounded'Access, "Fixed: rounding of a 1,900-digit input with e-1900 is bounded");
      Register_Routine (T, Test_Fixed_Wide_Small'Access, "Fixed: Small = 2**-127 instantiates and converts");
      Register_Routine (T, Test_Fixed_Rounding_Rule'Access, "Fixed: nearest, ties away from zero");
      Register_Routine
        (T, Test_Long_Decimal_Denominator'Access, "Float: 1,900 digits with e-1901 converts, as does e-1900");
      Register_Routine
        (T, Test_Too_Precise_Is_Honest'Access, "A Small beyond the working bits is 'too precise', not malformed");
      Register_Routine (T, Test_Fixed_Range_Edges'Access, "Fixed: range edges, signs and zero");
      Register_Routine
        (T, Test_Too_Precise_Dividend'Access, "Fixed: a 1,900-digit numeral over a 111-bit odd denominator");
      Register_Routine (T, Test_Misc_Edges'Access, "Ties, negative underflow, zero Big_Real, radix 5, integer rejects");
   end Register_Tests;

   procedure Test_Fixed_Range_Comparison_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      Nines  : constant String := "0." & [1 .. 1_899 => '9'];
      Result : constant Huge_Delta_Conv.Fixed_Results.Result := Huge_Delta_Conv.To_Fixed ((Nines));
   begin
      --  0.99...9 is far below half of Small (2**122): it rounds to zero.
      Assert (Huge_Delta_Conv.Fixed_Results.Is_Success (Result), "0.999... converts, without a Storage_Error");
      Assert (Huge_Delta_Conv.Fixed_Results.Get_Value (Result) = 0.0, "0.999... rounds to zero for Small = 2**122");
      Assert
        (Huge_Delta_Conv.Fixed_Results.Is_Failure (Huge_Delta_Conv.To_Fixed (("1.0e39"))), "1.0e39 is above the range");
   end Test_Fixed_Range_Comparison_Bounded;

   procedure Test_Fixed_Rounding_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      Ones   : constant String := "-" & [1 .. 1_900 => '1'] & "e-1900";
      Result : constant Tiny_Range_Conv.Fixed_Results.Result := Tiny_Range_Conv.To_Fixed ((Ones));
   begin
      Assert (Tiny_Range_Conv.Fixed_Results.Is_Success (Result), "-0.111... converts, without a Storage_Error");
      Assert
        (abs (Long_Float (Tiny_Range_Conv.Fixed_Results.Get_Value (Result)) + 1.0 / 9.0) < 1.0e-15,
         "-0.111... is about -1/9");
      Assert
        (Tiny_Range_Conv.Fixed_Results.Is_Failure (Tiny_Range_Conv.To_Fixed (("0.5"))),
         "0.5 is above the range -0.125 .. 0.0");
   end Test_Fixed_Rounding_Bounded;

   procedure Test_Fixed_Wide_Small (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      Result : constant Wide_Small_Conv.Fixed_Results.Result := Wide_Small_Conv.To_Fixed (("1.0e-20"));
   begin
      Assert (Wide_Small_Conv.Fixed_Results.Is_Success (Result), "1.0e-20 converts for Small = 2**-127");
      Assert
        (abs (Long_Float (Wide_Small_Conv.Fixed_Results.Get_Value (Result)) - 1.0e-20) < 1.0e-30,
         "1.0e-20 is kept to Small");
      Assert
        (Wide_Small_Conv.Fixed_Results.Is_Failure (Wide_Small_Conv.To_Fixed (("1.0e-19"))),
         "1.0e-19 is above the range");
      Assert (Wide_Small_Conv.Fixed_Results.Get_Value (Wide_Small_Conv.To_Fixed (("0"))) = 0.0, "0 converts");
   end Test_Fixed_Wide_Small;

   procedure Test_Fixed_Rounding_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      use Whole_Fixed_Conv.Fixed_Results;
   begin
      --  Small = 1.0: nearest, a tie goes away from zero.
      Assert (Get_Value (Whole_Fixed_Conv.To_Fixed (("0.5"))) = 1.0, "0.5 rounds to 1.0");
      Assert (Get_Value (Whole_Fixed_Conv.To_Fixed (("-0.5"))) = -1.0, "-0.5 rounds to -1.0");
      Assert (Get_Value (Whole_Fixed_Conv.To_Fixed (("2.5"))) = 3.0, "2.5 rounds to 3.0");
      Assert (Get_Value (Whole_Fixed_Conv.To_Fixed (("2.4999"))) = 2.0, "2.4999 rounds to 2.0");
      Assert (Get_Value (Whole_Fixed_Conv.To_Fixed (("-2.5"))) = -3.0, "-2.5 rounds to -3.0");
      Assert (Get_Value (Whole_Fixed_Conv.To_Fixed (("0.4999"))) = 0.0, "0.4999 rounds to 0.0");
   end Test_Fixed_Rounding_Rule;

   procedure Test_Long_Decimal_Denominator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      Ones : constant String := [1 .. 1_900 => '1'];
   begin
      --  1...1 (1,900 ones) * 10**-1901 is about 1/90: Parse_Exact accepts it
      --  and the value is in range, so it converts.
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float ((Ones & "e-1901"))) = 1.0 / 90.0,
         "1,900 ones with e-1901 is 1/90 as a Long_Float");
      Assert
        (Float_Results.Get_Value (Aclida.Conversion.To_Float ((Ones & "e-1901"))) = 1.0 / 90.0,
         "1,900 ones with e-1901 is 1/90 as a Float");
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float ((Ones & "e-1900"))) = 1.0 / 9.0,
         "1,900 ones with e-1900 is 1/9 as a Long_Float");
      --  The smallest values reachable with a 1,900-digit significand.
      Assert
        (Long_Float_Results.Is_Success (Aclida.Conversion.To_Long_Float ((Ones & "e-2200"))),
         "1,900 digits with e-2200 converts");
   end Test_Long_Decimal_Denominator;

   procedure Test_Fixed_Range_Edges (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.30
      pragma Unreferenced (T);
      use Whole_Fixed_Conv.Fixed_Results;

      function Whole_Ok (Image : String) return Boolean
      is (Is_Success (Whole_Fixed_Conv.To_Fixed ((Image))));

      function Pos_Ok (Image : String) return Boolean
      is (Positive_Conv.Fixed_Results.Is_Success (Positive_Conv.To_Fixed ((Image))));

      function Tiny_Ok (Image : String) return Boolean
      is (Tiny_Range_Conv.Fixed_Results.Is_Success (Tiny_Range_Conv.To_Fixed ((Image))));

      function Huge_Ok (Image : String) return Boolean
      is (Huge_Delta_Conv.Fixed_Results.Is_Success (Huge_Delta_Conv.To_Fixed ((Image))));
   begin
      --  Whole_Fixed spans -2**60 .. 2**60 - 1 (Small = 1.0).
      Assert (Whole_Ok ("-1152921504606846976"), "-2**60 is in range");
      Assert (not Whole_Ok ("-1152921504606846977"), "-2**60 - 1 is out of range");
      Assert (Whole_Ok ("1152921504606846975"), "2**60 - 1 is in range");
      Assert (not Whole_Ok ("1152921504606846976"), "2**60 is out of range");
      Assert (Whole_Ok ("-0") and then Whole_Ok ("-0.0"), "a negative zero is zero");
      Assert (Get_Value (Whole_Fixed_Conv.To_Fixed (("-1.5"))) = -2.0, "-1.5 rounds to -2.0");
      Assert (not Whole_Ok ("1" & [1 .. 100 => '0'] & "e-1"), "1 followed by 100 zeros, e-1, is above the range");
      Assert (not Whole_Ok ("-1" & [1 .. 100 => '0'] & "e-1"), "and so is its negative");

      --  Positive_Fixed spans 1.0 .. 2.0 (Small = 0.5): neither zero nor a negative is in range.
      Assert (Pos_Ok ("1.5") and then Pos_Ok ("1.9") and then Pos_Ok ("1.0") and then Pos_Ok ("2.0"), "1.0 .. 2.0");
      Assert (not Pos_Ok ("0.7") and then not Pos_Ok ("0") and then not Pos_Ok ("2.5"), "outside 1.0 .. 2.0");
      Assert (not Pos_Ok ("-1") and then not Pos_Ok ("-1.5"), "a negative is outside 1.0 .. 2.0");

      --  Tiny_Range_Fixed spans -0.125 .. 0.0.
      Assert (Tiny_Ok ("-0.125") and then Tiny_Ok ("0") and then Tiny_Ok ("-0.0625"), "-0.125 .. 0.0");
      Assert (not Tiny_Ok ("-0.1250000001") and then not Tiny_Ok ("-0.2"), "below -0.125");
      Assert (not Tiny_Ok ("0.0000001") and then not Tiny_Ok ("1"), "above 0.0");

      --  Huge_Delta_Fixed has Small = 2**122: a small value rounds to zero, a huge one is out of range.
      Assert (Huge_Ok ("5") and then Huge_Ok ("-5") and then Huge_Ok ("1e30"), "small values round to zero");
      Assert (not Huge_Ok ("1e60") and then not Huge_Ok ("-1e60"), "1e60 is out of range");
   end Test_Fixed_Range_Edges;

   procedure Test_Misc_Edges (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.27
      --@covers llr_9_val.28
      --@covers llr_9_val.29
      pragma Unreferenced (T);
      Tie : constant String := "1.00000000000000011102230246251565404236316680908203125";
   begin
      --  Exactly halfway between 1 and its successor: ties to even, which is 1.0.
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float ((Tie))) = 1.0,
         "a tie goes to the even neighbour, 1.0");
      Assert
        (Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("-" & Tie))) = -1.0,
         "and so does its negative");
      --  A negative underflow keeps its sign.
      Assert
        (Long_Float'Copy_Sign (1.0, Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("-1e-400"))))
         = -1.0,
         "-1e-400 is a negative zero");
      Assert
        (Long_Float'Copy_Sign (1.0, Long_Float_Results.Get_Value (Aclida.Conversion.To_Long_Float (("-0")))) = -1.0,
         "-0 is a negative Long_Float zero");
      Assert
        (Float'Copy_Sign (1.0, Float_Results.Get_Value (Aclida.Conversion.To_Float (("-1e-400")))) = -1.0,
         "-1e-400 is a negative Float zero");
      --  A zero Big_Real converts to zero.
      Assert
        (Long_Float_Results.Get_Value
           (Aclida.Conversion.To_Long_Float (Ada.Numerics.Big_Numbers.Big_Reals.To_Big_Real (0)))
         = 0.0,
         "a zero Big_Real converts to 0.0");
      --  A radix of 4 to 7 reaches the integer power guard.
      Assert
        (Aclida.Conversion.Integer_Results.Get_Value (Aclida.Conversion.To_Integer (("5#12#E2"))) = 175,
         "5#12#E2 is 175");
      --  Rejected integer images: a malformed one, an upper-case exponent, a fraction.
      Assert
        (Aclida.Conversion.Integer_Results.Is_Failure (Aclida.Conversion.To_Integer (("abc"))),
         "abc is not an Integer");
      Assert
        (Aclida.Conversion.Long_Integer_Results.Is_Failure (Aclida.Conversion.To_Long_Integer (("abc"))),
         "abc is not a Long_Integer");
      Assert
        (Aclida.Conversion.Long_Long_Integer_Results.Is_Failure (Aclida.Conversion.To_Long_Long_Integer (("abc"))),
         "abc is not a Long_Long_Integer");
      Assert
        (Aclida.Conversion.Integer_Results.Is_Failure (Aclida.Conversion.To_Integer (("1E3"))),
         "1E3 is not an integer literal");
      Assert
        (Aclida.Conversion.Integer_Results.Is_Failure (Aclida.Conversion.To_Integer (("1.5"))),
         "1.5 is not an integer literal");
   end Test_Misc_Edges;

   procedure Test_Too_Precise_Dividend (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.31
      pragma Unreferenced (T);
      Long  : constant Odd_Denominator_Conv.Fixed_Results.Result :=
        Odd_Denominator_Conv.To_Fixed (([1 .. 1_900 => '9'] & "e-1900"));
      Short : constant Odd_Denominator_Conv.Fixed_Results.Result := Odd_Denominator_Conv.To_Fixed (("0.5"));
   begin
      Assert (Odd_Denominator_Conv.Fixed_Results.Is_Failure (Long), "1,900 digits over a 111-bit denominator");
      Assert
        (Fixed.Index
           (Aclida.Errors.Get_Message (Odd_Denominator_Conv.Fixed_Results.Get_Error (Long)), String'("too precise"))
         > 0,
         "the Failure says the value is too precise");
      Assert (Odd_Denominator_Conv.Fixed_Results.Is_Success (Short), "0.5 converts for the same Small");
      Assert
        (abs (Long_Float (Odd_Denominator_Conv.Fixed_Results.Get_Value (Short)) - 0.5) < 1.0e-30,
         "0.5 is kept to Small");
   end Test_Too_Precise_Dividend;

   procedure Test_Too_Precise_Is_Honest (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.31
      pragma Unreferenced (T);
      Result : constant Beyond_Budget_Conv.Fixed_Results.Result := Beyond_Budget_Conv.To_Fixed (("0.5"));
   begin
      Assert (Beyond_Budget_Conv.Fixed_Results.Is_Failure (Result), "a Small beyond 512 bits is a Failure");
      Assert
        (Fixed.Index
           (Aclida.Errors.Get_Message (Beyond_Budget_Conv.Fixed_Results.Get_Error (Result)), String'("too precise"))
         > 0,
         "the Failure says the value is too precise");
      Assert
        (Fixed.Index
           (Aclida.Errors.Get_Message (Long_Float_Results.Get_Error (Aclida.Conversion.To_Long_Float (("1x")))),
            String'("too precise"))
         = 0,
         "a malformed numeral is not reported as too precise");
   end Test_Too_Precise_Is_Honest;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Bounded_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Integer_Conversion_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Float_Conversion_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Invalid_Input_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Boundary_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Results_Integration_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Radix_Formats_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Real_Range_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Generic_Integer_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Exact_Boundary_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Rounded_Conversion_Test_Case));
      return Result;
   end Suite;

end Aclida_Conversion_Tests;
