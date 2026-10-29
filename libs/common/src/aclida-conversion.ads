-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Type-safe String_Type-to-number conversion with multi-radix support.
--
--  @description
--  This package provides type-safe, exception-free String_Type-to-number
--  conversion. All conversions return Result types that indicate success
--  or failure without raising exceptions.
--
--  Parsing is delegated to the Radix_Literals library, which layers a
--  radix-aware front-end (0x/0o/0b prefixes and Ada-style based literals
--  such as 16#FF# or 16#FF#E2) on top of Vaton's verified decimal engine.
--  Every conversion function therefore accepts:
--    - Decimal integers and floats:  "-1_000", "3.14", "1.5e2"
--    - Hexadecimal (C-style):        "0xDEAD_BEEF", "0xFF"
--    - Octal   (C-style):            "0o377"
--    - Binary  (C-style):            "0b1010_1010"
--    - Ada based:                    "16#FF#", "2#1010#"
--    - Ada based with exponent:      "16#FF#E2"  (= 65280)
--
--  Underscore separators are permitted inside any digit run. A leading
--  '+' or '-' is accepted on every path.
--
--  Vaton still provides SPARK-proven AoRTE (Absence of Run-Time Errors) for:
--    - Integer, Long_Integer conversions (fully proven)
--    - Float, Long_Float, Long_Long_Float conversions (partial proofs)
--    - Long_Long_Integer conversions (partial proofs)
--
--  Floating-point targets accept every kind Vaton returns, including the
--  Big_Real / Big_Integer it falls back to when a numeral has more
--  significant digits than Long_Long_Float keeps (15 on aarch64, 18 on
--  x86_64): the exact value is range-checked, then rounded to nearest, so
--  results do not depend on the platform's float types.
--  GNAT 15's Big_Integer runtime is limited to 6,432 bits (201 32-bit
--  limbs). Before parsing, this package checks a conservative allocation
--  budget: mantissa digit count plus absolute exponent <= 1,900 for decimal
--  input, or <= 1,500 for based/prefixed input. Inputs beyond this budget
--  return the existing invalid-number-format error, without constructing a
--  bignum. This includes 1e5000, 1e-5000 and 5,000-digit mantissas.
--  On x86_64, this restricts accepted exact inputs below the full 80-bit
--  Long_Long_Float range: its 16,384-bit top binade cannot be represented
--  as a GNAT Big_Real. See KI-043 in docs/known-issues.md.
--
--  See ADR-0008 (Vaton Integration) and ADR-0021 (Radix_Literals front-end)
--  for the design rationale.
--
--  @note
--  Fixed_Point types are converted exactly (no Float intermediate) with
--  range checking against the fixed-point bounds.
--  Float and Long_Long_Integer conversions have reduced SPARK assurance.

with Ada.Numerics.Big_Numbers.Big_Reals;

with Aclida.Results;
with Aclida.Errors;
with String_Types; use String_Types;

package Aclida.Conversion
  with SPARK_Mode
