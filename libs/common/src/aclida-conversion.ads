-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Formally verified String_Type-to-number conversion using Vaton library.
--
--  @description
--  This package wraps the Vaton library to provide type-safe, exception-free
--  String_Type-to-number conversion. All conversions return Result types that
--  indicate success or failure without raising exceptions.
--
--  Vaton provides SPARK-proven AoRTE (Absence of Run-Time Errors) for:
--    - Integer, Long_Integer conversions (fully proven)
--    - Float, Long_Float, Long_Long_Float conversions (partial proofs)
--    - Long_Long_Integer conversions (partial proofs)
--
--  This follows ADR-0008 (Vaton Integration) for SPARK Gold compatibility.
--
--  @note
--  Fixed_Point types are supported via Float conversion with range checking.
--  Float and Long_Long_Integer conversions have reduced SPARK assurance.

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
   --  Returns Success with the value or Failure with error message
   --  Supports: decimal digits, optional leading minus sign, underscores
   function To_Integer (Source : String_Type) return Integer_Results.Result;

   --  Converts a String_Type to Standard.Long_Integer
   --  Returns Success with the value or Failure with error message
   function To_Long_Integer (Source : String_Type) return Long_Integer_Results.Result;

   --  Converts a String_Type to Standard.Long_Long_Integer
   --  Returns Success with the value or Failure with error message
   --  Note: SPARK proofs are partial for this type
   function To_Long_Long_Integer (Source : String_Type) return Long_Long_Integer_Results.Result;

   ---------------------------------------------------------------------------
   --  Floating-Point Conversion Functions
   ---------------------------------------------------------------------------

   --  Converts a String_Type to Standard.Float
   --  Returns Success with the value or Failure with error message
   --  Supports: decimal digits, decimal point, exponent (e/E), signs
   --  Note: SPARK proofs are partial for floating-point
   function To_Float (Source : String_Type) return Float_Results.Result;

   --  Converts a String_Type to Standard.Long_Float
   --  Returns Success with the value or Failure with error message
   --  Note: SPARK proofs are partial for floating-point
   function To_Long_Float (Source : String_Type) return Long_Float_Results.Result;

   --  Converts a String_Type to Standard.Long_Long_Float
   --  Returns Success with the value or Failure with error message
   --  Note: SPARK proofs are partial for floating-point
   function To_Long_Long_Float (Source : String_Type) return Long_Long_Float_Results.Result;

   ---------------------------------------------------------------------------
   --  Generic Fixed-Point Conversion
   ---------------------------------------------------------------------------

   --  Generic function for converting String_Type to fixed-point types
   --  Converts via Long_Float and checks range constraints
   generic
      type Fixed_Type is delta <>;
   package Fixed_Point_Conversion is

      --  Result type for fixed-point conversions
      package Fixed_Results is new
        Aclida.Results (Success_Type => Fixed_Type, Error_Type => Aclida.Errors.String_Error);

      --  Converts a String_Type to the specified fixed-point type
      --  Returns Success with the value or Failure with error message
      --  The value is first parsed as Long_Float, then converted to Fixed_Type
      --  Range checking ensures the value fits in the fixed-point type
      function To_Fixed (Source : String_Type) return Fixed_Results.Result;

   end Fixed_Point_Conversion;

end Aclida.Conversion;
