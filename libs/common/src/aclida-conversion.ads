-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Type-safe UTF-8 text-to-number conversion with multi-radix support.
--
--  @description
--  This package provides type-safe, exception-free UTF-8 text-to-number
--  conversion. All conversions return Result types that indicate success
--  or failure without raising exceptions.
--
--  Parsing is delegated to Radix_Literals.Parse_Exact, which returns the exact
--  value of a numeral as a significand, a radix and a scale: the value is
--  significand * radix**scale, with no rounding. Every conversion works on
--  that exact value, so no result depends on the platform's float types, and
--  no conversion raises on caller data. Every conversion function accepts:
--    - Decimal integers and floats:  "-1_000", "3.14", "1.5e2"
--    - Hexadecimal (C-style):        "0xDEAD_BEEF", "0xFF"
--    - Octal   (C-style):            "0o377"
--    - Binary  (C-style):            "0b1010_1010"
--    - Ada based:                    "16#FF#", "2#1010#"
--    - Ada based with exponent:      "16#FF#E2"  (= 65280)
--
--  Underscore separators are permitted inside any digit run. A leading
--  '+' or '-' is accepted on every path, and "-0" and "-0.0" keep their sign.
--
--  Integer conversions accept a decimal literal with neither a decimal point
--  nor an exponent ("1e3", "1.0" and "7e0" are not integers), and every based
--  literal. A value outside the target range, or a non-integer, is a Failure.
--
--  Floating-point conversions round the exact value to nearest, ties to even.
--  A value above the target's 'Last is Out_Of_Range even when it would round
--  onto 'Last. A value below half the smallest subnormal converts to a zero
--  carrying the sign of the numeral. Fixed-point conversions round the exact
--  value to the nearest multiple of the type's Small, ties away from zero,
--  and fail when the exact value, before rounding, is outside 'First .. 'Last.
--
--  Limits, all of them Failures (none raises). The numeral reader accepts a
--  significand of at most 1,900 digits (below 10**1900, 6,311 bits) and an
--  exponent written with at most 1,900 digits; beyond either, the numeral is
--  Invalid_Format, however small or large its value. Within those limits the
--  exponent is read exactly: a huge one is Out_Of_Range, a tiny one a zero.
--  Every operand stays below 6,400 bits, under GNAT's Big_Integer capacity
--  (KI-043): a decimal denominator is kept as 5**K with the 2**K in a binary
--  exponent, so every decimal literal in range converts. A conversion whose
--  exact operands would still exceed that budget, which only a fixed-point
--  type whose Small has a numerator or a denominator of more than 512 bits
--  can cause, is a Failure saying the value is "too precise to convert
--  exactly", distinct from Invalid_Format (llr_9_val.31).
--
--  See ADR-0008 (Vaton Integration) and ADR-0021 (Radix_Literals front-end)
--  for the design rationale.
--
--  @note
--  Fixed_Point types are converted exactly (bounded Big_Integer arithmetic on
--  the mantissa, no Float and no Big_Real intermediate) with range checking
--  against the fixed-point bounds. GNAT accepts a Small from 2.0**(-127) to
--  2.0**127 in these generics.
--  Float and Long_Long_Integer conversions have reduced SPARK assurance.

with Ada.Numerics.Big_Numbers.Big_Reals;

with Aclida.Results;
with Aclida.Errors;
with Aclida.UTF_8; use Aclida.UTF_8;

package Aclida.Conversion
  with SPARK_Mode
