-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Numerics.Big_Numbers.Big_Reals;
with String_Types; use String_Types;
with Vaton;
with Radix_Literals;

package body Aclida.Conversion
  with SPARK_Mode
is

   package Big_Reals renames Ada.Numerics.Big_Numbers.Big_Reals;

   use type Vaton.Number_Kind;
   use type Radix_Literals.Parse_Status;

   ---------------------------------------------------------------------------
   --  Internal Helper: Parse String to Vaton.Number
   ---------------------------------------------------------------------------

   --  Delegates to Radix_Literals.Parse so every conversion inherits
   --  multi-radix support out of the box: decimal, 0x/0o/0b prefixes,
   --  and Ada-style based literals (e.g. 16#FF#, 16#FF#E2). The parser
   --  returns a Vaton.Number, so the discriminant-dispatch logic in the
   --  To_* functions below is unchanged.
   --
   --  Numeric literals are pure ASCII, so As_UTF_8 preserves them
   --  byte-for-byte on every anystrings backend. Any parse failure
   --  (syntax, overflow, storage) is folded into Vaton.NaN, matching
   --  the pre-existing failure signalling contract.
   function Parse_String (Source : String_Type) return Vaton.Number is
      Bytes  : constant String := As_UTF_8 (Source);
      Parsed : constant Radix_Literals.Parse_Result := Radix_Literals.Parse (Bytes);
   begin
      if Parsed.Status = Radix_Literals.Ok then
         return Parsed.Value;
      else
         return (Kind => Vaton.NaN);
      end if;
   end Parse_String;

   ---------------------------------------------------------------------------
   --  Internal Helper: Vaton.Number to a Floating-Point Type
   ---------------------------------------------------------------------------

   --  Outcome of Convert_To_Real.
   type Real_Conversion_Status is (Converted, Invalid_Format, Out_Of_Range);

   --  Converts a parsed number of any Vaton kind to Target.
   --
   --  Vaton picks the smallest standard type that keeps every significant
   --  digit, and that choice depends on the platform: Long_Long_Float holds
   --  18 digits on x86_64 but only 15 on aarch64, where it is a 64-bit
   --  double. Beyond that (or beyond its exponent range) Vaton returns a
   --  Big_Real, and a Big_Integer for integers of 19 digits or more. Every
   --  kind is therefore handled:
   --
   --    * integer kinds convert directly: each predefined float type covers
   --      the whole Long_Long_Integer range;
   --    * machine-float kinds are range-checked in Long_Long_Float, the
   --      widest predefined float type, then converted directly (round to
   --      nearest, sign of zero kept);
   --    * Big_Real and Big_Integer values are range-checked exactly, then
   --      rounded to nearest by Float_Conversions.From_Big_Real.
   --
   --  Out_Of_Range means outside Target'First .. Target'Last: a value just
   --  above Target'Last is rejected even if it would round onto it.
   --  Magnitudes below the smallest subnormal round to zero.
   generic
      type Target is digits <>;
   procedure Convert_To_Real (Num : Vaton.Number; Value : out Target; Status : out Real_Conversion_Status);

   procedure Convert_To_Real (Num : Vaton.Number; Value : out Target; Status : out Real_Conversion_Status) is

      package Target_Conversions is new Big_Reals.Float_Conversions (Target);

      procedure Convert_Machine_Float (Wide : Long_Long_Float) is
      begin
         if Wide >= Long_Long_Float (Target'First) and then Wide <= Long_Long_Float (Target'Last) then
            Value := Target (Wide);
         else
            Status := Out_Of_Range;
         end if;
      end Convert_Machine_Float;

      procedure Convert_Exact (Exact : Big_Reals.Valid_Big_Real) is
      begin
         if Big_Reals.In_Range
              (Exact,
               Low  => Target_Conversions.To_Big_Real (Target'First),
               High => Target_Conversions.To_Big_Real (Target'Last))
         then
            Value := Target_Conversions.From_Big_Real (Exact);
         else
            Status := Out_Of_Range;
         end if;
      end Convert_Exact;

   begin
      Value := 0.0;
      Status := Converted;

      case Num.Kind is
         when Vaton.NaN               =>
            Status := Invalid_Format;

         when Vaton.Integer           =>
            Value := Target (Num.Integer);

         when Vaton.Long_Integer      =>
            Value := Target (Num.Long_Integer);

         when Vaton.Long_Long_Integer =>
            Value := Target (Num.Long_Long_Integer);

         when Vaton.Float             =>
            Convert_Machine_Float (Long_Long_Float (Num.Float));

         when Vaton.Long_Float        =>
            Convert_Machine_Float (Long_Long_Float (Num.Long_Float));

         when Vaton.Long_Long_Float   =>
            Convert_Machine_Float (Num.Long_Long_Float);

         when Vaton.Big_Real          =>
            Convert_Exact (Num.Big_Real);

         when Vaton.Big_Integer       =>
            Convert_Exact (Big_Reals.To_Big_Real (Num.Big_Integer));
      end case;
   end Convert_To_Real;

   procedure Convert_To_Float is new Convert_To_Real (Float);
   procedure Convert_To_Long_Float is new Convert_To_Real (Long_Float);
   procedure Convert_To_Long_Long_Float is new Convert_To_Real (Long_Long_Float);

   ---------------------------------------------------------------------------
   --  Integer Conversion Functions
   ---------------------------------------------------------------------------

   function To_Integer (Source : String_Type) return Integer_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         return Integer_Results.Success (Num.Integer);
      elsif Num.Kind = Vaton.NaN then
         return
           Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      else
         --  Number parsed but is too large/small for Integer
         --  or is a floating-point value
         return
           Integer_Results.Failure
             (Aclida.Errors.Make_Error
                (To_String_Type ("Value out of Integer range or not an integer: '") & Source & To_String_Type ("'")));
      end if;
   end To_Integer;

   function To_Long_Integer (Source : String_Type) return Long_Integer_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         --  Integer fits in Long_Integer
         return Long_Integer_Results.Success (Long_Integer (Num.Integer));
      elsif Num.Kind = Vaton.Long_Integer then
         return Long_Integer_Results.Success (Num.Long_Integer);
      elsif Num.Kind = Vaton.NaN then
         return
           Long_Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      else
         return
           Long_Integer_Results.Failure
             (Aclida.Errors.Make_Error
                (To_String_Type ("Value out of Long_Integer range or not an integer: '")
                 & Source
                 & To_String_Type ("'")));
      end if;
   end To_Long_Integer;

   function To_Long_Long_Integer (Source : String_Type) return Long_Long_Integer_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         return Long_Long_Integer_Results.Success (Long_Long_Integer (Num.Integer));
      elsif Num.Kind = Vaton.Long_Integer then
         return Long_Long_Integer_Results.Success (Long_Long_Integer (Num.Long_Integer));
      elsif Num.Kind = Vaton.Long_Long_Integer then
         return Long_Long_Integer_Results.Success (Num.Long_Long_Integer);
      elsif Num.Kind = Vaton.NaN then
         return
           Long_Long_Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      else
         return
           Long_Long_Integer_Results.Failure
             (Aclida.Errors.Make_Error
                (To_String_Type ("Value out of Long_Long_Integer range or not an integer: '")
                 & Source
                 & To_String_Type ("'")));
      end if;
   end To_Long_Long_Integer;

   ---------------------------------------------------------------------------
   --  Floating-Point Conversion Functions
   ---------------------------------------------------------------------------

   function To_Float (Source : String_Type) return Float_Results.Result is
      Value  : Float;
      Status : Real_Conversion_Status;
   begin
      Convert_To_Float (Parse_String (Source), Value, Status);

      case Status is
         when Converted      =>
            return Float_Results.Success (Value);

         when Invalid_Format =>
            return
              Float_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Invalid number format: '") & Source & To_String_Type ("'")));

         when Out_Of_Range   =>
            return
              Float_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Value out of Float range: '") & Source & To_String_Type ("'")));
      end case;
   end To_Float;

   function To_Long_Float (Source : String_Type) return Long_Float_Results.Result is
      Value  : Long_Float;
      Status : Real_Conversion_Status;
   begin
      Convert_To_Long_Float (Parse_String (Source), Value, Status);

      case Status is
         when Converted      =>
            return Long_Float_Results.Success (Value);

         when Invalid_Format =>
            return
              Long_Float_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Invalid number format: '") & Source & To_String_Type ("'")));

         when Out_Of_Range   =>
            return
              Long_Float_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Value out of Long_Float range: '") & Source & To_String_Type ("'")));
      end case;
   end To_Long_Float;

   function To_Long_Long_Float (Source : String_Type) return Long_Long_Float_Results.Result is
      Value  : Long_Long_Float;
      Status : Real_Conversion_Status;
   begin
      Convert_To_Long_Long_Float (Parse_String (Source), Value, Status);

      case Status is
         when Converted      =>
            return Long_Long_Float_Results.Success (Value);

         when Invalid_Format =>
            return
              Long_Long_Float_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Invalid number format: '") & Source & To_String_Type ("'")));

         when Out_Of_Range   =>
            return
              Long_Long_Float_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Value out of Long_Long_Float range: '") & Source & To_String_Type ("'")));
      end case;
   end To_Long_Long_Float;

   ---------------------------------------------------------------------------
   --  Generic Fixed-Point Conversion
   ---------------------------------------------------------------------------

   package body Fixed_Point_Conversion is

      function To_Fixed (Source : String_Type) return Fixed_Results.Result is
         Long_Float_Result : constant Long_Float_Results.Result := To_Long_Float (Source);
      begin
         if Long_Float_Results.Is_Failure (Long_Float_Result) then
            --  Propagate the parsing error
            return Fixed_Results.Failure (Long_Float_Results.Get_Error (Long_Float_Result));
         end if;

         declare
            Float_Value : constant Long_Float := Long_Float_Results.Get_Value (Long_Float_Result);
         begin
            --  Check if value is within fixed-point range
            if Float_Value < Long_Float (Fixed_Type'First) or else Float_Value > Long_Float (Fixed_Type'Last) then
               return
                 Fixed_Results.Failure
                   (Aclida.Errors.Make_Error
                      (To_String_Type ("Value out of fixed-point range: '") & Source & To_String_Type ("'")));
            end if;

            --  Convert to fixed-point type
            return Fixed_Results.Success (Fixed_Type (Float_Value));
         end;
      end To_Fixed;

   end Fixed_Point_Conversion;

end Aclida.Conversion;
