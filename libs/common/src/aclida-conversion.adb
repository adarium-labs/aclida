-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Numerics.Big_Numbers.Big_Integers;
with Ada.Strings.Fixed;
with Vaton;
with Radix_Literals;

package body Aclida.Conversion
  with SPARK_Mode
is

   package Big_Integers renames Ada.Numerics.Big_Numbers.Big_Integers;
   package Big_Reals renames Ada.Numerics.Big_Numbers.Big_Reals;

   use type Vaton.Number_Kind;
   use type Radix_Literals.Parse_Status;
   --  Predefined operators of the bignum types are not directly visible
   --  through a package renaming (see .opencode/ada-lessons-learned.md,
   --  Types & Generics).
   use type Big_Integers.Big_Integer;
   use type Big_Reals.Big_Real;

   ---------------------------------------------------------------------------
   --  Internal Helper: Parse String to Vaton.Number
   ---------------------------------------------------------------------------

   --  Delegates to Radix_Literals.Parse so every conversion inherits
   --  multi-radix support out of the box: decimal, 0x/0o/0b prefixes,
   --  and Ada-style based literals (e.g. 16#FF#, 16#FF#E2). The parser
   --  returns a Vaton.Number, so the discriminant-dispatch logic in the
   --  To_* functions below is unchanged.
   --
   --  Leading and trailing spaces are ignored, as T'Value does: the one
   --  trimming point shared by the integer, float and fixed entry points,
   --  so all of them treat surrounding spaces identically.
   --
   --  Numeric literals are pure ASCII, so As_UTF_8 preserves them
   --  byte-for-byte on every anystrings backend. Any parse failure
   --  (syntax, overflow, storage) is folded into Vaton.NaN, matching
   --  the pre-existing failure signalling contract.
   --  Conservative allocation budget, checked before invoking either parser.
   --  Decimal operands use at most 1,900 digits (< 6,312 bits); based
   --  operands use at most 1,500 digits at radix <= 16 (< 6,001 bits).
   --  Counting both signs of the exponent also bounds denominators. This
   --  leaves headroom below GNAT's measured 6,432-bit Big_Integer limit.
   function Fits_Parser_Budget (Bytes : String) return Boolean is
      Prefixed    : constant Boolean :=
        Ada.Strings.Fixed.Index (Bytes, "0x") > 0
        or else Ada.Strings.Fixed.Index (Bytes, "0X") > 0
        or else Ada.Strings.Fixed.Index (Bytes, "0o") > 0
        or else Ada.Strings.Fixed.Index (Bytes, "0O") > 0
        or else Ada.Strings.Fixed.Index (Bytes, "0b") > 0
        or else Ada.Strings.Fixed.Index (Bytes, "0B") > 0;
      Based       : constant Boolean := Ada.Strings.Fixed.Index (Bytes, "#") > 0;
      Budget      : constant Natural := (if Based or Prefixed then 1_500 else 1_900);
      Digit_Count : Natural := 0;
      Exponent    : Natural := 0;
      Hashes      : Natural := 0;
      In_Exponent : Boolean := False;
   begin
      for C of Bytes loop
         pragma Loop_Invariant (Hashes <= 2);
         pragma Loop_Invariant (Digit_Count <= Budget);
         pragma Loop_Invariant (Exponent <= Budget);
         if C = '#' then
            Hashes := Natural'Min (2, Hashes + 1);
         elsif not Prefixed and then (not Based or else Hashes = 2) and then (C = 'e' or else C = 'E') then
            In_Exponent := True;
         elsif C in '0' .. '9' then
            if In_Exponent then
               if Exponent > Budget / 10 then
                  return False;
               end if;
               Exponent := Exponent * 10 + Character'Pos (C) - Character'Pos ('0');
            else
               Digit_Count := Digit_Count + 1;
            end if;
         elsif (Based or Prefixed) and then (C in 'a' .. 'f' | 'A' .. 'F') then
            Digit_Count := Digit_Count + 1;
         end if;
         if Digit_Count + Exponent > Budget then
            return False;
         end if;
      end loop;
      return True;
   end Fits_Parser_Budget;

   function Parse_String (Source : String_Type) return Vaton.Number is
      Bytes : constant String := Ada.Strings.Fixed.Trim (As_UTF_8 (Source), Ada.Strings.Both);
   begin
      if not Fits_Parser_Budget (Bytes) then
         return (Kind => Vaton.NaN);
      end if;
      declare
         Parsed : constant Radix_Literals.Parse_Result := Radix_Literals.Parse (Bytes);
      begin
         if Parsed.Status = Radix_Literals.Ok then
            return Parsed.Value;
         else
            return (Kind => Vaton.NaN);
         end if;
      end;
   end Parse_String;

   ---------------------------------------------------------------------------
   --  Internal Helper: Vaton.Number to an Exact Big_Integer
   ---------------------------------------------------------------------------

   --  Outcome of reading a Vaton.Number as an integer of any size.
   type Integer_Parse_Status is (Parsed, Invalid_Format, Not_An_Integer);

   package Big_Long_Conversions is new Big_Integers.Signed_Conversions (Long_Integer);
   package Big_Long_Long_Conversions is new Big_Integers.Signed_Conversions (Long_Long_Integer);

   --  Reads Num as its exact integer value when it denotes an integer of any
   --  size, including the Big_Integer Vaton returns for numerals of 19 digits
   --  or more. Not_An_Integer for a numeral with a point or exponent;
   --  Invalid_Format for a malformed one. No trimming: the caller decides.
   procedure Number_To_Big_Integer
     (Num : Vaton.Number; Value : out Big_Integers.Big_Integer; Status : out Integer_Parse_Status) is
   begin
      Value := Big_Integers.To_Big_Integer (0);
      case Num.Kind is
         when Vaton.NaN               =>
            Status := Invalid_Format;
            return;

         when Vaton.Integer           =>
            Value := Big_Integers.To_Big_Integer (Num.Integer);

         when Vaton.Long_Integer      =>
            Value := Big_Long_Conversions.To_Big_Integer (Num.Long_Integer);

         when Vaton.Long_Long_Integer =>
            Value := Big_Long_Long_Conversions.To_Big_Integer (Num.Long_Long_Integer);

         when Vaton.Big_Integer       =>
            Value := Num.Big_Integer;

         when others                  =>
            Status := Not_An_Integer;
            return;
      end case;
      Status := Parsed;
   end Number_To_Big_Integer;

   ---------------------------------------------------------------------------
   --  Internal Helper: Integer Literal to Big_Integer
   ---------------------------------------------------------------------------

   --  Parses Source (leading and trailing spaces ignored, as T'Value does,
   --  through the shared Parse_String) and returns its exact value when it
   --  denotes an integer of any size. Shared by the non-generic integer
   --  conversions and the generic ones, so both trim identically.
   --  @relation(FUNC-VAL-016)
   procedure Parse_Integer_Literal
     (Source : String_Type; Value : out Big_Integers.Big_Integer; Status : out Integer_Parse_Status)
   is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      Number_To_Big_Integer (Num, Value, Status);
   end Parse_Integer_Literal;

   ---------------------------------------------------------------------------
   --  Internal Helper: Vaton.Number to a Floating-Point Type
   ---------------------------------------------------------------------------

   --  Outcome of Convert_To_Real.
   type Real_Conversion_Status is (Converted, Invalid_Format, Out_Of_Range);

   One_Big : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (1);

   --  Number of significant bits of |X|: the position of its highest set bit
   --  plus one, and 0 for zero. Computed by repeated halving, so it never
   --  forms a power of two larger than X itself.
   function Bit_Length (X : Big_Integers.Big_Integer) return Natural is
      Two   : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (2);
      Zero  : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (0);
      Rest  : Big_Integers.Big_Integer := abs X;
      Count : Natural := 0;
   begin
      while Rest /= Zero loop
         Rest := Rest / Two;
         Count := Count + 1;
      end loop;
      return Count;
   end Bit_Length;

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
   --    * Big_Real and Big_Integer values are rounded exactly from their
   --      numerator and denominator, with an exact target range check.
   --
   --  Out_Of_Range means outside Target'First .. Target'Last: a value just
   --  above Target'Last is rejected even if it would round onto it.
   --  Magnitudes below the smallest subnormal round to zero.
   generic
      type Target is digits <>;
   procedure Convert_To_Real (Num : Vaton.Number; Value : out Target; Status : out Real_Conversion_Status);

   procedure Convert_To_Real (Num : Vaton.Number; Value : out Target; Status : out Real_Conversion_Status) is

      --  A machine float is already the nearest representable value of its own
      --  type, so one more range check suffices.
      procedure Convert_Machine_Float (Wide : Long_Long_Float) is
      begin
         if Wide >= Long_Long_Float (Target'First) and then Wide <= Long_Long_Float (Target'Last) then
            Value := Target (Wide);
         else
            Status := Out_Of_Range;
         end if;
      end Convert_Machine_Float;

      --  Round a rational Num/Den to Target, nearest, ties to even.
      --
      --  GNAT's Big_Reals.Float_Conversions cannot be used for every target:
      --  its range check converts Target'Last to a Big_Real, and on x86_64
      --  Long_Long_Float'Last is 1.19e4932, past the bignum capacity
      --  (STORAGE_ERROR, KI-043). This routine never forms such a value: it
      --  works from operand bit lengths and bounded right-division chunks.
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
      procedure Round_Rational (Num, Den : Big_Integers.Big_Integer) with Pre => Den > Big_Integers.To_Big_Integer (0)
      is
         Mantissa        : constant Natural := Target'Machine_Mantissa;
         Smallest_Normal : constant Integer := Target'Machine_Emin - 1;
         Emax            : constant Integer := Target'Machine_Emax;
         Two             : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (2);
         Zero            : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (0);
         One             : constant Big_Integers.Big_Integer := Big_Integers.To_Big_Integer (1);
         Negative        : constant Boolean := Num < Zero;
         Abs_Num         : constant Big_Integers.Big_Integer := abs Num;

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
            Comparison : Integer;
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
            Rest : Big_Integers.Big_Integer := V;
            Acc  : Target := 0.0;
            Bit  : Integer := P - 1;
            --  2**Bit as a Target, halved on the way down: plain arithmetic
            --  only, since GNATprove does not support 'Scaling with a
            --  non-static argument.
            Pow  : Target := 1.0;
         begin
            for K in 1 .. P - 1 loop
               Pow := Pow * 2.0;
            end loop;
            while Bit >= 0 loop
               if Rest >= Two**Bit then
                  Acc := Acc + Pow;
                  Rest := Rest - Two**Bit;
               end if;
               Pow := Pow / 2.0;
               Bit := Bit - 1;
            end loop;
            --  Acc IS Mantissa_Value: it is below 2**P <= 2**Mantissa, so it
            --  is exact in Target, and the caller's exponent supplies the
            --  binary scale.
            return Acc;
         end As_Fraction;
      begin
         pragma Assert (Target'Machine_Radix = 2);
         pragma Assert (Emax > Mantissa);
         pragma Assert (Smallest_Normal < 0);
         if Abs_Num = Zero then
            --  Big_Integer has no signed zero; machine zeros use the direct
            --  conversion path, which preserves their sign.
            pragma Assert (not Negative);
            Value := 0.0;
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
      end Round_Rational;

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
            Round_Rational (Big_Reals.Numerator (Num.Big_Real), Big_Reals.Denominator (Num.Big_Real));

         when Vaton.Big_Integer       =>
            Round_Rational (Num.Big_Integer, One_Big);
      end case;
   end Convert_To_Real;

   procedure Convert_To_Float is new Convert_To_Real (Float);
   procedure Convert_To_Long_Float is new Convert_To_Real (Long_Float);
   procedure Convert_To_Long_Long_Float is new Convert_To_Real (Long_Long_Float);

   ---------------------------------------------------------------------------
   --  Integer Conversion Functions
   ---------------------------------------------------------------------------

   function To_Integer (Source : String_Type) return Integer_Results.Result is
      package Conversions is new Big_Integers.Signed_Conversions (Integer);
      Value  : Big_Integers.Big_Integer;
      Status : Integer_Parse_Status;
   begin
      Parse_Integer_Literal (Source, Value, Status);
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
      Parse_Integer_Literal (Source, Value, Status);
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
      Parse_Integer_Literal (Source, Value, Status);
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

   --  Share result handling across exact targets: an extended target may
   --  cover every valid runtime Big_Real, while narrower targets can fail.
   generic
      type Target is digits <>;
      type Conversion_Result is private;
      Target_Name : String;
      with function Success (Value : Target) return Conversion_Result;
      with function Failure (Error : Aclida.Errors.String_Error) return Conversion_Result;
      with procedure Convert (Num : Vaton.Number; Value : out Target; Status : out Real_Conversion_Status);
   function Convert_Exact_Result (Source : Big_Reals.Valid_Big_Real) return Conversion_Result;

   function Convert_Exact_Result (Source : Big_Reals.Valid_Big_Real) return Conversion_Result is
      Value  : Target;
      Status : Real_Conversion_Status;
   begin
      Convert ((Kind => Vaton.Big_Real, Big_Real => Source), Value, Status);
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
        Convert_To_Float);
   function To_Float (Source : Big_Reals.Valid_Big_Real) return Float_Results.Result renames Convert_Exact_Float;

   function Convert_Exact_Long_Float is new
     Convert_Exact_Result
       (Long_Float,
        Long_Float_Results.Result,
        "Long_Float",
        Long_Float_Results.Success,
        Long_Float_Results.Failure,
        Convert_To_Long_Float);
   function To_Long_Float (Source : Big_Reals.Valid_Big_Real) return Long_Float_Results.Result
   renames Convert_Exact_Long_Float;

   function Convert_Exact_Long_Long_Float is new
     Convert_Exact_Result
       (Long_Long_Float,
        Long_Long_Float_Results.Result,
        "Long_Long_Float",
        Long_Long_Float_Results.Success,
        Long_Long_Float_Results.Failure,
        Convert_To_Long_Long_Float);
   function To_Long_Long_Float (Source : Big_Reals.Valid_Big_Real) return Long_Long_Float_Results.Result
   renames Convert_Exact_Long_Long_Float;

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

      package Fixed_Conversions is new Big_Reals.Fixed_Conversions (Fixed_Type);
      package Wide_Float_Conversions is new Big_Reals.Float_Conversions (Long_Long_Float);

      --  Outcome of Convert_Exact.
      type Fixed_Conversion_Status is (Converted, Invalid_Format);

      --  Exact Big_Real value of Num, for every kind Vaton can return.
      procedure Convert_Exact (Num : Vaton.Number; Value : out Big_Reals.Big_Real; Status : out Fixed_Conversion_Status)
      is
      begin
         Status := Converted;
         Value := Big_Reals.To_Big_Real (Big_Integers.To_Big_Integer (0));
         case Num.Kind is
            when Vaton.NaN               =>
               Status := Invalid_Format;

            when Vaton.Integer           =>
               Value := Big_Reals.To_Big_Real (Big_Integers.To_Big_Integer (Num.Integer));

            when Vaton.Long_Integer      =>
               Value := Big_Reals.To_Big_Real (Big_Long_Conversions.To_Big_Integer (Num.Long_Integer));

            when Vaton.Long_Long_Integer =>
               Value := Big_Reals.To_Big_Real (Big_Long_Long_Conversions.To_Big_Integer (Num.Long_Long_Integer));

            when Vaton.Big_Integer       =>
               Value := Big_Reals.To_Big_Real (Num.Big_Integer);

            when Vaton.Float             =>
               Value := Wide_Float_Conversions.To_Big_Real (Long_Long_Float (Num.Float));

            when Vaton.Long_Float        =>
               Value := Wide_Float_Conversions.To_Big_Real (Long_Long_Float (Num.Long_Float));

            when Vaton.Long_Long_Float   =>
               Value := Wide_Float_Conversions.To_Big_Real (Num.Long_Long_Float);

            when Vaton.Big_Real          =>
               Value := Num.Big_Real;
         end case;
      end Convert_Exact;

      function To_Fixed (Source : String_Type) return Fixed_Results.Result is
         Value  : Big_Reals.Big_Real;
         Status : Fixed_Conversion_Status;
      begin
         Convert_Exact (Parse_String (Source), Value, Status);

         if Status = Invalid_Format then
            return
              Fixed_Results.Failure
                (Aclida.Errors.Make_Error
                   (To_String_Type ("Invalid number format: '") & Source & To_String_Type ("'")));
         end if;

         --  Check against the exact bounds (Big_Reals), never through a
         --  rounding Long_Float: a value just above 'Last is a Failure even
         --  when a binary64 bound rounds it onto the bound.
         if not Big_Reals.In_Range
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
