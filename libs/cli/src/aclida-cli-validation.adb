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
      return Single_Results.Failure (Aclida.Errors.Make_Error (Message));
   end Validation_Failure;

   ---------------------------------------------------------------------------
   --  Aggregate Validation Result Implementation
   ---------------------------------------------------------------------------

   function Create_Aggregate (Max_Errors : Positive := Max_Collected_Errors) return Aggregate_Result is
      Result : Aggregate_Result (Max_Errors);
   begin
      Result.Error_Count := 0;
      return Result;
   end Create_Aggregate;

   procedure Add_Error (Result : in out Aggregate_Result; Error : Aclida.Errors.String_Error) is
   begin
      if Result.Error_Count < Result.Max_Errors then
         Result.Error_Count := Result.Error_Count + 1;
         Result.Errors (Result.Error_Count) := Error;
      end if;
   --  Silently ignore if at capacity (could add truncation warning)
   end Add_Error;

   procedure Add_Error (Result : in out Aggregate_Result; Message : String_Type) is
   begin
      Add_Error (Result, Aclida.Errors.Make_Error (Message));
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
            Combined := Combined & Aclida.Errors.Get_Message (Result.Errors (I));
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
      Chain.String_Count := 0;
      return Chain;
   end Create_Chain;

   procedure Add_String_Validator (Chain : in out Validator_Chain; Validator : not null String_Validator_Function) is
   begin
      if Chain.String_Count < Max_Chain_Validators then
         Chain.String_Count := Chain.String_Count + 1;
         Chain.String_Validators (Chain.String_Count) := Validator;
      end if;
   --  Silently ignore if at capacity
   end Add_String_Validator;

   function Validator_Count (Chain : Validator_Chain) return Natural is
   begin
      return Chain.String_Count;
   end Validator_Count;

   function Validate_All (Chain : Validator_Chain; Value : String_Type) return Aggregate_Result is
      Result : Aggregate_Result := Create_Aggregate;
   begin
      for I in 1 .. Chain.String_Count loop
         Add_Result (Result, Chain.String_Validators (I).all (Value));
      end loop;
      return Result;
   end Validate_All;

   function Validate_First_Failure (Chain : Validator_Chain; Value : String_Type) return Validation_Result is
      Single_Result : Validation_Result;
   begin
      for I in 1 .. Chain.String_Count loop
         Single_Result := Chain.String_Validators (I).all (Value);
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
      if Length (Value) > Max then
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
      if Length (Value) < Min then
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

   function To_Lower (C : Character_Type) return Character_Type is
   begin
      if C >= 'A' and then C <= 'Z' then
         return Character_Type'Val (Character_Type'Pos (C) + 32);
      end if;
      return C;
   end To_Lower;

   function Matches_Pattern (Value : String_Type; Pattern : String_Type) return Validation_Result is
      --  Simple pattern matching with '*' (any sequence) and '?' (any char)
      --  Case-insensitive for literal characters
      V_Len : constant Natural := Length (Value);
      P_Len : constant Natural := Length (Pattern);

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
         if Element (Pattern, P_Idx) = '*' then
            --  Try matching zero or more characters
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

         --  Handle '?' wildcard (matches any single character)
         if Element (Pattern, P_Idx) = '?' then
            return Match (V_Idx + 1, P_Idx + 1);
         end if;

         --  Literal character comparison (case-insensitive)
         if To_Lower (Element (Value, V_Idx)) = To_Lower (Element (Pattern, P_Idx)) then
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

   --  Storage for parameterized validator closures
   --  We use a simple approach with package-level storage indexed by
   --  a generation counter for uniqueness

   Max_Parameterized_Validators : constant := 64;
   type Param_Index is range 1 .. Max_Parameterized_Validators;

   --  Max length validators
   type Max_Length_Params is array (Param_Index) of Natural;
   Max_Length_Storage : Max_Length_Params := (others => 0);
   Max_Length_Count   : Natural := 0;

   --  Min length validators
   type Min_Length_Params is array (Param_Index) of Natural;
   Min_Length_Storage : Min_Length_Params := (others => 0);
   Min_Length_Count   : Natural := 0;

   --  Pattern validators
   type Pattern_Params is array (Param_Index) of String_Type;
   Pattern_Storage : Pattern_Params;
   Pattern_Count   : Natural := 0;

   --  Max length validator implementations (one for each possible slot)
   function Max_Length_1 (Value : String_Type) return Validation_Result is
   begin
      return Max_Length (Value, Max_Length_Storage (1));
   end Max_Length_1;

   function Max_Length_2 (Value : String_Type) return Validation_Result is
   begin
      return Max_Length (Value, Max_Length_Storage (2));
   end Max_Length_2;

   function Max_Length_3 (Value : String_Type) return Validation_Result is
   begin
      return Max_Length (Value, Max_Length_Storage (3));
   end Max_Length_3;

   function Max_Length_4 (Value : String_Type) return Validation_Result is
   begin
      return Max_Length (Value, Max_Length_Storage (4));
   end Max_Length_4;

   type Max_Length_Validator_Array is array (1 .. 4) of String_Validator_Function;

   Max_Length_Validators : constant Max_Length_Validator_Array :=
     (1 => Max_Length_1'Access, 2 => Max_Length_2'Access, 3 => Max_Length_3'Access, 4 => Max_Length_4'Access);

   function Make_Max_Length_Validator (Max : Positive) return String_Validator_Function is
   begin
      if Max_Length_Count < 4 then
         Max_Length_Count := Max_Length_Count + 1;
         Max_Length_Storage (Param_Index (Max_Length_Count)) := Max;
         return Max_Length_Validators (Max_Length_Count);
      else
         --  Fallback: return first slot (reuses storage)
         Max_Length_Storage (1) := Max;
         return Max_Length_Validators (1);
      end if;
   end Make_Max_Length_Validator;

   --  Min length validator implementations
   function Min_Length_1 (Value : String_Type) return Validation_Result is
   begin
      return Min_Length (Value, Min_Length_Storage (1));
   end Min_Length_1;

   function Min_Length_2 (Value : String_Type) return Validation_Result is
   begin
      return Min_Length (Value, Min_Length_Storage (2));
   end Min_Length_2;

   function Min_Length_3 (Value : String_Type) return Validation_Result is
   begin
      return Min_Length (Value, Min_Length_Storage (3));
   end Min_Length_3;

   function Min_Length_4 (Value : String_Type) return Validation_Result is
   begin
      return Min_Length (Value, Min_Length_Storage (4));
   end Min_Length_4;

   type Min_Length_Validator_Array is array (1 .. 4) of String_Validator_Function;

   Min_Length_Validators : constant Min_Length_Validator_Array :=
     (1 => Min_Length_1'Access, 2 => Min_Length_2'Access, 3 => Min_Length_3'Access, 4 => Min_Length_4'Access);

   function Make_Min_Length_Validator (Min : Positive) return String_Validator_Function is
   begin
      if Min_Length_Count < 4 then
         Min_Length_Count := Min_Length_Count + 1;
         Min_Length_Storage (Param_Index (Min_Length_Count)) := Min;
         return Min_Length_Validators (Min_Length_Count);
      else
         Min_Length_Storage (1) := Min;
         return Min_Length_Validators (1);
      end if;
   end Make_Min_Length_Validator;

   --  Pattern validator implementations
   function Pattern_1 (Value : String_Type) return Validation_Result is
   begin
      return Matches_Pattern (Value, Pattern_Storage (1));
   end Pattern_1;

   function Pattern_2 (Value : String_Type) return Validation_Result is
   begin
      return Matches_Pattern (Value, Pattern_Storage (2));
   end Pattern_2;

   function Pattern_3 (Value : String_Type) return Validation_Result is
   begin
      return Matches_Pattern (Value, Pattern_Storage (3));
   end Pattern_3;

   function Pattern_4 (Value : String_Type) return Validation_Result is
   begin
      return Matches_Pattern (Value, Pattern_Storage (4));
   end Pattern_4;

   type Pattern_Validator_Array is array (1 .. 4) of String_Validator_Function;

   Pattern_Validators : constant Pattern_Validator_Array :=
     (1 => Pattern_1'Access, 2 => Pattern_2'Access, 3 => Pattern_3'Access, 4 => Pattern_4'Access);

   function Make_Pattern_Validator (Pattern : String_Type) return String_Validator_Function is
   begin
      if Pattern_Count < 4 then
         Pattern_Count := Pattern_Count + 1;
         Pattern_Storage (Param_Index (Pattern_Count)) := Pattern;
         return Pattern_Validators (Pattern_Count);
      else
         Pattern_Storage (1) := Pattern;
         return Pattern_Validators (1);
      end if;
   end Make_Pattern_Validator;

end Aclida.CLI.Validation;