is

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

   --  Result type for Standard.Long_Long_Float conversions
   --  Note: SPARK proofs are partial for Long_Long_Float
   package Long_Long_Float_Results is new
     Aclida.Results (Success_Type => Long_Long_Float, Error_Type => Aclida.Errors.String_Error);

   ---------------------------------------------------------------------------
   --  Integer Conversion Functions
   ---------------------------------------------------------------------------

   --  Converts a String_Type to Standard.Integer
   --  Returns Success with the value or Failure with error message.
   --  Accepts every Radix_Literals integer form (decimal, 0x/0o/0b, Ada
   --  based literals with an optional exponent, a leading sign,
   --  underscores) and ignores leading and trailing spaces, as T'Value
   --  does.  @relation(FUNC-VAL-016)
   function To_Integer (Source : String_Type) return Integer_Results.Result;

   --  Converts a String_Type to Standard.Long_Integer
   --  Returns Success with the value or Failure with error message.
   --  Accepts the same integer forms and ignores surrounding spaces like
   --  To_Integer.  @relation(FUNC-VAL-016)
   function To_Long_Integer (Source : String_Type) return Long_Integer_Results.Result;

   --  Converts a String_Type to Standard.Long_Long_Integer
   --  Returns Success with the value or Failure with error message
   --  Accepts the same integer forms and ignores surrounding spaces like
   --  To_Integer.
   --  Note: SPARK proofs are partial for this type
   function To_Long_Long_Integer (Source : String_Type) return Long_Long_Integer_Results.Result;

   ---------------------------------------------------------------------------
   --  Floating-Point Conversion Functions
   ---------------------------------------------------------------------------

   --  Converts a String_Type to Standard.Float
   --  Returns Success with the value rounded to nearest, or Failure when
   --  Source is not a number or lies outside Float'First .. Float'Last
   --  (a value just above Float'Last is rejected, not rounded onto it)
   --  Supports: decimal digits, decimal point, exponent (e/E), signs
   --  Ignores leading and trailing spaces, as T'Value does
   --  Note: SPARK proofs are partial for floating-point
   function To_Float (Source : String_Type) return Float_Results.Result;

   --  Converts a String_Type to Standard.Long_Float
   --  Returns Success with the value rounded to nearest, or Failure when
   --  Source is not a number or lies outside Long_Float'First ..
   --  Long_Float'Last.  Ignores leading and trailing spaces, as T'Value does
   --  Note: SPARK proofs are partial for floating-point
   function To_Long_Float (Source : String_Type) return Long_Float_Results.Result;

   --  Converts a String_Type to Standard.Long_Long_Float
   --  Returns Success with the value rounded to nearest, or Failure when
   --  Source is not a number or lies outside Long_Long_Float'First ..
   --  Long_Long_Float'Last.  Ignores leading and trailing spaces, as T'Value
   --  does
   --  Note: SPARK proofs are partial for floating-point
   function To_Long_Long_Float (Source : String_Type) return Long_Long_Float_Results.Result;

   --  Exact rational entry points. Round to nearest, ties to even, with
   --  the same target-range contract as the corresponding string overload.
   --  These do not pass through the numeral parser or its digit limit.
   function To_Float (Source : Ada.Numerics.Big_Numbers.Big_Reals.Valid_Big_Real) return Float_Results.Result;

   function To_Long_Float (Source : Ada.Numerics.Big_Numbers.Big_Reals.Valid_Big_Real) return Long_Float_Results.Result;

   function To_Long_Long_Float
     (Source : Ada.Numerics.Big_Numbers.Big_Reals.Valid_Big_Real) return Long_Long_Float_Results.Result;

   ---------------------------------------------------------------------------
   --  Generic Integer Conversions (any signed or modular type)
   ---------------------------------------------------------------------------

   --  Converts a String_Type to any signed integer type.  Accepts every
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

      function To_Signed (Source : String_Type) return Signed_Results.Result;

   end Signed_Conversion;

   --  Converts a String_Type to any modular type, with the literal forms of
   --  Signed_Conversion.  The whole range 0 .. Modular_Type'Last is covered,
   --  including values beyond Long_Long_Integer'Last (mod 2**64); a negative
   --  value is out of range (Failure), never wrapped.  @relation(FUNC-VAL-016)
   generic
      type Modular_Type is mod <>;
   package Modular_Conversion is

      package Modular_Results is new
        Aclida.Results (Success_Type => Modular_Type, Error_Type => Aclida.Errors.String_Error);

      function To_Modular (Source : String_Type) return Modular_Results.Result;

   end Modular_Conversion;

   ---------------------------------------------------------------------------
   --  Generic Fixed-Point Conversion
   ---------------------------------------------------------------------------

   --  Generic function for converting String_Type to fixed-point types
   --  Converts the numeral exactly (no Long_Float intermediate) and
   --  range-checks it against Fixed_Type'First .. Fixed_Type'Last
   generic
      type Fixed_Type is delta <>;
   package Fixed_Point_Conversion is

      --  Result type for fixed-point conversions
      package Fixed_Results is new
        Aclida.Results (Success_Type => Fixed_Type, Error_Type => Aclida.Errors.String_Error);

      --  Converts a String_Type to the specified fixed-point type
      --  Returns Success with the value or Failure with error message
      --  The numeral is converted exactly (no Long_Float intermediate) and
      --  range-checked against Fixed_Type'First .. Fixed_Type'Last, so a
      --  literal beyond Long_Float'Range yields the fixed-point range
      --  failure (or succeeds for an in-range wide fixed type).
      --  Ignores leading and trailing spaces, as T'Value does
      function To_Fixed (Source : String_Type) return Fixed_Results.Result;

   end Fixed_Point_Conversion;

end Aclida.Conversion;
