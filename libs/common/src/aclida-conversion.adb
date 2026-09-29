-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Numerics.Big_Numbers.Big_Integers;
with Ada.Numerics.Big_Numbers.Big_Reals;
with Ada.Strings.Fixed;
with String_Types; use String_Types;
with Vaton;
with Radix_Literals;

package body Aclida.Conversion
  with SPARK_Mode
is

   package Big_Integers renames Ada.Numerics.Big_Numbers.Big_Integers;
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
   --  Internal Helper: Integer Literal to Big_Integer
   ---------------------------------------------------------------------------

   --  Outcome of Parse_Integer_Literal.
   type Integer_Parse_Status is (Parsed, Invalid_Format, Not_An_Integer);

   --  Parses Source (leading and trailing spaces ignored, as T'Value does)
   --  and returns its exact value when it denotes an integer of any size.
   --  @relation(FUNC-VAL-016)
   procedure Parse_Integer_Literal
     (Source : String_Type; Value : out Big_Integers.Big_Integer; Status : out Integer_Parse_Status)
   is
      package Long_Conversions is new Big_Integers.Signed_Conversions (Long_Integer);
      package Long_Long_Conversions is new Big_Integers.Signed_Conversions (Long_Long_Integer);

      Trimmed : constant String := Ada.Strings.Fixed.Trim (As_UTF_8 (Source), Ada.Strings.Both);
      Literal : constant Radix_Literals.Parse_Result := Radix_Literals.Parse (Trimmed);
   begin
      Value := Big_Integers.To_Big_Integer (0);
      Status := Parsed;

      if Literal.Status /= Radix_Literals.Ok then
         Status := Invalid_Format;
         return;
      end if;

      case Literal.Value.Kind is
         when Vaton.Integer           =>
            Value := Big_Integers.To_Big_Integer (Literal.Value.Integer);

         when Vaton.Long_Integer      =>
            Value := Long_Conversions.To_Big_Integer (Literal.Value.Long_Integer);

         when Vaton.Long_Long_Integer =>
            Value := Long_Long_Conversions.To_Big_Integer (Literal.Value.Long_Long_Integer);

         when Vaton.Big_Integer       =>
            Value := Literal.Value.Big_Integer;

         when Vaton.NaN               =>
            Status := Invalid_Format;

         when others                  =>
            Status := Not_An_Integer;
      end case;
   end Parse_Integer_Literal;

   --  Failure message shared by the generic integer conversions.
   function Integer_Failure_Message (Source : String_Type; Status : Integer_Parse_Status) return String_Type
   is (case Status is
         when Invalid_Format => To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'"),
         when others         =>
           To_String_Type ("Value out of range or not an integer: '") & Source & To_String_Type ("'"));

   ---------------------------------------------------------------------------
   --  Generic Integer Conversions
   ---------------------------------------------------------------------------

   package body Signed_Conversion is

      package Conversions is new Big_Integers.Signed_Conversions (Integer_Type);

      function To_Signed (Source : String_Type) return Signed_Results.Result is
         Value  : Big_Integers.Big_Integer;
         Status : Integer_Parse_Status;
      begin
         Parse_Integer_Literal (Source, Value, Status);
         if Status = Parsed
           and then Big_Integers.In_Range
                      (Value,
                       Low  => Conversions.To_Big_Integer (Integer_Type'First),
                       High => Conversions.To_Big_Integer (Integer_Type'Last))
         then
            return Signed_Results.Success (Conversions.From_Big_Integer (Value));
         end if;
         return
           Signed_Results.Failure
             (Aclida.Errors.Make_Error
                (Integer_Failure_Message (Source, (if Status = Parsed then Not_An_Integer else Status))));
      end To_Signed;

   end Signed_Conversion;

   package body Modular_Conversion is

      package Conversions is new Big_Integers.Unsigned_Conversions (Modular_Type);

      function To_Modular (Source : String_Type) return Modular_Results.Result is
         Value  : Big_Integers.Big_Integer;
         Status : Integer_Parse_Status;
      begin
         Parse_Integer_Literal (Source, Value, Status);
         if Status = Parsed
           and then Big_Integers.In_Range
                      (Value,
                       Low  => Conversions.To_Big_Integer (Modular_Type'First),
                       High => Conversions.To_Big_Integer (Modular_Type'Last))
         then
            return Modular_Results.Success (Conversions.From_Big_Integer (Value));
         end if;
         return
           Modular_Results.Failure
             (Aclida.Errors.Make_Error
                (Integer_Failure_Message (Source, (if Status = Parsed then Not_An_Integer else Status))));
      end To_Modular;

   end Modular_Conversion;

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
