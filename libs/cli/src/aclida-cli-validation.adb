-------------------------------------------------------------------------------
--  Aclida.CLI.Validation - Comprehensive Validation Framework (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-001)
--    @relation(FUNC-VAL-002)
--    @relation(FUNC-VAL-006)

with Aclida.CLI.Text_Seam;
with Ada.Strings.Fixed;

with Aclida.CLI.I18n.Call_Sites;

package body Aclida.CLI.Validation is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  Decimal image of N without the leading blank of 'Image.
   function Count_Image (N : Positive) return String
   is (Ada.Strings.Fixed.Trim (Positive'Image (N), Ada.Strings.Left));

   ---------------------------------------------------------------------------
   --  Convenience Constructors
   ---------------------------------------------------------------------------

   function Validation_Success return Validation_Result is
   begin
      return Single_Results.Success (True);
   end Validation_Success;

   function Validation_Failure (Message : String_Type) return Validation_Result is
   begin
      return Single_Results.Failure (Aclida.CLI.Text_Seam.Make_Error (Message));
   end Validation_Failure;

   ---------------------------------------------------------------------------
   --  Aggregate Validation Result Implementation
   ---------------------------------------------------------------------------

   function Create_Aggregate (Max_Errors : Error_Capacity := Max_Collected_Errors) return Aggregate_Result is
      Result : Aggregate_Result (Max_Errors);
   begin
      Result.Error_Count := 0;
      Result.Truncated := False;
      return Result;
   end Create_Aggregate;

   procedure Add_Error (Result : in out Aggregate_Result; Error : Aclida.Errors.String_Error) is
   begin
      if Result.Error_Count < Result.Max_Errors then
         Result.Error_Count := Result.Error_Count + 1;
         Result.Errors (Result.Error_Count) := Error;
      else
         --  The dropped error is visible to the caller (llr_9_val.7).
         Result.Truncated := True;
      end if;
   end Add_Error;

   procedure Add_Error (Result : in out Aggregate_Result; Message : String_Type) is
   begin
      Add_Error (Result, Aclida.CLI.Text_Seam.Make_Error (Message));
   end Add_Error;

   procedure Add_Result (Aggregate : in out Aggregate_Result; Single : Validation_Result) is
   begin
      if Single_Results.Is_Failure (Single) then
         Add_Error (Aggregate, Single_Results.Get_Error (Single));
      end if;
   end Add_Result;

   function Is_Valid (Result : Aggregate_Result) return Boolean is
   begin
      return Result.Error_Count = 0;
   end Is_Valid;

   function Has_Errors (Result : Aggregate_Result) return Boolean is
   begin
      return Result.Error_Count > 0;
   end Has_Errors;

   function Error_Count (Result : Aggregate_Result) return Natural is
   begin
      return Result.Error_Count;
   end Error_Count;

   function Is_Truncated (Result : Aggregate_Result) return Boolean is
   begin
      return Result.Truncated;
   end Is_Truncated;

   function Get_Error (Result : Aggregate_Result; Index : Positive) return Aclida.Errors.String_Error is
   begin
      return Result.Errors (Index);
   end Get_Error;

   function Get_All_Errors (Result : Aggregate_Result) return String_Type is
   begin
      if Result.Error_Count = 0 then
         return Empty_String;
      end if;

      declare
         LF_S     : constant String_Type := From_Character (Character_Type'Val (Character'Pos (ASCII.LF)));
         Combined : String_Type := Empty_String;
      begin
         for I in 1 .. Result.Error_Count loop
            if I > 1 then
               Combined := Combined & LF_S;
            end if;
            Combined := Combined & Aclida.CLI.Text_Seam.Error_Text (Result.Errors (I));
         end loop;
         return Combined;
      end;
   end Get_All_Errors;

   function To_Single_Result (Result : Aggregate_Result) return Validation_Result is
   begin
      if Result.Error_Count = 0 then
         return Validation_Success;
      else
         return Single_Results.Failure (Result.Errors (1));
      end if;
   end To_Single_Result;

   ---------------------------------------------------------------------------
   --  Validator Chain Implementation
   ---------------------------------------------------------------------------

   function Create_Chain return Validator_Chain is
      Chain : Validator_Chain;
   begin
      Chain.Count := 0;
      Chain.Truncated := False;
      return Chain;
   end Create_Chain;

   procedure Add_String_Validator (Chain : in out Validator_Chain; Validator : not null String_Validator_Function) is
   begin
      if Chain.Count < Max_Chain_Validators then
         Chain.Count := Chain.Count + 1;
         Chain.Validators (Chain.Count) := (Kind => Function_Kind, Function_Value => Validator, others => <>);
      else
         --  The dropped validator is visible to the caller (llr_9_val.2).
         Chain.Truncated := True;
      end if;
   end Add_String_Validator;

   procedure Add_String_Validator (Chain : in out Validator_Chain; Validator : Parameterized_Validator) is
   begin
      if Chain.Count < Max_Chain_Validators then
         Chain.Count := Chain.Count + 1;
         Chain.Validators (Chain.Count) := Validator;
      else
         Chain.Truncated := True;
      end if;
   end Add_String_Validator;

   function Validator_Count (Chain : Validator_Chain) return Natural is
   begin
      return Chain.Count;
   end Validator_Count;

   function Is_Truncated (Chain : Validator_Chain) return Boolean is
   begin
      return Chain.Truncated;
   end Is_Truncated;

   --  Dispatch a chain entry on its kind.  A parameterized entry reads the
   --  bound it carries, never a package-level slot (llr_9_val.2).
   function Apply (Validator : Parameterized_Validator; Value : String_Type) return Validation_Result is
   begin
      case Validator.Kind is
         when Function_Kind   =>
            if Validator.Function_Value = null then
               return Validation_Success;
            end if;
            return Validator.Function_Value.all (Value);

         when Max_Length_Kind =>
            return Max_Length (Value, Validator.Max);

         when Min_Length_Kind =>
            return Min_Length (Value, Validator.Min);

         when Pattern_Kind    =>
            return Matches_Pattern (Value, Validator.Pattern);
      end case;
   end Apply;

   function Validate_All (Chain : Validator_Chain; Value : String_Type) return Aggregate_Result is
      Result : Aggregate_Result := Create_Aggregate;
   begin
      for I in 1 .. Chain.Count loop
         Add_Result (Result, Apply (Chain.Validators (I), Value));
      end loop;
      return Result;
   end Validate_All;

   function Validate_First_Failure (Chain : Validator_Chain; Value : String_Type) return Validation_Result is
      Single_Result : Validation_Result;
   begin
      for I in 1 .. Chain.Count loop
         Single_Result := Apply (Chain.Validators (I), Value);
         if Single_Results.Is_Failure (Single_Result) then
            return Single_Result;
         end if;
      end loop;
      return Validation_Success;
   end Validate_First_Failure;

   ---------------------------------------------------------------------------
   --  Built-in String Validators
   ---------------------------------------------------------------------------

   function Not_Empty (Value : String_Type) return Validation_Result is
   begin
      if Length (Value) = 0 then
         --  I18N-LOCALIZATION (§4.6.P, ctxt "error", D4 identity).
         return Validation_Failure (I18n_Calls.Tr (To_String_Type ("the value is empty"), "error"));
      end if;
      return Validation_Success;
   end Not_Empty;

   function Not_Blank (Value : String_Type) return Validation_Result is
      Has_Non_Whitespace : Boolean := False;
   begin
      if Length (Value) = 0 then
         return Validation_Failure (I18n_Calls.Tr (To_String_Type ("the value is empty"), "error"));
      end if;

      for I in 1 .. Length (Value) loop
         declare
            C : constant Character_Type := Element (Value, I);
         begin
            --  Whitespace recognised here: SP / HT / LF / CR. Construct the
            --  control characters from their Universal_Integer code points so
            --  the comparison is portable across every anystrings backend
            --  without an ASCII.HT/'Pos round-trip.
            if C /= ' '
              and then C /= Character_Type'Val (9)
              and then C /= Character_Type'Val (10)
              and then C /= Character_Type'Val (13)
            then
               Has_Non_Whitespace := True;
               exit;
            end if;
         end;
      end loop;

      if not Has_Non_Whitespace then
         return Validation_Failure (I18n_Calls.Tr (To_String_Type ("the value contains only whitespace"), "error"));
      end if;

      return Validation_Success;
   end Not_Blank;

   function Max_Length (Value : String_Type; Max : Positive) return Validation_Result is
   begin
      --  Code points: the message says "characters" (KI-046 H, 2026-11-18).
      if Code_Point_Length (Value) > Max then
         --  I18N-LOCALIZATION (§4.6.P, D4 identity): the parameter travels
         --  AS-IS as the decimal count (no leading blank).
         return
           Validation_Failure
             (I18n_Calls.Tr_Template
                (Msgid   => "the value is longer than {0} characters",
                 Ctxt    => "error",
                 Params  => [1 => To_String_Type (Count_Image (Max))],
                 Default => To_String_Type ("the value is longer than " & Count_Image (Max) & " characters")));
      end if;
      return Validation_Success;
   end Max_Length;

   function Min_Length (Value : String_Type; Min : Positive) return Validation_Result is
   begin
      if Code_Point_Length (Value) < Min then
         --  Same AS-IS 'Image parameter rule as Max_Length above.
         return
           Validation_Failure
             (I18n_Calls.Tr_Template
                (Msgid   => "the value is shorter than {0} characters",
                 Ctxt    => "error",
                 Params  => [1 => To_String_Type (Count_Image (Min))],
                 Default => To_String_Type ("the value is shorter than " & Count_Image (Min) & " characters")));
      end if;
      return Validation_Success;
   end Min_Length;

   function Alphanumeric_Only (Value : String_Type) return Validation_Result is
   begin
      for I in 1 .. Length (Value) loop
         declare
            C : constant Character_Type := Element (Value, I);
         begin
            if not ((C >= 'A' and then C <= 'Z')
                    or else (C >= 'a' and then C <= 'z')
                    or else (C >= '0' and then C <= '9'))
            then
               return
                 Validation_Failure
                   (I18n_Calls.Tr
                      (To_String_Type ("the value contains characters that are not letters or digits"), "error"));
            end if;
         end;
      end loop;
      return Validation_Success;
   end Alphanumeric_Only;

   function Letters_Only (Value : String_Type) return Validation_Result is
   begin
      for I in 1 .. Length (Value) loop
         declare
            C : constant Character_Type := Element (Value, I);
         begin
            if not ((C >= 'A' and then C <= 'Z') or else (C >= 'a' and then C <= 'z')) then
               return
                 Validation_Failure
                   (I18n_Calls.Tr (To_String_Type ("the value contains characters that are not letters"), "error"));
            end if;
         end;
      end loop;
      return Validation_Success;
   end Letters_Only;

   function Digits_Only (Value : String_Type) return Validation_Result is
   begin
      for I in 1 .. Length (Value) loop
         declare
            C : constant Character_Type := Element (Value, I);
         begin
            if not (C >= '0' and then C <= '9') then
               return
                 Validation_Failure
                   (I18n_Calls.Tr (To_String_Type ("the value contains characters that are not digits"), "error"));
            end if;
         end;
      end loop;
      return Validation_Success;
   end Digits_Only;

   ---------------------------------------------------------------------------
   --  Pattern Matching Implementation
   ---------------------------------------------------------------------------

   function Matches_Pattern (Value : String_Type; Pattern : String_Type) return Validation_Result is
      --  Simple pattern matching with '*' (any sequence of code points) and
      --  '?' (exactly one code point).  Both operands are decoded once, so
      --  every backend walks code points (KI-046 H, 2026-11-18); literal
      --  characters compare case-insensitively on ASCII letters only.
      Subject : constant Wide_Wide_String := To_Wide_Wide_String (Value);
      Glob    : constant Wide_Wide_String := To_Wide_Wide_String (Pattern);
      V_Len   : constant Natural := Subject'Length;
      P_Len   : constant Natural := Glob'Length;

      function ASCII_Lower (C : Wide_Wide_Character) return Wide_Wide_Character
      is (if C in 'A' .. 'Z' then Wide_Wide_Character'Val (Wide_Wide_Character'Pos (C) + 32) else C);

      function Match (V_Idx : Natural; P_Idx : Natural) return Boolean is
      begin
         --  Base case: both exhausted
         if P_Idx > P_Len and then V_Idx > V_Len then
            return True;
         end if;

         --  Pattern exhausted but value remains
         if P_Idx > P_Len then
            return False;
         end if;

         --  Handle '*' wildcard
         if Glob (Glob'First + P_Idx - 1) = '*' then
            --  Try matching zero or more code points
            for I in V_Idx .. V_Len + 1 loop
               if Match (I, P_Idx + 1) then
                  return True;
               end if;
            end loop;
            return False;
         end if;

         --  Value exhausted but pattern remains (and not '*')
         if V_Idx > V_Len then
            return False;
         end if;

         --  Handle '?' wildcard (matches exactly one code point)
         if Glob (Glob'First + P_Idx - 1) = '?' then
            return Match (V_Idx + 1, P_Idx + 1);
         end if;

         --  Literal code point comparison (case-insensitive on ASCII)
         if ASCII_Lower (Subject (Subject'First + V_Idx - 1)) = ASCII_Lower (Glob (Glob'First + P_Idx - 1)) then
            return Match (V_Idx + 1, P_Idx + 1);
         end if;

         return False;
      end Match;

   begin
      if Match (1, 1) then
         return Validation_Success;
      else
         --  I18N-LOCALIZATION (§4.6.P, D4): the raw pattern travels as the
         --  single parameter (AS-IS, unformatted).
         return
           Validation_Failure
             (I18n_Calls.Tr_Template
                (Msgid   => "the value does not match the pattern '{0}'",
                 Ctxt    => "error",
                 Params  => [1 => Pattern],
                 Default =>
                   To_String_Type ("the value does not match the pattern '") & Pattern & To_String_Type ("'")));
      end if;
   end Matches_Pattern;

   ---------------------------------------------------------------------------
   --  Validator Factory Functions
   ---------------------------------------------------------------------------

   --  Every factory returns a value of Parameterized_Validator that carries
   --  its own parameter.  There is no package-level slot, so no number of
   --  validators can rewrite an earlier one (llr_9_val.2).

   function Make_Max_Length_Validator (Max : Positive) return Parameterized_Validator is
   begin
      return (Kind => Max_Length_Kind, Max => Max, others => <>);
   end Make_Max_Length_Validator;

   function Make_Min_Length_Validator (Min : Positive) return Parameterized_Validator is
   begin
      return (Kind => Min_Length_Kind, Min => Min, others => <>);
   end Make_Min_Length_Validator;

   function Make_Pattern_Validator (Pattern : String_Type) return Parameterized_Validator is
   begin
      return (Kind => Pattern_Kind, Pattern => Pattern, others => <>);
   end Make_Pattern_Validator;

end Aclida.CLI.Validation;
