-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Numerics.Big_Numbers.Big_Integers;
with Ada.Strings.Fixed;
with Radix_Literals;

package body Aclida.Conversion
  with SPARK_Mode
is

   package Big_Integers renames Ada.Numerics.Big_Numbers.Big_Integers;
   package Big_Reals renames Ada.Numerics.Big_Numbers.Big_Reals;

   use type Radix_Literals.Parse_Status;
   --  Predefined operators of the bignum types are not directly visible
   --  through a package renaming (see .opencode/ada-lessons-learned.md,
   --  Types & Generics).
   use type Big_Integers.Big_Integer;
   use type Big_Reals.Big_Real;

   package Int_Conversions is new Big_Integers.Signed_Conversions (Integer);

   Zero    : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (0);
   One_Big : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (1);

   --  Decimal exponents beyond this magnitude are not turned into a power of
   --  ten: 10**1900 has 6,311 bits, below GNAT's Big_Integer capacity of 6,432
   --  bits (KI-043), and the denominator of a decimal literal is 10**k with
   --  k at most this value.
   DECIMAL_POWER_LIMIT : constant := 1_900;

   ---------------------------------------------------------------------------
   --  Internal Helper: Literal Text to Exact Value
   ---------------------------------------------------------------------------

   --  Outcome of reading a literal as an integer of any size.
   type Integer_Parse_Status is (Parsed, Invalid_Format, Not_An_Integer, Too_Large);

   --  Every string conversion reads its numeral through Radix_Literals.Parse_Exact,
   --  which never raises: a syntax error, or a significand or exponent beyond
   --  its digit limits, is Invalid_Format. Surrounding spaces are ignored, as
   --  T'Value does.
   function Parse_Literal (Source : String_Type) return Radix_Literals.Exact_Result
   is (Radix_Literals.Parse_Exact (Ada.Strings.Fixed.Trim (As_UTF_8 (Source), Ada.Strings.Both)));

   --  Number of significant bits of |X|: the position of its highest set bit
   --  plus one, and 0 for zero. Computed by repeated halving over at most
   --  BIT_CAP + 1 steps, so the loop is bounded and the result is at most
   --  BIT_CAP + 1. Every caller tests the bit length against a bound below that
   --  (a parsed significand is below 10**1900, under 6,312 bits), so a value
   --  of BIT_CAP + 1 or more, which no literal produces, reads as "too large".
   BIT_CAP : constant := 8_000;

   function Bit_Length (X : Big_Integers.Big_Integer) return Natural with Post => Bit_Length'Result <= BIT_CAP + 1 is
      Two   : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (2);
      Rest  : Big_Integers.Big_Integer := abs X;
      Count : Natural := 0;
   begin
      for Step in 1 .. BIT_CAP + 1 loop
         pragma Loop_Invariant (Count = Step - 1);
         exit when Rest = Zero;
         Rest := Rest / Two;
         Count := Count + 1;
      end loop;
      return Count;
   end Bit_Length;

   --  floor (log2 Radix) for every radix of Radix_Range: 1 for 2 and 3, 2 for 4
   --  to 7, 3 for 8 to 15 (10 among them), and 4 for 16.
   function Log2_Floor (Radix : Radix_Literals.Radix_Range) return Natural with Post => Log2_Floor'Result in 1 .. 4 is
   begin
      case Radix is
         when 2 | 3   =>
            return 1;

         when 4 .. 7  =>
            return 2;

         when 8 .. 15 =>
            return 3;

         when 16      =>
            return 4;
      end case;
   end Log2_Floor;

   --  Radix**Exponent, by repeated multiplication: the loop runs Exponent times
   --  and the power is at least one.
   function Radix_Power (Radix : Radix_Literals.Radix_Range; Exponent : Natural) return Big_Integers.Big_Integer
   with Post => Radix_Power'Result >= One_Big
   is
      Base   : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (Integer (Radix));
      Result : Big_Integers.Big_Integer := One_Big;
   begin
      for Step in 1 .. Exponent loop
         pragma Loop_Invariant (Result >= One_Big);
         Result := Result * Base;
      end loop;
      return Result;
   end Radix_Power;

   --  X as a Natural, for 0 <= X <= Limit: the caller has tested the range, so
   --  the conversion cannot fail.
   function Shift_Of (X : Big_Integers.Big_Integer; Limit : Natural) return Natural
   with Pre => X >= Zero and then X <= Big_Integers.To_Big_Integer (Limit), Post => Shift_Of'Result <= Limit
   is
   begin
      return Natural (Int_Conversions.From_Big_Integer (X));
   end Shift_Of;

   --  Bits needed for every integer of the range Low .. High.
   function Limit_Bits (Low, High : Big_Integers.Big_Integer) return Natural
   is (Natural'Max (Bit_Length (Low), Bit_Length (High)));

   --  Exact integer value of a literal. Limit is a bit count such that every
   --  integer of the target range has magnitude below 2**Limit: a literal whose
   --  value is at least 2**Limit is Too_Large, and no power is formed for it. A
   --  decimal integer has neither a decimal point nor an exponent, while a based
   --  literal, whose exponent is never negative, is always an integer.
   procedure Parse_Integer_Literal
     (Source : String_Type; Limit : Natural; Value : out Big_Integers.Big_Integer; Status : out Integer_Parse_Status)
   with Pre => Limit <= BIT_CAP + 1
   is
      Exact : constant Radix_Literals.Exact_Result := Parse_Literal (Source);
   begin
      Value := Zero;
      if Exact.Status /= Radix_Literals.Ok then
         Status := Invalid_Format;
         return;
      end if;

      declare
         Literal : constant Radix_Literals.Exact_Value := Exact.Value;
         Text    : constant String := Ada.Strings.Fixed.Trim (As_UTF_8 (Source), Ada.Strings.Both);
         Based   : constant Boolean := Literal.Radix /= 10 or else Ada.Strings.Fixed.Index (Text, "#") > 0;
      begin
         --  A decimal integer has neither a decimal point nor an exponent,
         --  even a zero one: 1e3, 1.0 and 7e0 are not integer literals.
         if not Based
           and then (Ada.Strings.Fixed.Index (Text, ".") > 0
                     or else Ada.Strings.Fixed.Index (Text, "e") > 0
                     or else Ada.Strings.Fixed.Index (Text, "E") > 0)
         then
            Status := Not_An_Integer;
            return;
         end if;
         if Literal.Scale < Zero then
            Status := Not_An_Integer;
            return;
         end if;

         if Literal.Significand = Zero then
            Status := Parsed;
            return;
         end if;

         if Literal.Scale > Big_Integers.To_Big_Integer (Limit) then
            Status := Too_Large;
            return;
         end if;
         declare
            Shift : constant Natural := Shift_Of (Literal.Scale, Limit);
            Low   : constant Integer :=
              Bit_Length (Literal.Significand) - 1 + Integer (Log2_Floor (Literal.Radix)) * Integer (Shift);
         begin
            if Low >= Integer (Limit) then
               Status := Too_Large;
               return;
            end if;
            Value := Literal.Significand * Radix_Power (Literal.Radix, Shift);
            if Literal.Negative then
               Value := -Value;
            end if;
            Status := Parsed;
         end;
      end;
   end Parse_Integer_Literal;

   ---------------------------------------------------------------------------
   --  Internal Helper: Exact Rational to a Floating-Point Type
   ---------------------------------------------------------------------------

   --  Outcome of Convert_To_Real.
   type Real_Conversion_Status is (Converted, Invalid_Format, Out_Of_Range);

   --  Round a rational to Target, nearest, ties to even. Negative carries
   --  the sign, which is kept for zero. The value is |Abs_Num / Den|.

   generic
      type Target is digits <>;
   procedure Round_To_Target
     (Negative     : Boolean;
      Abs_Num, Den : Big_Integers.Big_Integer;
      Value        : out Target;
      Status       : out Real_Conversion_Status)
   with Pre => Den > Big_Integers.To_Big_Integer (0);

   procedure Round_To_Target
     (Negative     : Boolean;
      Abs_Num, Den : Big_Integers.Big_Integer;
      Value        : out Target;
      Status       : out Real_Conversion_Status)
   is
      --  Round a rational Num/Den to Target, nearest, ties to even.
      --
      --  GNAT's Big_Reals.Float_Conversions is not used here: its range check
      --  converts Target'Last to a Big_Real, and a value beyond the bignum
      --  capacity raises STORAGE_ERROR (KI-043). This routine never forms such
      --  a value: it works from operand bit lengths and bounded right-division
      --  chunks.
      --  Working integers stay within the input width or Mantissa + 1 bits;
      --  every constructed power has at most Mantissa + 3 bits.
      --
      --  Let e be the exponent with 2**e <= |Num/Den| < 2**(e+1). The result
      --  is Mantissa_Value * 2**K with an integral mantissa:
      --    * normal: P = Mantissa bits, K = e - P + 1;
      --    * subnormal: the grid is 2**(Smallest_Normal - Mantissa + 1), so
      --      P = Mantissa + e - Smallest_Normal and K = Smallest_Normal -
      --      Mantissa + 1;
      --    * P <= 0 puts the value below the smallest subnormal.
      --  Target'Machine_Emin is one above the smallest normal exponent, hence
      --  Smallest_Normal = Emin - 1.
      --
      --  The rounding decision needs only the division remainder: compare
      --  2 * remainder with the divisor (greater rounds up, equal is a tie and
      --  goes to the even mantissa).
      Mantissa        : constant Natural := Target'Machine_Mantissa;
      Smallest_Normal : constant Integer := Target'Machine_Emin - 1;
      Emax            : constant Integer := Target'Machine_Emax;
      Two             : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (2);
      Zero            : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (0);
      One             : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (1);

      Exponent         : Integer;  --  2**Exponent <= |Num/Den| < 2**(Exponent + 1)
      Precision        : Integer;  --  mantissa bits available at this exponent
      Mantissa_Value   : Big_Integers.Big_Integer := Zero;
      Compose_Exponent : Integer;

      --  Compare A with B * 2**Shift without constructing that power.
      --  Right division discards low chunks, retaining their sticky bit.
      --  Each divisor has at most Mantissa + 3 bits. The working operands
      --  only shrink; unlike left scaling, this cannot enlarge huge inputs.
      function Compare_Scaled (A, B : Big_Integers.Big_Integer; Shift : Integer) return Integer is
         Reversed   : constant Boolean := Shift < 0;
         Left       : Big_Integers.Big_Integer := (if Reversed then B else A);
         Right      : constant Big_Integers.Big_Integer := (if Reversed then A else B);
         Remaining  : Natural := abs Shift;
         Sticky     : Boolean := False;
         --  Only -1, 0 and 1 are ever assigned: the bounded subtype lets
         --  the prover see that the negation below cannot overflow.
         Comparison : Integer range -1 .. 1;
      begin
         while Remaining > 0 loop
            pragma Loop_Variant (Decreases => Remaining);
            declare
               Chunk   : constant Natural := Natural'Min (Remaining, Mantissa + 2);
               Divisor : constant Big_Integers.Big_Integer := Two**Chunk;
            begin
               pragma Assert (Chunk <= Mantissa + 2);
               Sticky := (Left rem Divisor /= Zero) or else Sticky;
               Left := Left / Divisor;
               Remaining := Remaining - Chunk;
            end;
         end loop;
         if Left < Right then
            Comparison := -1;
         elsif Left > Right then
            Comparison := 1;
         elsif Sticky then
            Comparison := 1;
         else
            Comparison := 0;
         end if;
         return (if Reversed then -Comparison else Comparison);
      end Compare_Scaled;

      --  Binary long division. A fractional step uses R versus Den - R
      --  instead of forming 2*R when that could exceed the input width.
      --  The quotient on the selected grid has at most Mantissa bits;
      --  integer division and right shifts never enlarge either input.
      procedure Divide_And_Round (Scale : Integer) is
         Quotient        : Big_Integers.Big_Integer := Abs_Num / Den;
         Remainder       : Big_Integers.Big_Integer := Abs_Num rem Den;
         Sticky          : Boolean := Remainder /= Zero;
         Half_Comparison : Integer;
      begin
         if Scale > 0 then
            --  Consume the low integer bits, retaining the final guard
            --  bit separately from all lower bits and the exact remainder.
            for Bit in 1 .. Scale - 1 loop
               Sticky := (Quotient rem Two /= Zero) or else Sticky;
               Quotient := Quotient / Two;
            end loop;
            Half_Comparison := (if Quotient rem Two = Zero then -1 elsif Sticky then 1 else 0);
            Sticky := (Quotient rem Two /= Zero) or else Sticky;
            Quotient := Quotient / Two;
         else
            for Bit in 1 .. -Scale loop
               Quotient := Quotient * Two;
               if Remainder >= Den - Remainder then
                  Quotient := Quotient + One;
                  Remainder := Remainder - (Den - Remainder);
               else
                  Remainder := Remainder + Remainder;
               end if;
            end loop;
            Sticky := Remainder /= Zero;
            if Remainder < Den - Remainder then
               Half_Comparison := -1;
            elsif Remainder > Den - Remainder then
               Half_Comparison := 1;
            else
               Half_Comparison := 0;
            end if;
         end if;
         --  Enforce the exact-input contract before rounding onto Last.
         if Exponent = Emax - 1 and then Quotient = Two**Mantissa - One and then Sticky then
            Status := Out_Of_Range;
            return;
         end if;
         if Half_Comparison > 0 or else (Half_Comparison = 0 and then Quotient rem Two = One) then
            Quotient := Quotient + One;
         end if;
         Mantissa_Value := Quotient;
      end Divide_And_Round;

      --  The smallest subnormal, 2**(Smallest_Normal - Mantissa + 1), built by
      --  repeated halving: a static value of that scale warns that it
      --  underflows to 0.0, and -gnatwe makes the warning fatal.
      function Smallest_Subnormal return Target is
         Result : Target := 1.0;
      begin
         for Step in 1 .. Mantissa - Smallest_Normal - 1 loop
            Result := Result / 2.0;
         end loop;
         return Result;
      end Smallest_Subnormal;

      --  Mantissa_Value as a Target, built bit by bit: every value is an
      --  integer below 2**P <= 2**Mantissa, so each step is exact, and no
      --  integer conversion is involved (a 64-bit mantissa exceeds
      --  Integer'Last).
      function As_Fraction (V : Big_Integers.Big_Integer; P : Natural) return Target is
         Two  : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (2);
         Rest : Big_Integers.Big_Integer := V;
         Acc  : Target := 0.0;
         --  Mask is 2**Bit and Pow is 2**Bit as a Target, both halved on
         --  the way down: plain arithmetic only, since GNATprove does not
         --  support 'Scaling with a non-static argument, and a Natural
         --  exponent of Two would need a bound proof for P - 1.
         Mask : Big_Integers.Big_Integer := One_Big;
         Pow  : Target := 1.0;
      begin
         for K in 1 .. P - 1 loop
            Pow := Pow * 2.0;
            Mask := Mask * Two;
         end loop;
         for K in 1 .. P loop
            if Rest >= Mask then
               Acc := Acc + Pow;
               Rest := Rest - Mask;
            end if;
            Mask := Mask / Two;
            Pow := Pow / 2.0;
         end loop;
         --  Acc IS Mantissa_Value: it is below 2**P <= 2**Mantissa, so it
         --  is exact in Target, and the caller's exponent supplies the
         --  binary scale.
         return Acc;
      end As_Fraction;
   begin
      Status := Converted;
      Value := 0.0;
      pragma Assert (Target'Machine_Radix = 2);
      pragma Assert (Emax > Mantissa);
      pragma Assert (Smallest_Normal < 0);
      if Abs_Num = Zero then
         --  Big_Integer has no signed zero: the sign of a zero literal is
         --  carried by Negative, and is kept.
         Value := (if Negative then -0.0 else 0.0);
         return;
      end if;

      --  The bit-length difference is exact or one too high. Compare
      --  using right division, never an exponent-sized power of two.
      Exponent := Bit_Length (Abs_Num) - Bit_Length (Den);
      if Compare_Scaled (Abs_Num, Den, Exponent) < 0 then
         Exponent := Exponent - 1;
      end if;

      --  Exponent is a floor logarithm, whereas Machine_Emax is the
      --  exponent of the normalized fraction: the top binade is Emax - 1.
      if Exponent >= Emax then
         Status := Out_Of_Range;
         return;
      end if;

      pragma Assert (Exponent < Emax);

      --  2. Precision: Mantissa bits, shrinking through the subnormal range.
      Precision := Integer'Min (Mantissa, Mantissa + Exponent - Smallest_Normal);

      if Precision <= 0 then
         --  Below the smallest subnormal: round on its grid, including
         --  the exact halfway tie, whose even neighbour is zero.
         declare
            Unit_Scale : constant Natural := Mantissa - Smallest_Normal - 1;
            Smallest   : constant Target := Smallest_Subnormal;
         begin
            Divide_And_Round (-Integer (Unit_Scale));
            if Mantissa_Value = Zero then
               Value := (if Negative then -0.0 else 0.0);
            else
               Value := (if Negative then -Smallest else Smallest);
            end if;
         end;
         return;
      end if;

      --  3. Scale to a Precision-bit mantissa:
      --  Mantissa_Value = round (|Num/Den| * 2**(Precision - 1 - Exponent)).
      Divide_And_Round (Exponent - Precision + 1);
      if Status = Out_Of_Range then
         return;
      end if;

      --  4. A carry out of the mantissa steps into the next binade.
      --  The range check below also rejects a carry out of Emax - 1.
      Compose_Exponent := Exponent - Precision + 2;
      if Mantissa_Value = Two**Precision then
         pragma Assert (Exponent < Emax);
         Mantissa_Value := Mantissa_Value / Two;
         Compose_Exponent := Compose_Exponent + 1;
      end if;

      --  Exact input range was checked before rounding. A normal
      --  carry can therefore never pass the target's maximum exponent.
      pragma Assert (Compose_Exponent - 1 <= Emax - Mantissa);

      --  6. Assemble Mantissa_Value * 2**(Compose_Exponent - 1) by plain
      --  arithmetic: As_Fraction gives the mantissa, and the binary scale
      --  is applied one step at a time.
      declare
         Scale : constant Integer := Compose_Exponent - 1;
         Mag   : Target := As_Fraction (Mantissa_Value, Precision);
      begin
         --  One doubling (or halving) per binary step: plain arithmetic,
         --  which GNATprove handles.
         if Scale >= 0 then
            for K in 1 .. Scale loop
               Mag := Mag * 2.0;
            end loop;
         else
            for K in 1 .. abs Scale loop
               Mag := Mag / 2.0;
            end loop;
         end if;
         Value := (if Negative then -Mag else Mag);
      end;
   end Round_To_Target;

   ---------------------------------------------------------------------------
   --  Round-to-nearest Targets: the generic conversion, then the instances
   ---------------------------------------------------------------------------

   --  Converts the exact literal Literal to Target through Round, the exact
   --  rounding of a rational. The magnitude is checked before any power is
   --  formed, so every bignum stays bounded:
   --    * a non-negative exponent S: the value is at least 2**(Bits - 1 + Log2 * S),
   --      so it is Out_Of_Range once that reaches Target'Machine_Emax, and
   --      otherwise the power has at most Target'Machine_Emax + 4 * S bits;
   --    * a negative exponent -K: the value is below 2**(Bits - Log2 * K), so at
   --      or below 2**(Target'Machine_Emin - 1 - Target'Machine_Mantissa), half of
   --      the smallest subnormal, it rounds to a signed zero;
   --    * otherwise K is at most DECIMAL_POWER_LIMIT, so 10**K has at most 6,311
   --      bits, and the exact rational is rounded.
   generic
      type Target is digits <>;
      with
        procedure Round
          (Negative     : Boolean;
           Abs_Num, Den : Big_Integers.Big_Integer;
           Value        : out Target;
           Status       : out Real_Conversion_Status);
   procedure Convert_Literal_Real
     (Literal : Radix_Literals.Exact_Value; Value : out Target; Status : out Real_Conversion_Status);

   procedure Convert_Literal_Real
     (Literal : Radix_Literals.Exact_Value; Value : out Target; Status : out Real_Conversion_Status)
   is
      Emax           : constant Natural := Natural'Max (Target'Machine_Emax, 1);
      Half_Subnormal : constant Integer := Target'Machine_Emin - 1 - Target'Machine_Mantissa;
      Bits           : constant Natural := Bit_Length (Literal.Significand);
      Log2           : constant Natural := Log2_Floor (Literal.Radix);
      Negative       : constant Boolean := Literal.Negative;
      Scale_Floor    : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (-1_000_000);
   begin
      Status := Converted;
      Value := 0.0;

      if Literal.Significand = Zero then
         Value := (if Negative then -0.0 else 0.0);
         return;
      end if;

      if Literal.Scale >= Zero then
         if Literal.Scale >= Big_Integers.To_Big_Integer (Emax) then
            Status := Out_Of_Range;
            return;
         end if;
         declare
            Shift : constant Natural := Shift_Of (Literal.Scale, Emax);
         begin
            if Integer (Bits) - 1 + Integer (Log2) * Integer (Shift) >= Integer (Emax) then
               Status := Out_Of_Range;
               return;
            end if;
            Round (Negative, Literal.Significand * Radix_Power (Literal.Radix, Shift), One_Big, Value, Status);
         end;
         return;
      end if;

      --  Scale < 0: the magnitude is Significand / Radix**K.
      if Literal.Scale < Scale_Floor then
         Value := (if Negative then -0.0 else 0.0);
         return;
      end if;
      declare
         K : constant Natural := Shift_Of (-Literal.Scale, 1_000_000);
      begin
         if Integer (Bits) - Integer (Log2) * Integer (K) <= Half_Subnormal then
            Value := (if Negative then -0.0 else 0.0);
            return;
         end if;
         if Literal.Radix /= 10 or else K > DECIMAL_POWER_LIMIT then
            Status := Invalid_Format;
            return;
         end if;
         Round (Negative, Literal.Significand, Radix_Power (10, K), Value, Status);
      end;
   end Convert_Literal_Real;

   procedure Round_Float is new Round_To_Target (Float);
   procedure Round_Long_Float is new Round_To_Target (Long_Float);
   procedure Convert_To_Float is new Convert_Literal_Real (Float, Round_Float);
   procedure Convert_To_Long_Float is new Convert_Literal_Real (Long_Float, Round_Long_Float);

   ---------------------------------------------------------------------------
   --  Integer Conversion Functions
   ---------------------------------------------------------------------------

   function Integer_Failure_Message (Source : String_Type; Status : Integer_Parse_Status) return String_Type
   is (case Status is
         when Invalid_Format => To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'"),
         when others         =>
           To_String_Type ("Value out of range or not an integer: '") & Source & To_String_Type ("'"));

   function To_Integer (Source : String_Type) return Integer_Results.Result is
      package Conversions is new Big_Integers.Signed_Conversions (Integer);
      Value  : Big_Integers.Big_Integer;
      Status : Integer_Parse_Status;
   begin
      Parse_Integer_Literal
        (Source,
         Limit_Bits (Conversions.To_Big_Integer (Integer'First), Conversions.To_Big_Integer (Integer'Last)),
         Value,
         Status);
      if Status = Invalid_Format then
         return
           Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      elsif Status = Parsed
        and then Big_Integers.In_Range
                   (Value,
                    Low  => Conversions.To_Big_Integer (Integer'First),
                    High => Conversions.To_Big_Integer (Integer'Last))
      then
         return Integer_Results.Success (Conversions.From_Big_Integer (Value));
      else
         return
           Integer_Results.Failure
             (Aclida.Errors.Make_Error
                (To_String_Type ("Value out of Integer range or not an integer: '") & Source & To_String_Type ("'")));
      end if;
   end To_Integer;

   function To_Long_Integer (Source : String_Type) return Long_Integer_Results.Result is
      package Conversions is new Big_Integers.Signed_Conversions (Long_Integer);
      Value  : Big_Integers.Big_Integer;
      Status : Integer_Parse_Status;
   begin
      Parse_Integer_Literal
        (Source,
         Limit_Bits (Conversions.To_Big_Integer (Long_Integer'First), Conversions.To_Big_Integer (Long_Integer'Last)),
         Value,
         Status);
      if Status = Invalid_Format then
         return
           Long_Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      elsif Status = Parsed
        and then Big_Integers.In_Range
                   (Value,
                    Low  => Conversions.To_Big_Integer (Long_Integer'First),
                    High => Conversions.To_Big_Integer (Long_Integer'Last))
      then
         return Long_Integer_Results.Success (Conversions.From_Big_Integer (Value));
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
      package Conversions is new Big_Integers.Signed_Conversions (Long_Long_Integer);
      Value  : Big_Integers.Big_Integer;
      Status : Integer_Parse_Status;
   begin
      Parse_Integer_Literal
        (Source,
         Limit_Bits
           (Conversions.To_Big_Integer (Long_Long_Integer'First), Conversions.To_Big_Integer (Long_Long_Integer'Last)),
         Value,
         Status);
      if Status = Invalid_Format then
         return
           Long_Long_Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      elsif Status = Parsed
        and then Big_Integers.In_Range
                   (Value,
                    Low  => Conversions.To_Big_Integer (Long_Long_Integer'First),
                    High => Conversions.To_Big_Integer (Long_Long_Integer'Last))
      then
         return Long_Long_Integer_Results.Success (Conversions.From_Big_Integer (Value));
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
      Exact  : constant Radix_Literals.Exact_Result := Parse_Literal (Source);
      Value  : Float := 0.0;
      Status : Real_Conversion_Status := Invalid_Format;
   begin
      if Exact.Status = Radix_Literals.Ok then
         Convert_To_Float (Exact.Value, Value, Status);
      end if;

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
      Exact  : constant Radix_Literals.Exact_Result := Parse_Literal (Source);
      Value  : Long_Float := 0.0;
      Status : Real_Conversion_Status := Invalid_Format;
   begin
      if Exact.Status = Radix_Literals.Ok then
         Convert_To_Long_Float (Exact.Value, Value, Status);
      end if;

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

   --  Share result handling across the exact (Valid_Big_Real) entry points.
   generic
      type Target is digits <>;
      type Conversion_Result is private;
      Target_Name : String;
      with function Success (Value : Target) return Conversion_Result;
      with function Failure (Error : Aclida.Errors.String_Error) return Conversion_Result;
      with
        procedure Round
          (Negative     : Boolean;
           Abs_Num, Den : Big_Integers.Big_Integer;
           Value        : out Target;
           Status       : out Real_Conversion_Status);
   function Convert_Exact_Result (Source : Big_Reals.Valid_Big_Real) return Conversion_Result;

   function Convert_Exact_Result (Source : Big_Reals.Valid_Big_Real) return Conversion_Result is
      Numerator : constant Big_Integers.Big_Integer := Big_Reals.Numerator (Source);
      Value     : Target;
      Status    : Real_Conversion_Status;
   begin
      Round (Numerator < Zero, abs Numerator, Big_Reals.Denominator (Source), Value, Status);
      if Status = Converted then
         return Success (Value);
      end if;
      return Failure (Aclida.Errors.Make_Error (To_String_Type ("Value out of " & Target_Name & " range")));
   end Convert_Exact_Result;

   function Convert_Exact_Float is new
     Convert_Exact_Result
       (Float,
        Float_Results.Result,
        "Float",
        Float_Results.Success,
        Float_Results.Failure,
        Round_Float);
   function To_Float (Source : Big_Reals.Valid_Big_Real) return Float_Results.Result renames Convert_Exact_Float;

   function Convert_Exact_Long_Float is new
     Convert_Exact_Result
       (Long_Float,
        Long_Float_Results.Result,
        "Long_Float",
        Long_Float_Results.Success,
        Long_Float_Results.Failure,
        Round_Long_Float);
   function To_Long_Float (Source : Big_Reals.Valid_Big_Real) return Long_Float_Results.Result
   renames Convert_Exact_Long_Float;

   ---------------------------------------------------------------------------
   --  Generic Integer Conversions
   ---------------------------------------------------------------------------

   package body Signed_Conversion is

      package Conversions is new Big_Integers.Signed_Conversions (Integer_Type);

      function To_Signed (Source : String_Type) return Signed_Results.Result is
         Value  : Big_Integers.Big_Integer;
         Status : Integer_Parse_Status;
      begin
         Parse_Integer_Literal
           (Source,
            Limit_Bits
              (Conversions.To_Big_Integer (Integer_Type'First), Conversions.To_Big_Integer (Integer_Type'Last)),
            Value,
            Status);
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
         Parse_Integer_Literal
           (Source,
            Limit_Bits
              (Conversions.To_Big_Integer (Modular_Type'First), Conversions.To_Big_Integer (Modular_Type'Last)),
            Value,
            Status);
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

      package Fixed_Conversions is new Big_Reals.Fixed_Conversions (Fixed_Type);

      --  A value at or above 2**Range_Exponent is outside the fixed-point range.
      --  The exponent is read from the Long_Float image of each bound, which can
      --  only overshoot, so the test is conservative and the exact In_Range check
      --  below still decides. GNAT's fixed-point types are at most 128 bits wide,
      --  far below BIT_CAP, so the clamp never changes the test.
      Range_Exponent : constant Natural :=
        Natural'Max
          (0,
           Integer'Min
             (BIT_CAP,
              Integer'Max
                (Long_Float'Exponent (Long_Float (Fixed_Type'Last)),
                 Long_Float'Exponent (Long_Float (Fixed_Type'First)))));

      --  A value below 2**Tiny_Exponent is below Fixed_Type'Small / 2 and rounds
      --  to zero. The margin of 3 covers the rounding of Small to Long_Float,
      --  which moves its exponent by at most one.
      Tiny_Exponent : constant Integer := Long_Float'Exponent (Long_Float (Fixed_Type'Small)) - 3;

      Scale_Floor : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (-1_000_000);

      --  Exact Big_Real value of a literal, or the status that rules it out.
      procedure Literal_Value
        (Literal : Radix_Literals.Exact_Value; Value : out Big_Reals.Big_Real; Status : out Real_Conversion_Status)
      is
         Bits : constant Natural := Bit_Length (Literal.Significand);
         Log2 : constant Natural := Log2_Floor (Literal.Radix);
      begin
         Status := Converted;
         Value := Big_Reals.To_Big_Real (Zero);
         if Literal.Significand = Zero then
            return;
         end if;

         if Literal.Scale >= Zero then
            if Literal.Scale >= Big_Integers.To_Big_Integer (Range_Exponent) then
               Status := Out_Of_Range;
               return;
            end if;
            declare
               Shift : constant Natural := Shift_Of (Literal.Scale, Range_Exponent);
            begin
               if Integer (Bits) - 1 + Integer (Log2) * Integer (Shift) >= Integer (Range_Exponent) then
                  Status := Out_Of_Range;
                  return;
               end if;
               Value := Big_Reals.To_Big_Real (Literal.Significand * Radix_Power (Literal.Radix, Shift));
            end;
         else
            if Literal.Scale < Scale_Floor then
               return;
            end if;
            declare
               K : constant Natural := Shift_Of (-Literal.Scale, 1_000_000);
            begin
               if Integer (Bits) - Integer (Log2) * Integer (K) <= Tiny_Exponent then
                  return;
               end if;
               if Literal.Radix /= 10 or else K > DECIMAL_POWER_LIMIT then
                  Status := Invalid_Format;
                  return;
               end if;
               Value := Big_Reals.To_Big_Real (Literal.Significand) / Big_Reals.To_Big_Real (Radix_Power (10, K));
            end;
         end if;

         if Literal.Negative then
            Value := -Value;
         end if;
      end Literal_Value;

      function To_Fixed (Source : String_Type) return Fixed_Results.Result is
         Exact  : constant Radix_Literals.Exact_Result := Parse_Literal (Source);
         Value  : Big_Reals.Big_Real := Big_Reals.To_Big_Real (Zero);
         Status : Real_Conversion_Status := Invalid_Format;
      begin
         if Exact.Status = Radix_Literals.Ok then
            Literal_Value (Exact.Value, Value, Status);
         end if;

         if Status = Invalid_Format then
            return
              Fixed_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Invalid number format: '") & Source & To_String_Type ("'")));
         end if;

         --  Check against the exact bounds (Big_Reals), never through a
         --  rounding Long_Float: a value just above 'Last is a Failure even
         --  when a binary64 bound rounds it onto the bound.
         if Status = Out_Of_Range
           or else not Big_Reals.In_Range
                         (Value,
                          Low  => Fixed_Conversions.To_Big_Real (Fixed_Type'First),
                          High => Fixed_Conversions.To_Big_Real (Fixed_Type'Last))
         then
            return
              Fixed_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Value out of fixed-point range: '") & Source & To_String_Type ("'")));
         end if;

         return Fixed_Results.Success (Fixed_Conversions.From_Big_Real (Value));
      end To_Fixed;

   end Fixed_Point_Conversion;

end Aclida.Conversion;