is

   --  The frame that a failure text adds to the caller's text (Framed in the
   --  body): a fixed prefix, then the text, then a fixed suffix.
   --
   --  MAX_PREFIX_LENGTH is the longest prefix literal passed to Framed: the
   --  literal "Value out of Long_Long_Integer range or not an integer: '" (57
   --  octets, To_Long_Long_Integer), and every Failure_Prefix literal is shorter
   --  (the longest, "Value too precise to convert exactly to fixed-point: '", is
   --  54).
   --
   --  MAX_SUFFIX_LENGTH is the longest suffix literal passed to Framed: " range"
   --  (6 octets, the generic Convert_Exact_Result); the failure texts use "'" (1).
   --
   --  MAX_FRAME_LENGTH is the sum of the two bounds: the prefix and the suffix
   --  together add at most this many octets to the text (the bound that Framed
   --  states; no call adds both maxima at once).
   MAX_PREFIX_LENGTH : constant Natural := 57;
   MAX_SUFFIX_LENGTH : constant Natural := 6;
   MAX_FRAME_LENGTH  : constant Natural := MAX_PREFIX_LENGTH + MAX_SUFFIX_LENGTH;

   --  The longest text a conversion reads (the precondition of every entry point
   --  that takes UTF_8_String): the text plus its failure frame fits in Natural.
   --  A caller proves the bound, or tests it first.
   MAX_INPUT_LENGTH : constant Natural := Natural'Last - MAX_FRAME_LENGTH;

   ---------------------------------------------------------------------------
   --  Result Type Instantiations
   ---------------------------------------------------------------------------

   --  Result type for Standard.Integer conversions
   package Integer_Results is new Aclida.Results (Success_Type => Integer, Error_Type => Aclida.Errors.String_Error);

   --  Result type for Standard.Long_Integer conversions
   package Long_Integer_Results is new
     Aclida.Results (Success_Type => Long_Integer, Error_Type => Aclida.Errors.String_Error);

   --  Result type for Standard.Long_Long_Integer conversions
   --  Note: SPARK proofs are partial for Long_Long_Integer
   package Long_Long_Integer_Results is new
     Aclida.Results (Success_Type => Long_Long_Integer, Error_Type => Aclida.Errors.String_Error);

   --  Result type for Standard.Float conversions
   --  Note: SPARK proofs are partial for Float
   package Float_Results is new Aclida.Results (Success_Type => Float, Error_Type => Aclida.Errors.String_Error);

   --  Result type for Standard.Long_Float conversions
   --  Note: SPARK proofs are partial for Long_Float
   package Long_Float_Results is new
     Aclida.Results (Success_Type => Long_Float, Error_Type => Aclida.Errors.String_Error);

   ---------------------------------------------------------------------------
   --  Integer Conversion Functions
   ---------------------------------------------------------------------------

   --  Converts a UTF-8 text (UTF_8_String) to Standard.Integer
   --  Returns Success with the value or Failure with error message.
   --  Accepts every Radix_Literals integer form (decimal, 0x/0o/0b, Ada
   --  based literals with an optional exponent, a leading sign,
   --  underscores) and ignores leading and trailing spaces, as T'Value
   --  does.  @relation(FUNC-VAL-016)
   function To_Integer (Source : UTF_8_String) return Integer_Results.Result
   with Pre => Source'Length <= MAX_INPUT_LENGTH;

   --  Converts a UTF-8 text (UTF_8_String) to Standard.Long_Integer
   --  Returns Success with the value or Failure with error message.
   --  Accepts the same integer forms and ignores surrounding spaces like
   --  To_Integer.  @relation(FUNC-VAL-016)
   function To_Long_Integer (Source : UTF_8_String) return Long_Integer_Results.Result
   with Pre => Source'Length <= MAX_INPUT_LENGTH;

   --  Converts a UTF-8 text (UTF_8_String) to Standard.Long_Long_Integer
   --  Returns Success with the value or Failure with error message
   --  Accepts the same integer forms and ignores surrounding spaces like
   --  To_Integer.
   --  Note: SPARK proofs are partial for this type
   function To_Long_Long_Integer (Source : UTF_8_String) return Long_Long_Integer_Results.Result
   with Pre => Source'Length <= MAX_INPUT_LENGTH;

   ---------------------------------------------------------------------------
   --  Floating-Point Conversion Functions
   ---------------------------------------------------------------------------

   --  Converts a UTF-8 text (UTF_8_String) to Standard.Float
   --  Returns Success with the value rounded to nearest, or Failure when
   --  Source is not a number or lies outside Float'First .. Float'Last
   --  (a value just above Float'Last is rejected, not rounded onto it)
   --  Supports: decimal digits, decimal point, exponent (e/E), signs
   --  Ignores leading and trailing spaces, as T'Value does
   --  Note: SPARK proofs are partial for floating-point
   function To_Float (Source : UTF_8_String) return Float_Results.Result
   with Pre => Source'Length <= MAX_INPUT_LENGTH;

   --  Converts a UTF-8 text (UTF_8_String) to Standard.Long_Float
   --  Returns Success with the value rounded to nearest, or Failure when
   --  Source is not a number or lies outside Long_Float'First ..
   --  Long_Float'Last.  Ignores leading and trailing spaces, as T'Value does
   --  Note: SPARK proofs are partial for floating-point
   function To_Long_Float (Source : UTF_8_String) return Long_Float_Results.Result
   with Pre => Source'Length <= MAX_INPUT_LENGTH;

   --  Exact rational entry points. Round to nearest, ties to even, with
   --  the same target-range contract as the corresponding string overload.
   --  These do not pass through the numeral parser or its digit limit.
   function To_Float (Source : Ada.Numerics.Big_Numbers.Big_Reals.Valid_Big_Real) return Float_Results.Result;

   function To_Long_Float (Source : Ada.Numerics.Big_Numbers.Big_Reals.Valid_Big_Real) return Long_Float_Results.Result;

   ---------------------------------------------------------------------------
   --  Generic Integer Conversions (any signed or modular type)
   ---------------------------------------------------------------------------

   --  Converts a UTF-8 text (UTF_8_String) to any signed integer type.  Accepts every
   --  Radix_Literals integer form (decimal, 0x/0o/0b, Ada based literals
   --  with an optional exponent, a leading sign, underscores) and ignores
   --  leading and trailing spaces, as T'Value does.  The value is converted
   --  exactly, through a big integer, so every Integer_Type range is
   --  covered; a value outside Integer_Type'First .. Integer_Type'Last, or
   --  a non-integer numeral, is a Failure.  @relation(FUNC-VAL-016)
   generic
      type Integer_Type is range <>;
   package Signed_Conversion is

      package Signed_Results is new
        Aclida.Results (Success_Type => Integer_Type, Error_Type => Aclida.Errors.String_Error);

      function To_Signed (Source : UTF_8_String) return Signed_Results.Result
      with Pre => Source'Length <= MAX_INPUT_LENGTH;

   end Signed_Conversion;

   --  Converts a UTF-8 text (UTF_8_String) to any modular type, with the literal forms of
   --  Signed_Conversion.  The whole range 0 .. Modular_Type'Last is covered,
   --  including values beyond Long_Long_Integer'Last (mod 2**64); a negative
   --  value is out of range (Failure), never wrapped.  @relation(FUNC-VAL-016)
   generic
      type Modular_Type is mod <>;
   package Modular_Conversion is

      package Modular_Results is new
        Aclida.Results (Success_Type => Modular_Type, Error_Type => Aclida.Errors.String_Error);

      function To_Modular (Source : UTF_8_String) return Modular_Results.Result
      with Pre => Source'Length <= MAX_INPUT_LENGTH;

   end Modular_Conversion;

   ---------------------------------------------------------------------------
   --  Generic Fixed-Point Conversion
   ---------------------------------------------------------------------------

   --  Generic function for converting UTF_8_String to fixed-point types
   --  Converts the numeral exactly (no Long_Float intermediate) and
   --  range-checks it against Fixed_Type'First .. Fixed_Type'Last
   generic
      type Fixed_Type is delta <>;
   package Fixed_Point_Conversion is

      --  Result type for fixed-point conversions
      package Fixed_Results is new
        Aclida.Results (Success_Type => Fixed_Type, Error_Type => Aclida.Errors.String_Error);

      --  Converts a UTF-8 text (UTF_8_String) to the specified fixed-point type
      --  Returns Success with the value or Failure with error message
      --  The numeral is converted exactly (no Long_Float intermediate) and
      --  range-checked against Fixed_Type'First .. Fixed_Type'Last, so a
      --  literal beyond Long_Float'Range yields the fixed-point range
      --  failure (or succeeds for an in-range wide fixed type).
      --  Ignores leading and trailing spaces, as T'Value does
      function To_Fixed (Source : UTF_8_String) return Fixed_Results.Result
      with Pre => Source'Length <= MAX_INPUT_LENGTH;

   end Fixed_Point_Conversion;

end Aclida.Conversion;
