-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Numerics.Big_Numbers.Big_Integers;
with Ada.Strings.Fixed;
with Interfaces;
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

   ---------------------------------------------------------------------------
   --  Internal Helper: Literal Text to Exact Value
   ---------------------------------------------------------------------------

   --  Outcome of reading a literal as an integer of any size.
   type Integer_Parse_Status is (Parsed, Invalid_Format, Not_An_Integer, Too_Large);

   --  Every string conversion reads its numeral through Radix_Literals.Parse_Exact,
   --  which never raises: a syntax error, or a significand or exponent beyond
   --  its digit limits, is Invalid_Format. Surrounding spaces are ignored, as
   --  T'Value does.
   function Parse_Literal (Source : UTF_8_String) return Radix_Literals.Exact_Result
   is (Radix_Literals.Parse_Exact (Ada.Strings.Fixed.Trim (Source, Ada.Strings.Both)));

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
   function Radix_Power (Radix : Positive; Exponent : Natural) return Big_Integers.Big_Integer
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
     (Source : UTF_8_String; Limit : Natural; Value : out Big_Integers.Big_Integer; Status : out Integer_Parse_Status)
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
         Text    : constant String := Ada.Strings.Fixed.Trim (Source, Ada.Strings.Both);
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

   --  Outcome of a real conversion. Too_Precise is a literal whose exact
   --  operands would need more than WORK_BITS bits, or a fixed-point type whose
   --  Small is beyond 512 bits: reported as such, not as a malformed numeral.
   --  A decimal literal never reaches it for Float or Long_Float (its
   --  denominator 5**K stays below 5,800 bits where the value is in range), and
   --  a based literal has no negative scale.
   type Real_Conversion_Status is (Converted, Invalid_Format, Out_Of_Range, Too_Precise);

   --  Bit budget of every bignum the real conversions form: below GNAT's
   --  Big_Integer capacity of 6,432 bits (KI-043), with room for the one or two
   --  extra bits of the final comparisons.
   WORK_BITS : constant := 6_400;

   --  Largest exponent magnitude a power is ever considered for: bigger
   --  ones are decided by the magnitude test alone.
   POWER_CLAMP : constant := 100_000;

   --  Bound of the binary exponent Reduce_Literal returns: at most 4 (the
   --  two-adicity of radix 16) times POWER_CLAMP.
   BIN_EXP_LIMIT : constant := 400_000;

   --  Position of a value against two exponents, decided without forming a
   --  power: value >= 2**High (Above), value < 2**Low (Below), or neither.
   type Magnitude_Class is (Above, Below, Inside);

   --  floor (1000 * log2 Radix).
   function Log2_Milli_Floor (Radix : Radix_Literals.Radix_Range) return Natural
   is (case Radix is
         when 2  => 1_000,
         when 3  => 1_584,
         when 4  => 2_000,
         when 5  => 2_321,
         when 6  => 2_584,
         when 7  => 2_807,
         when 8  => 3_000,
         when 9  => 3_169,
         when 10 => 3_321,
         when 11 => 3_459,
         when 12 => 3_584,
         when 13 => 3_700,
         when 14 => 3_807,
         when 15 => 3_906,
         when 16 => 4_000);

   --  Radix = 2**Two_Adicity * Odd_Part.
   function Two_Adicity (Radix : Radix_Literals.Radix_Range) return Natural
   is (case Radix is
         when 2 | 6 | 10 | 14 => 1,
         when 4 | 12          => 2,
         when 8               => 3,
         when 16              => 4,
         when others          => 0);

   function Odd_Part (Radix : Radix_Literals.Radix_Range) return Positive
   is (case Radix is
         when 2 | 4 | 8 | 16 => 1,
         when 6 | 12         => 3,
         when 10             => 5,
         when 14             => 7,
         when others         => Radix);

   --  ceil (1000 * log2 Odd), for the odd parts of the radices.
   function Odd_Log2_Milli_Ceiling (Odd : Positive) return Natural
   is (case Odd is
         when 3      => 1_585,
         when 5      => 2_322,
         when 7      => 2_808,
         when 9      => 3_170,
         when 11     => 3_460,
         when 13     => 3_701,
         when 15     => 3_907,
         when others => 0);

   --  ceil (log2 Radix): an integer upper bound of the bits one digit of
   --  scale adds.
   function Log2_Ceiling (Radix : Radix_Literals.Radix_Range) return Natural
   is (case Radix is
         when 2      => 1,
         when 3 | 4  => 2,
         when 5 .. 8 => 3,
         when others => 4);

   --  Where is the exact value of a non-zero literal against 2**High and
   --  2**Low? Only bit lengths and exponent magnitudes are used (the clamp
   --  keeps every product far below Integer'Last): no power is formed.
   function Classify (Literal : Radix_Literals.Exact_Value; High, Low : Integer) return Magnitude_Class
   with
     Pre  => Literal.Significand /= Zero and then High in -100_000 .. 100_000 and then Low in -100_000 .. 100_000,
     Post =>
       (if Classify'Result = Inside
        then
          Literal.Scale > Big_Integers.To_Big_Integer (-POWER_CLAMP)
          and then Literal.Scale < Big_Integers.To_Big_Integer (POWER_CLAMP))
   is
      Bits : constant Natural := Bit_Length (Literal.Significand);
   begin
      if Literal.Scale >= Zero then
         if Literal.Scale >= Big_Integers.To_Big_Integer (POWER_CLAMP) then
            return Above;
         end if;
         declare
            S : constant Natural := Shift_Of (Literal.Scale, POWER_CLAMP);
         begin
            --  value < 2**(Bits + ceil (log2 Radix) * S)
            if Bits + Log2_Ceiling (Literal.Radix) * S <= Low then
               return Below;
            end if;
            --  value >= 2**(Bits - 1 + floor (log2 Radix) * S)
            if Bits - 1 + Log2_Floor (Literal.Radix) * S >= High then
               return Above;
            end if;
            return Inside;
         end;
      end if;

      if Literal.Scale <= Big_Integers.To_Big_Integer (-POWER_CLAMP) then
         --  value < 2**(Bits - 100,000 * log2 Radix), far below any Low
         return Below;
      end if;
      declare
         K : constant Natural := Shift_Of (-Literal.Scale, POWER_CLAMP);
      begin
         --  value < 2**(Bits - K * log2 Radix), the logarithm rounded down
         if Bits * 1_000 - K * Log2_Milli_Floor (Literal.Radix) <= Low * 1_000 then
            return Below;
         end if;
         --  value >= 2**(Bits - 1 - K * ceil (log2 Radix))
         if Bits - 1 - K * Log2_Ceiling (Literal.Radix) >= High then
            return Above;
         end if;
         return Inside;
      end;
   end Classify;

   --  Literal as Num / Den * 2**Bin_Exp: Num = Significand * Odd**S and
   --  Den = 1 for a scale S >= 0, Num = Significand and Den = Odd**K for a
   --  scale -K, Odd being the odd part of the radix and its powers of two
   --  going to Bin_Exp. The scale is one that Classify left Inside, so S or K
   --  is small; Too_Precise, from a bound on the bits of the power, is the
   --  belt for a caller that did not classify: no operand then reaches the
   --  bignum capacity, and Num and Den have at most WORK_BITS bits.
   procedure Reduce_Literal
     (Literal : Radix_Literals.Exact_Value;
      Num     : out Big_Integers.Big_Integer;
      Den     : out Big_Integers.Big_Integer;
      Bin_Exp : out Integer;
      Status  : out Real_Conversion_Status)
   with
     Pre  =>
       Literal.Scale > Big_Integers.To_Big_Integer (-POWER_CLAMP)
       and then Literal.Scale < Big_Integers.To_Big_Integer (POWER_CLAMP),
     Post => Bin_Exp in -BIN_EXP_LIMIT .. BIN_EXP_LIMIT and then Den >= One_Big
   is
      Bits     : constant Natural := Bit_Length (Literal.Significand);
      Odd      : constant Positive := Odd_Part (Literal.Radix);
      Adic     : constant Natural := Two_Adicity (Literal.Radix);
      Negative : constant Boolean := Literal.Scale < Zero;
      Steps    : constant Natural := Shift_Of ((if Negative then -Literal.Scale else Literal.Scale), POWER_CLAMP);
   begin
      Num := Literal.Significand;
      Den := One_Big;
      Bin_Exp := 0;
      Status := Converted;
      --  Bits of the power, plus those of the significand it multiplies when
      --  the scale is positive (the denominator Odd**K stands alone).
      --  Structural-coverage exemption (deactivated code). Steps is small
      --  whenever the literal is Inside, for every caller. A negative scale
      --  occurs only for a decimal literal (the exponent of a based literal
      --  is never negative: radix_literals.ads, Unexpected_Exponent, lines
      --  40-43), whose Odd part is 5, so 5**K has 2.33 K bits, and the
      --  significand has at most 6,311 bits (below 10**1900):
      --    * Long_Float (Low = -1,075): K < (6,311 + 1,075) * 1000 / 3321, so
      --      K <= 2,224 and 5**K has at most 5,165 bits; a positive scale
      --      has S <= 341 (High = 1,024);
      --    * Float (Low = -150): K <= 1,945 (4,516 bits); S <= 42 (High = 128);
      --    * a fixed-point type (High at most 642, Low at least -514): K <=
      --      2,055 (4,772 bits); S <= 214.
      --  The belt trips from K = 2,757 (6,400 bits), which would need a
      --  significand of more than 8,000 bits, above what Parse_Exact returns
      --  and above the BIT_CAP of Bit_Length. It is kept so that absence of
      --  run-time errors does not depend on that output shape: if
      --  radix_literals ever returns a negative scale for an odd radix, this
      --  returns Too_Precise instead of forming a power beyond the bignum
      --  capacity (KI-043).
      pragma
        Annotate
          (Xcov,
           Exempt_On,
           "size belt of Reduce_Literal: unreachable while Parse_Exact never gives a based literal a "
             & "negative Scale and Classify bounds the exponent; kept for AoRTE should that contract change");
      if (if Negative then 0 else Bits) + Steps * Odd_Log2_Milli_Ceiling (Odd) / 1_000 + 1 > WORK_BITS then
         Status := Too_Precise;
         return;
      end if;
      pragma Annotate (Xcov, Exempt_Off);

      if Negative then
         Bin_Exp := -(Adic * Steps);
         Den := Radix_Power (Odd, Steps);
      else
         Bin_Exp := Adic * Steps;
         Num := Literal.Significand * Radix_Power (Odd, Steps);
      end if;
   end Reduce_Literal;

   --  Round a rational to Target, nearest, ties to even. Negative carries
   --  the sign, which is kept for zero. The value is |Abs_Num / Den|.

   generic
      type Target is digits <>;
   procedure Round_To_Target
     (Negative     : Boolean;
      Abs_Num, Den : Big_Integers.Big_Integer;
      Bin_Exp      : Integer;
      Value        : out Target;
      Status       : out Real_Conversion_Status)
   with Pre => Den > Big_Integers.To_Big_Integer (0) and then Bin_Exp in -BIN_EXP_LIMIT .. BIN_EXP_LIMIT;

   procedure Round_To_Target
     (Negative     : Boolean;
      Abs_Num, Den : Big_Integers.Big_Integer;
      Bin_Exp      : Integer;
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
      --  The value is Abs_Num / Den * 2**Bin_Exp: Exponent now includes the
      --  binary exponent, while the division below works on Abs_Num / Den
      --  alone (its scale is Scale - Bin_Exp).
      Exponent := Exponent + Bin_Exp;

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
            Divide_And_Round (-Integer (Unit_Scale) - Bin_Exp);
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
      Divide_And_Round (Exponent - Precision + 1 - Bin_Exp);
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
           Bin_Exp      : Integer;
           Value        : out Target;
           Status       : out Real_Conversion_Status);
   procedure Convert_Literal_Real
     (Literal : Radix_Literals.Exact_Value; Value : out Target; Status : out Real_Conversion_Status);

   procedure Convert_Literal_Real
     (Literal : Radix_Literals.Exact_Value; Value : out Target; Status : out Real_Conversion_Status)
   is
      Emax           : constant Natural := Natural'Max (Target'Machine_Emax, 1);
      Half_Subnormal : constant Integer := Target'Machine_Emin - 1 - Target'Machine_Mantissa;
      Negative       : constant Boolean := Literal.Negative;
      Num, Den       : Big_Integers.Big_Integer;
      Bin_Exp        : Integer;
   begin
      Value := 0.0;

      if Literal.Significand = Zero then
         Status := Converted;
         Value := (if Negative then -0.0 else 0.0);
         return;
      end if;

      --  Decided on magnitudes alone, with no power formed: at or above
      --  2**Emax is out of range, below half the smallest subnormal rounds to
      --  a signed zero.
      case Classify (Literal, Emax, Half_Subnormal) is
         when Above  =>
            Status := Out_Of_Range;

         when Below  =>
            Status := Converted;
            Value := (if Negative then -0.0 else 0.0);

         when Inside =>
            --  Otherwise the exact rational is rounded; the radix powers of
            --  two stay in the binary exponent, so a decimal denominator is
            --  5**K, not 10**K, and every literal that Classify leaves inside
            --  is converted (Too_Precise aside).
            Reduce_Literal (Literal, Num, Den, Bin_Exp, Status);
            --  Structural-coverage exemption (deactivated code): Reduce_Literal
            --  reports Too_Precise only for a power beyond WORK_BITS, which its
            --  Inside literals never reach while Parse_Exact gives no based
            --  literal a negative Scale (see Reduce_Literal). The test is kept
            --  so that the call to Round never sees an unbounded operand.
            pragma
              Annotate
                (Xcov,
                 Exempt_On,
                 "Reduce_Literal size belt: unreachable while Parse_Exact never gives a based literal a "
                   & "negative Scale; kept for AoRTE should that contract change");
            if Status /= Converted then
               return;
            end if;
            pragma Annotate (Xcov, Exempt_Off);

            Round (Negative, Num, Den, Bin_Exp, Value, Status);
      end case;
   end Convert_Literal_Real;

   procedure Round_Float is new Round_To_Target (Float);
   procedure Round_Long_Float is new Round_To_Target (Long_Float);
   procedure Convert_To_Float is new Convert_Literal_Real (Float, Round_Float);
   procedure Convert_To_Long_Float is new Convert_Literal_Real (Long_Float, Round_Long_Float);

   ---------------------------------------------------------------------------
   --  Integer Conversion Functions
   ---------------------------------------------------------------------------

   --  The Failure texts of the generic integer conversions (through
   --  Integer_Failure_Message) and of the real conversions (through
   --  Real_Failure_Message): a fixed prefix, the caller's text, and a closing
   --  quote, joined in one place from a Failure_Kind. To_Integer,
   --  To_Long_Integer and To_Long_Long_Integer build theirs inline, with their
   --  own wording.
   type Failure_Kind is
     (Invalid_Integer,
      Integer_Range,
      Invalid_Number,
      Float_Too_Precise,
      Long_Float_Too_Precise,
      Fixed_Too_Precise,
      Float_Range,
      Long_Float_Range,
      Fixed_Range);

   --  Prefix & Source, well formed and with the length and the lower bound of
   --  its parts: a separate function, so that its VC does not carry the
   --  concatenation with Suffix.
   function Concat_Head (Prefix : UTF_8_String; Source : UTF_8_String) return UTF_8_String
   with
     Global => null,
     Pre    =>
       Prefix'First = 1 and then Prefix'Length in 1 .. MAX_PREFIX_LENGTH and then Source'Length <= MAX_INPUT_LENGTH,
     Post   => Concat_Head'Result'First = 1 and then Concat_Head'Result'Length = Prefix'Length + Source'Length
   is
   begin
      Aclida.UTF_8.Lemma_Concatenation (Prefix, Source);
      return Prefix & Source;
   end Concat_Head;

   --  Prefix & Source & Suffix, the text of a failure message (Framed states
   --  the bound MAX_FRAME_LENGTH of the octets it adds to Source).
   function Framed (Prefix : UTF_8_String; Source : UTF_8_String; Suffix : UTF_8_String) return UTF_8_String
   with
     Global => null,
     Pre    =>
       Prefix'First = 1
       and then Prefix'Length in 1 .. MAX_PREFIX_LENGTH
       and then Suffix'First = 1
       and then Suffix'Length <= MAX_SUFFIX_LENGTH
       and then Source'Length <= MAX_INPUT_LENGTH
   is
      Head : constant UTF_8_String := Concat_Head (Prefix, Source);
   begin
      Aclida.UTF_8.Lemma_Concatenation (Head, Suffix);
      return Head & Suffix;
   end Framed;

   function Failure_Prefix (Kind : Failure_Kind) return UTF_8_String
   is (case Kind is
         when Invalid_Integer        => "Invalid integer format: '",
         when Integer_Range          => "Value out of range or not an integer: '",
         when Invalid_Number         => "Invalid number format: '",
         when Float_Too_Precise      => "Value too precise to convert exactly to Float: '",
         when Long_Float_Too_Precise => "Value too precise to convert exactly to Long_Float: '",
         when Fixed_Too_Precise      => "Value too precise to convert exactly to fixed-point: '",
         when Float_Range            => "Value out of Float range: '",
         when Long_Float_Range       => "Value out of Long_Float range: '",
         when Fixed_Range            => "Value out of fixed-point range: '")
   with Post => Failure_Prefix'Result'Length in 1 .. MAX_PREFIX_LENGTH;

   function Failure_Message (Kind : Failure_Kind; Source : UTF_8_String) return UTF_8_String
   is (Framed (Failure_Prefix (Kind), Source, "'"))
   with Pre => Source'Length <= MAX_INPUT_LENGTH;

   function Integer_Failure_Message (Source : UTF_8_String; Status : Integer_Parse_Status) return UTF_8_String
   is (Failure_Message ((if Status = Invalid_Format then Invalid_Integer else Integer_Range), Source))
   with Pre => Source'Length <= MAX_INPUT_LENGTH;

   function To_Integer (Source : UTF_8_String) return Integer_Results.Result is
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
         return Integer_Results.Failure (Aclida.Errors.Make_Error (Framed ("Invalid integer format: '", Source, "'")));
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
             (Aclida.Errors.Make_Error (Framed ("Value out of Integer range or not an integer: '", Source, "'")));
      end if;
   end To_Integer;

   function To_Long_Integer (Source : UTF_8_String) return Long_Integer_Results.Result is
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
           Long_Integer_Results.Failure (Aclida.Errors.Make_Error (Framed ("Invalid integer format: '", Source, "'")));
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
             (Aclida.Errors.Make_Error (Framed ("Value out of Long_Integer range or not an integer: '", Source, "'")));
      end if;
   end To_Long_Integer;

   function To_Long_Long_Integer (Source : UTF_8_String) return Long_Long_Integer_Results.Result is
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
             (Aclida.Errors.Make_Error (Framed ("Invalid integer format: '", Source, "'")));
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
                (Framed ("Value out of Long_Long_Integer range or not an integer: '", Source, "'")));
      end if;
   end To_Long_Long_Integer;

   --  Failure text of a real conversion that did not convert. One function
   --  forms every such text, so the entry points share one message site.
   type Real_Target is (Float_Target, Long_Float_Target, Fixed_Target);

   function Real_Failure_Message
     (Status : Real_Conversion_Status; Target : Real_Target; Source : UTF_8_String) return UTF_8_String
   is (Failure_Message
         ((case Status is
             when Invalid_Format           => Invalid_Number,
             when Too_Precise              =>
               (case Target is
                  when Float_Target      => Float_Too_Precise,
                  when Long_Float_Target => Long_Float_Too_Precise,
                  when Fixed_Target      => Fixed_Too_Precise),
             when Out_Of_Range | Converted =>
               (case Target is
                  when Float_Target      => Float_Range,
                  when Long_Float_Target => Long_Float_Range,
                  when Fixed_Target      => Fixed_Range)),
          Source))
   with Pre => Source'Length <= MAX_INPUT_LENGTH;

   ---------------------------------------------------------------------------
   --  Floating-Point Conversion Functions
   ---------------------------------------------------------------------------

   function To_Float (Source : UTF_8_String) return Float_Results.Result is
      Exact  : constant Radix_Literals.Exact_Result := Parse_Literal (Source);
      Value  : Float := 0.0;
      Status : Real_Conversion_Status := Invalid_Format;
   begin
      if Exact.Status = Radix_Literals.Ok then
         Convert_To_Float (Exact.Value, Value, Status);
      end if;

      if Status = Converted then
         return Float_Results.Success (Value);
      end if;
      return Float_Results.Failure (Aclida.Errors.Make_Error (Real_Failure_Message (Status, Float_Target, Source)));
   end To_Float;

   function To_Long_Float (Source : UTF_8_String) return Long_Float_Results.Result is
      Exact  : constant Radix_Literals.Exact_Result := Parse_Literal (Source);
      Value  : Long_Float := 0.0;
      Status : Real_Conversion_Status := Invalid_Format;
   begin
      if Exact.Status = Radix_Literals.Ok then
         Convert_To_Long_Float (Exact.Value, Value, Status);
      end if;

      if Status = Converted then
         return Long_Float_Results.Success (Value);
      end if;
      return
        Long_Float_Results.Failure
          (Aclida.Errors.Make_Error (Real_Failure_Message (Status, Long_Float_Target, Source)));
   end To_Long_Float;

   --  Share result handling across the exact (Valid_Big_Real) entry points.
   generic
      type Target is digits <>;
      type Conversion_Result is private;
      Target_Name : UTF_8_String;
      with function Success (Value : Target) return Conversion_Result;
      with function Failure (Error : Aclida.Errors.String_Error) return Conversion_Result;
      with
        procedure Round
          (Negative     : Boolean;
           Abs_Num, Den : Big_Integers.Big_Integer;
           Bin_Exp      : Integer;
           Value        : out Target;
           Status       : out Real_Conversion_Status);
   function Convert_Exact_Result (Source : Big_Reals.Valid_Big_Real) return Conversion_Result;

   function Convert_Exact_Result (Source : Big_Reals.Valid_Big_Real) return Conversion_Result is
      Numerator : constant Big_Integers.Big_Integer := Big_Reals.Numerator (Source);
      Value     : Target;
      Status    : Real_Conversion_Status;
   begin
      Round (Numerator < Zero, abs Numerator, Big_Reals.Denominator (Source), 0, Value, Status);
      if Status = Converted then
         return Success (Value);
      end if;
      return Failure (Aclida.Errors.Make_Error (Framed ("Value out of ", Target_Name, " range")));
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

      function To_Signed (Source : UTF_8_String) return Signed_Results.Result is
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

      function To_Modular (Source : UTF_8_String) return Modular_Results.Result is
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

      --  Fixed_Type'Small is the rational Small_Numerator / Small_Denominator,
      --  and a value of the type is Mantissa * Small for an integral Mantissa.
      --  The conversion works on mantissas: the literal, divided by Small,
      --  is rounded to an integer (nearest, ties away from zero, as GNAT's
      --  own Big_Reals.Fixed_Conversions does) and compared with the
      --  mantissas of 'First and 'Last. Nothing of Big_Reals or its
      --  Fixed_Conversions is used: their ordering and arithmetic
      --  cross-multiply operands and can exhaust the bignum, and the latter
      --  does not elaborate for a Small beyond 128 bits.

      package Mantissa_Conversions is new Big_Integers.Signed_Conversions (Long_Long_Long_Integer);
      package Chunk_Conversions is new Big_Integers.Unsigned_Conversions (Interfaces.Unsigned_64);

      Two : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (2);

      --  Small_Numerator and Small_Denominator as 64-bit chunks, lowest first
      --  (their size is not bounded by the language). Eight chunks, 512 bits,
      --  are read; a Small beyond that is reported, not truncated.
      function Numerator_Chunk (Index : Natural) return Interfaces.Unsigned_64
      is (case Index is
            when 0      => Interfaces.Unsigned_64 (Fixed_Type'Small_Numerator mod 2**64),
            when 1      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Numerator / 2**64) mod 2**64),
            when 2      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Numerator / 2**128) mod 2**64),
            when 3      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Numerator / 2**192) mod 2**64),
            when 4      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Numerator / 2**256) mod 2**64),
            when 5      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Numerator / 2**320) mod 2**64),
            when 6      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Numerator / 2**384) mod 2**64),
            when 7      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Numerator / 2**448) mod 2**64),
            when others => 0);

      function Denominator_Chunk (Index : Natural) return Interfaces.Unsigned_64
      is (case Index is
            when 0      => Interfaces.Unsigned_64 (Fixed_Type'Small_Denominator mod 2**64),
            when 1      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Denominator / 2**64) mod 2**64),
            when 2      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Denominator / 2**128) mod 2**64),
            when 3      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Denominator / 2**192) mod 2**64),
            when 4      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Denominator / 2**256) mod 2**64),
            when 5      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Denominator / 2**320) mod 2**64),
            when 6      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Denominator / 2**384) mod 2**64),
            when 7      => Interfaces.Unsigned_64 ((Fixed_Type'Small_Denominator / 2**448) mod 2**64),
            when others => 0);

      function Small_Numerator_Value return Big_Integers.Big_Integer is
         Base   : constant Big_Integers.Big_Integer := Two**64;
         Result : Big_Integers.Big_Integer := Zero;
      begin
         for Index in reverse 0 .. 7 loop
            Result := Result * Base + Chunk_Conversions.To_Big_Integer (Numerator_Chunk (Index));
         end loop;
         return Result;
      end Small_Numerator_Value;

      function Small_Denominator_Value return Big_Integers.Big_Integer is
         Base   : constant Big_Integers.Big_Integer := Two**64;
         Result : Big_Integers.Big_Integer := Zero;
      begin
         for Index in reverse 0 .. 7 loop
            Result := Result * Base + Chunk_Conversions.To_Big_Integer (Denominator_Chunk (Index));
         end loop;
         return Result;
      end Small_Denominator_Value;

      --  False for a Small whose numerator or denominator has more than 512
      --  bits: every conversion is then Too_Precise.
      Small_Is_Supported : constant Boolean :=
        Fixed_Type'Small_Numerator / 2**448 + Fixed_Type'Small_Denominator / 2**448 < 2**64;

      Small_Num : constant Big_Integers.Big_Integer := Small_Numerator_Value;
      Small_Den : constant Big_Integers.Big_Integer := Small_Denominator_Value;

      --  Mantissas of 'First and 'Last, and a bit count above both magnitudes.
      First_Mantissa : constant Big_Integers.Big_Integer :=
        Mantissa_Conversions.To_Big_Integer (Long_Long_Long_Integer'Integer_Value (Fixed_Type'First));
      Last_Mantissa  : constant Big_Integers.Big_Integer :=
        Mantissa_Conversions.To_Big_Integer (Long_Long_Long_Integer'Integer_Value (Fixed_Type'Last));
      Mantissa_Bits  : constant Natural := Limit_Bits (First_Mantissa, Last_Mantissa);

      Num_Bits : constant Natural := Bit_Length (Small_Num);
      Den_Bits : constant Natural := Bit_Length (Small_Den);

      --  X = Odd_Part_Of (X) * 2**Twos_Of (X), for X > 0 (the loop is bounded
      --  by BIT_CAP: a Small has at most 512 bits).
      function Twos_Of (X : Big_Integers.Big_Integer) return Natural is
         Rest  : Big_Integers.Big_Integer := X;
         Count : Natural := 0;
      begin
         for Step in 1 .. BIT_CAP loop
            pragma Loop_Invariant (Count = Step - 1);
            exit when Rest rem Two /= Zero;
            Rest := Rest / Two;
            Count := Count + 1;
         end loop;
         return Count;
      end Twos_Of;

      function Odd_Part_Of (X : Big_Integers.Big_Integer) return Big_Integers.Big_Integer is
         Rest : Big_Integers.Big_Integer := X;
      begin
         for Step in 1 .. BIT_CAP loop
            exit when Rest rem Two /= Zero;
            Rest := Rest / Two;
         end loop;
         return Rest;
      end Odd_Part_Of;

      --  Small = (Num_Odd / Den_Odd) * 2**(Num_Twos - Den_Twos). Only the odd
      --  parts are multiplied into the operands; the powers of two go to the
      --  binary exponent, so a Small such as 2**-127 costs no bits.
      Num_Odd      : constant Big_Integers.Big_Integer := Odd_Part_Of (Small_Num);
      Den_Odd      : constant Big_Integers.Big_Integer := Odd_Part_Of (Small_Den);
      Num_Twos     : constant Natural := Twos_Of (Small_Num);
      Den_Twos     : constant Natural := Twos_Of (Small_Den);
      Num_Odd_Bits : constant Natural := Bit_Length (Num_Odd);
      Den_Odd_Bits : constant Natural := Bit_Length (Den_Odd);

      --  Literal / Small, as Quotient + a fraction in [0, 1): Fraction says
      --  the fraction is not zero, Round_Up that it is at least one half.
      --  Every operand has at most WORK_BITS bits: the products are estimated
      --  from their factors' bit lengths before they are formed.
      procedure Divide_By_Small
        (Literal  : Radix_Literals.Exact_Value;
         Quotient : out Big_Integers.Big_Integer;
         Fraction : out Boolean;
         Round_Up : out Boolean;
         Status   : out Real_Conversion_Status)
      is
         --  The exact division of a literal that Classify left Inside. value
         --  / Small = Num * Den_Odd * 2**Net / (Den * Num_Odd), Net being
         --  Bin_Exp plus the powers of two of Small_Den, less those of
         --  Small_Num. Each product is estimated from its factors' bit
         --  lengths before it is formed.
         procedure Divide_Inside
         with
           Pre =>
             Literal.Scale > Big_Integers.To_Big_Integer (-POWER_CLAMP)
             and then Literal.Scale < Big_Integers.To_Big_Integer (POWER_CLAMP);

         procedure Divide_Inside is
            Num, Den, Dividend, Divisor, Remainder : Big_Integers.Big_Integer;
            Bin_Exp                                : Integer;
            Net                                    : Integer;
         begin
            Reduce_Literal (Literal, Num, Den, Bin_Exp, Status);
            Net := Bin_Exp + Den_Twos - Num_Twos;
            --  Structural-coverage exemption (deactivated code): Reduce_Literal
            --  reports Too_Precise only for a power beyond WORK_BITS, which its
            --  Inside literals never reach while Parse_Exact gives no based
            --  literal a negative Scale (radix_literals.ads lines 40-43; see
            --  Reduce_Literal). The test is kept so that absence of run-time
            --  errors does not depend on that output shape.
            pragma
              Annotate
                (Xcov,
                 Exempt_On,
                 "Reduce_Literal size belt: unreachable while Parse_Exact never gives a based literal a "
                   & "negative Scale; kept for AoRTE should that contract change");
            if Status /= Converted then
               return;
            end if;
            pragma Annotate (Xcov, Exempt_Off);

            --  A Small whose odd denominator has some 90 bits or more, with a
            --  literal of about 1,900 digits, makes the dividend exceed the
            --  budget: Too_Precise (tested).
            if Integer'Max
                 (Bit_Length (Num) + Den_Odd_Bits + Integer'Max (Net, 0),
                  Bit_Length (Den) + Num_Odd_Bits + Integer'Max (-Net, 0))
              > WORK_BITS
            then
               Status := Too_Precise;
               return;
            end if;

            Dividend := Num * Den_Odd * Two**Natural (Integer'Max (Net, 0));
            Divisor := Den * Num_Odd * Two**Natural (Integer'Max (-Net, 0));
            Quotient := Dividend / Divisor;
            Remainder := Dividend rem Divisor;
            Fraction := Remainder /= Zero;
            Round_Up := Remainder + Remainder >= Divisor;
         end Divide_Inside;
      begin
         Quotient := Zero;
         Fraction := False;
         Round_Up := False;
         Status := Converted;
         if not Small_Is_Supported then
            Status := Too_Precise;
         elsif Literal.Significand /= Zero then
            --  q = value / Small >= 2**Mantissa_Bits is above both mantissas
            --  (value >= 2**(Mantissa_Bits + Num_Bits - Den_Bits + 1)
            --  suffices), and q < 1/2 rounds to zero (value <
            --  2**(Num_Bits - Den_Bits - 2) suffices).
            case Classify (Literal, Mantissa_Bits + Num_Bits - Den_Bits + 1, Num_Bits - Den_Bits - 2) is
               when Above  =>
                  Status := Out_Of_Range;

               when Below  =>
                  Fraction := True;

               when Inside =>
                  Divide_Inside;
            end case;
         end if;
      end Divide_By_Small;

      function To_Fixed (Source : UTF_8_String) return Fixed_Results.Result is
         Exact    : constant Radix_Literals.Exact_Result := Parse_Literal (Source);
         Quotient : Big_Integers.Big_Integer := Zero;
         Fraction : Boolean := False;
         Round_Up : Boolean := False;
         Status   : Real_Conversion_Status := Invalid_Format;
      begin
         if Exact.Status = Radix_Literals.Ok then
            Divide_By_Small (Exact.Value, Quotient, Fraction, Round_Up, Status);
         end if;

         if Status /= Converted then
            return
              Fixed_Results.Failure (Aclida.Errors.Make_Error (Real_Failure_Message (Status, Fixed_Target, Source)));
         end if;

         declare
            --  A zero literal has no sign, whatever its text.
            Negative : constant Boolean := Exact.Value.Negative and then Exact.Value.Significand /= Zero;

            --  The exact value, before rounding, lies in 'First .. 'Last
            --  when its mantissa does: a value just above 'Last is a Failure
            --  even if it would round onto it.
            Within : constant Boolean :=
              (if Negative
               then
                 First_Mantissa < Zero
                 and then (Quotient < -First_Mantissa or else (Quotient = -First_Mantissa and then not Fraction))
                 and then (Last_Mantissa >= Zero or else Quotient >= -Last_Mantissa)
               else
                 (Quotient < Last_Mantissa or else (Quotient = Last_Mantissa and then not Fraction))
                 and then (First_Mantissa <= Zero or else Quotient >= First_Mantissa));
         begin
            if not Within then
               return
                 Fixed_Results.Failure
                   (Aclida.Errors.Make_Error (Real_Failure_Message (Out_Of_Range, Fixed_Target, Source)));
            end if;

            --  Ties go away from zero. The rounded mantissa stays within
            --  'First .. 'Last: it exceeds the truncated one by one only
            --  when the exact value is not at the bound.
            declare
               Magnitude : constant Big_Integers.Big_Integer := (if Round_Up then Quotient + One_Big else Quotient);
            begin
               return
                 Fixed_Results.Success
                   (Fixed_Type'Fixed_Value
                      (Mantissa_Conversions.From_Big_Integer (if Negative then -Magnitude else Magnitude)));
            end;
         end;
      end To_Fixed;

   end Fixed_Point_Conversion;

end Aclida.Conversion;
