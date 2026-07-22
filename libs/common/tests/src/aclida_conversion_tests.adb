-------------------------------------------------------------------------------
--  Aclida_Conversion_Tests - Unit Tests for Aclida.Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Test_Cases.Registration;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;    use String_Types;
with Aclida.Conversion;
with Aclida.Errors;

package body Aclida_Conversion_Tests is

   use AUnit.Test_Cases.Registration;

   --  Import conversion result packages
   use Aclida.Conversion.Integer_Results;
   use Aclida.Conversion.Long_Integer_Results;
   use Aclida.Conversion.Float_Results;
   use Aclida.Conversion.Long_Float_Results;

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
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("42"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should successfully parse positive integer");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 42, "Value should be 42");
   end Test_Positive_Integer;

   procedure Test_Negative_Integer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("-123"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should successfully parse negative integer");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = -123, "Value should be -123");
   end Test_Negative_Integer;

   procedure Test_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("0"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should successfully parse zero");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 0, "Value should be 0");
   end Test_Zero;

   procedure Test_Integer_With_Underscore (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer (To_String_Type ("1_000_000"));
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
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (To_String_Type ("3.14"));
   begin
      Assert (Aclida.Conversion.Float_Results.Is_Success (R), "Should successfully parse simple float");
      --  Use approximate comparison for floating point
      Assert (abs (Aclida.Conversion.Float_Results.Get_Value (R) - 3.14) < 0.001, "Value should be approximately 3.14");
   end Test_Simple_Float;

   procedure Test_Scientific_Notation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (To_String_Type ("1.5e2"));
   begin
      Assert (Aclida.Conversion.Float_Results.Is_Success (R), "Should successfully parse scientific notation");
      Assert
        (abs (Aclida.Conversion.Float_Results.Get_Value (R) - 150.0) < 0.001, "Value should be approximately 150.0");
   end Test_Scientific_Notation;

   procedure Test_Integer_As_Float (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (To_String_Type ("42"));
   begin
      Assert (Aclida.Conversion.Float_Results.Is_Success (R), "Should successfully parse integer as float");
      Assert (abs (Aclida.Conversion.Float_Results.Get_Value (R) - 42.0) < 0.001, "Value should be approximately 42.0");
   end Test_Integer_As_Float;

   procedure Test_Negative_Float (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Float_Results.Result := Aclida.Conversion.To_Float (To_String_Type ("-2.5"));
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
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type (""));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Empty string should fail conversion");
   end Test_Empty_String;

   procedure Test_Non_Numeric (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("abc"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Non-numeric string should fail conversion");
   end Test_Non_Numeric;

   procedure Test_Malformed_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer (To_String_Type ("12.34.56"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Malformed number should fail conversion");
   end Test_Malformed_Number;

   procedure Test_Float_As_Integer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("3.14"));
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
      pragma Unreferenced (T);
      --  Test a value that fits in Long_Integer but not Integer
      R : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer (To_String_Type ("3000000000"));
   begin
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (R), "Should successfully parse large long integer");
      Assert (Aclida.Conversion.Long_Integer_Results.Get_Value (R) = 3_000_000_000, "Value should be 3000000000");
   end Test_Long_Integer_Conversion;

   procedure Test_Long_Float_Precision (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Long_Float_Results.Result :=
        Aclida.Conversion.To_Long_Float (To_String_Type ("3.141592653589793"));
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
   procedure Test_Success_Predicates (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Results_Integration_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Results Integration");
   end Name;

   procedure Register_Tests (T : in out Results_Integration_Test_Case) is
   begin
      Register_Routine (T, Test_Error_Message_Content'Access, "Test Error Message Content");
      Register_Routine (T, Test_Success_Predicates'Access, "Test Success Predicates");
   end Register_Tests;

   procedure Test_Error_Message_Content (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R   : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer (To_String_Type ("invalid"));
      Err : Aclida.Errors.String_Error;
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "Invalid input should fail");
      Err := Aclida.Conversion.Integer_Results.Get_Error (R);
      --  Error message should contain the invalid input
      Assert (Length (Aclida.Errors.Get_Message (Err)) > 0, "Error message should not be empty");
   end Test_Error_Message_Content;

   procedure Test_Success_Predicates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R_Ok  : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("100"));
      R_Err : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer (To_String_Type ("not_a_number"));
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
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("0xFF"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 0xFF");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 255, "0xFF should equal 255");
   end Test_Hex_Prefix;

   procedure Test_Hex_Prefix_Underscored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Long_Integer_Results.Result :=
        Aclida.Conversion.To_Long_Integer (To_String_Type ("0xDEAD_BEEF"));
   begin
      Assert (Aclida.Conversion.Long_Integer_Results.Is_Success (R), "Should parse 0xDEAD_BEEF");
      Assert
        (Aclida.Conversion.Long_Integer_Results.Get_Value (R) = 16#DEAD_BEEF#,
         "0xDEAD_BEEF should equal 16#DEAD_BEEF#");
   end Test_Hex_Prefix_Underscored;

   procedure Test_Octal_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("0o377"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 0o377");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 255, "0o377 should equal 255");
   end Test_Octal_Prefix;

   procedure Test_Binary_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer (To_String_Type ("0b1010_1010"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 0b1010_1010");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 170, "0b1010_1010 should equal 170");
   end Test_Binary_Prefix;

   procedure Test_Ada_Based_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("16#FF#"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 16#FF#");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = 255, "16#FF# should equal 255");
   end Test_Ada_Based_Literal;

   procedure Test_Ada_Based_With_Exponent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result :=
        Aclida.Conversion.To_Integer (To_String_Type ("16#FF#E2"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse 16#FF#E2");
      Assert
        (Aclida.Conversion.Integer_Results.Get_Value (R) = 65_280,
         "16#FF#E2 should equal 65280 (255 * 16**2)");
   end Test_Ada_Based_With_Exponent;

   procedure Test_Negative_Hex_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("-0x10"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Success (R), "Should parse -0x10");
      Assert (Aclida.Conversion.Integer_Results.Get_Value (R) = -16, "-0x10 should equal -16");
   end Test_Negative_Hex_Prefix;

   procedure Test_Invalid_Digit_For_Base (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  '9' is not a valid octal digit; radix_literals must reject it.
      R : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (To_String_Type ("0o9"));
   begin
      Assert (Aclida.Conversion.Integer_Results.Is_Failure (R), "0o9 should fail (9 is not a valid octal digit)");
   end Test_Invalid_Digit_For_Base;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Integer_Conversion_Test_Case);
      Result.Add_Test (new Float_Conversion_Test_Case);
      Result.Add_Test (new Invalid_Input_Test_Case);
      Result.Add_Test (new Boundary_Test_Case);
      Result.Add_Test (new Results_Integration_Test_Case);
      Result.Add_Test (new Radix_Formats_Test_Case);
      return Result;
   end Suite;

end Aclida_Conversion_Tests;
