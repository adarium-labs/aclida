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
with String_Types; use String_Types;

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

   function Validation_Failure (Message : Aclida.UTF_8.UTF_8_String) return Validation_Result is
   begin
      return Single_Results.Failure (Aclida.Errors.Make_Error (Message));
   end Validation_Failure;

   ---------------------------------------------------------------------------
   --  Aggregate Validation Result Implementation
   ---------------------------------------------------------------------------

   --  Error_Count, Is_Truncated, Get_All_Errors and Stored_Message are expression functions of the private part of
   --  the specification (the log is proved in Aclida.CLI.Error_Log).

   function Create_Aggregate (Max_Errors : Error_Capacity := Max_Collected_Errors) return Aggregate_Result
   with SPARK_Mode => On
   is
   begin
      return (Max_Errors => Max_Errors, Entries => Aclida.CLI.Error_Log.Empty);
   end Create_Aggregate;

   function Get_Error (Result : Aggregate_Result; Index : Positive) return Aclida.Errors.String_Error
   with SPARK_Mode => On
   is
   begin
      return Aclida.Errors.Make_Error (Aclida.CLI.Error_Log.Message (Result.Entries, Index));
   end Get_Error;

   --  The statement of Is_Cut_Message is the one of Error_Log (same bound, same marker).
   procedure Lemma_Cut_Message (Text : Aclida.UTF_8.UTF_8_String; Result : Aclida.UTF_8.UTF_8_String)
   with SPARK_Mode => On
   is
   begin
      pragma Assert (TRUNCATION_MARKER = Aclida.CLI.Error_Log.TRUNCATION_MARKER);
      Aclida.CLI.Error_Log.Lemma_Cut_Statement (Text, Result);
   end Lemma_Cut_Message;

   procedure Add_Error (Result : in out Aggregate_Result; Error : Aclida.Errors.String_Error) with SPARK_Mode => On is
   begin
      --  The capacity Max_Errors of the aggregate is at most the capacity of the log.
      pragma Assert (Result.Max_Errors <= Aclida.CLI.Error_Log.MAX_ENTRIES);
      Aclida.CLI.Error_Log.Add_Cut (Result.Entries, Aclida.Errors.Message (Error));
      pragma Assert (Aclida.CLI.Error_Log.Count (Result.Entries) <= Result.Max_Errors);
   end Add_Error;

   procedure Add_Error (Result : in out Aggregate_Result; Message : Aclida.UTF_8.UTF_8_String) with SPARK_Mode => On is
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
      return Error_Count (Result) = 0;
   end Is_Valid;

   function Has_Errors (Result : Aggregate_Result) return Boolean is
   begin
      return Error_Count (Result) > 0;
   end Has_Errors;

   procedure Mark_Truncated (Result : in out Aggregate_Result) with SPARK_Mode => On is
   begin
      Aclida.CLI.Error_Log.Mark_Dropped (Result.Entries);
      pragma Assert (Aclida.CLI.Error_Log.Count (Result.Entries) <= Result.Max_Errors);
   end Mark_Truncated;

   function To_Single_Result (Result : Aggregate_Result) return Validation_Result with SPARK_Mode => On is
   begin
      if Error_Count (Result) = 0 then
         return Validation_Success;
      else
         return Single_Results.Failure (Get_Error (Result, 1));
      end if;
   end To_Single_Result;

   ---------------------------------------------------------------------------
   --  Validator Chain Implementation
   ---------------------------------------------------------------------------

   function Validator_Count (Chain : Validator_Chain) return Natural is
   begin
      return Chain.Count;
   end Validator_Count;

   function Create_Chain return Validator_Chain is
      Chain : Validator_Chain;
   begin
      Chain.Count := 0;
      return Chain;
   end Create_Chain;

   procedure Add_String_Validator (Chain : in out Validator_Chain; Validator : not null String_Validator_Function) is
   begin
      Chain.Count := Chain.Count + 1;
      Chain.Validators (Chain.Count) := (Kind => Function_Kind, Function_Value => Validator, others => <>);
   end Add_String_Validator;

   procedure Add_String_Validator (Chain : in out Validator_Chain; Validator : Parameterized_Validator) is
   begin
      Chain.Count := Chain.Count + 1;
      Chain.Validators (Chain.Count) := Validator;
   end Add_String_Validator;

   function Validate_All (Chain : Validator_Chain; Value : Aclida.UTF_8.UTF_8_String) return Aggregate_Result
   with SPARK_Mode => Off
   is
      Result : Aggregate_Result := Create_Aggregate;
   begin
      for I in 1 .. Chain.Count loop
         declare
            Single : constant Validation_Result := Apply (Chain.Validators (I), Value);
         begin
            --  Collection rule shared by Validate_All and
            --  Root_Command.Bind_Shortcuts (A-U5b-45): add the error while a
            --  place is left, otherwise mark the cut and go on with the next
            --  source.
            if Single_Results.Is_Failure (Single) then
               if Error_Count (Result) < Result.Max_Errors then
                  Add_Error (Result, Single_Results.Get_Error (Single));
               else
                  Mark_Truncated (Result);
               end if;
            end if;
         end;
      end loop;
      return Result;
   end Validate_All;

   function Validate_First_Failure (Chain : Validator_Chain; Value : Aclida.UTF_8.UTF_8_String) return Validation_Result
   with SPARK_Mode => Off
   is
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
   --
   --  Each built-in reads Value through its String_Type view Text, whose
   --  octets are those of Value: the anystrings operations take String_Type.
   ---------------------------------------------------------------------------

   function Not_Empty (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result with SPARK_Mode => Off is
      Text : constant String_Type := To_String_Type (Value);
   begin
      if Length (Text) = 0 then
         --  I18N-LOCALIZATION (§4.6.P, ctxt "error", D4 identity).
         return
           Validation_Failure
             (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (I18n_Calls.Tr ("the value is empty", "error"))));
      end if;
      return Validation_Success;
   end Not_Empty;

   function Not_Blank (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result with SPARK_Mode => Off is
      Text               : constant String_Type := To_String_Type (Value);
      Has_Non_Whitespace : Boolean := False;
   begin
      if Length (Text) = 0 then
         return
           Validation_Failure
             (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (I18n_Calls.Tr ("the value is empty", "error"))));
      end if;

      for I in 1 .. Length (Text) loop
         declare
            C : constant Character_Type := Element (Text, I);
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
         return
           Validation_Failure
             (Aclida.CLI.Text_Seam.Message_Text_Of
                (To_String_Type (I18n_Calls.Tr ("the value contains only whitespace", "error"))));
      end if;

      return Validation_Success;
   end Not_Blank;

   function Max_Length (Value : Aclida.UTF_8.UTF_8_String; Max : Positive) return Validation_Result
   with SPARK_Mode => Off
   is
      Text : constant String_Type := To_String_Type (Value);
   begin
      --  Code points: the message says "characters" (KI-046 H, 2026-11-18).
      if Code_Point_Length (Text) > Max then
         --  I18N-LOCALIZATION (§4.6.P, D4 identity): the parameter travels
         --  AS-IS as the decimal count (no leading blank).
         return
           Validation_Failure
             (Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the value is longer than {0} characters",
                       Ctxt    => "error",
                       Params  =>
                         [1 =>
                            I18n_Calls.To_Param
                              (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Count_Image (Max))))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type ("the value is longer than " & Count_Image (Max) & " characters"))))));
      end if;
      return Validation_Success;
   end Max_Length;

   function Min_Length (Value : Aclida.UTF_8.UTF_8_String; Min : Positive) return Validation_Result
   with SPARK_Mode => Off
   is
      Text : constant String_Type := To_String_Type (Value);
   begin
      if Code_Point_Length (Text) < Min then
         --  Same AS-IS 'Image parameter rule as Max_Length above.
         return
           Validation_Failure
             (Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the value is shorter than {0} characters",
                       Ctxt    => "error",
                       Params  =>
                         [1 =>
                            I18n_Calls.To_Param
                              (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Count_Image (Min))))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type ("the value is shorter than " & Count_Image (Min) & " characters"))))));
      end if;
      return Validation_Success;
   end Min_Length;

   function Alphanumeric_Only (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result with SPARK_Mode => Off is
      Text : constant String_Type := To_String_Type (Value);
   begin
      for I in 1 .. Length (Text) loop
         declare
            C : constant Character_Type := Element (Text, I);
         begin
            if not ((C >= 'A' and then C <= 'Z')
                    or else (C >= 'a' and then C <= 'z')
                    or else (C >= '0' and then C <= '9'))
            then
               return
                 Validation_Failure
                   (Aclida.CLI.Text_Seam.Message_Text_Of
                      (To_String_Type
                         (I18n_Calls.Tr ("the value contains characters that are not letters or digits", "error"))));
            end if;
         end;
      end loop;
      return Validation_Success;
   end Alphanumeric_Only;

   function Letters_Only (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result with SPARK_Mode => Off is
      Text : constant String_Type := To_String_Type (Value);
   begin
      for I in 1 .. Length (Text) loop
         declare
            C : constant Character_Type := Element (Text, I);
         begin
            if not ((C >= 'A' and then C <= 'Z') or else (C >= 'a' and then C <= 'z')) then
               return
                 Validation_Failure
                   (Aclida.CLI.Text_Seam.Message_Text_Of
                      (To_String_Type (I18n_Calls.Tr ("the value contains characters that are not letters", "error"))));
            end if;
         end;
      end loop;
      return Validation_Success;
   end Letters_Only;

   function Digits_Only (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result with SPARK_Mode => Off is
      Text : constant String_Type := To_String_Type (Value);
   begin
      for I in 1 .. Length (Text) loop
         declare
            C : constant Character_Type := Element (Text, I);
         begin
            if not (C >= '0' and then C <= '9') then
               return
                 Validation_Failure
                   (Aclida.CLI.Text_Seam.Message_Text_Of
                      (To_String_Type (I18n_Calls.Tr ("the value contains characters that are not digits", "error"))));
            end if;
         end;
      end loop;
      return Validation_Success;
   end Digits_Only;

   ---------------------------------------------------------------------------
   --  Pattern Matching Implementation
   ---------------------------------------------------------------------------

   function Matches_Pattern
     (Value : Aclida.UTF_8.UTF_8_String; Pattern : Aclida.UTF_8.UTF_8_String) return Validation_Result
   with SPARK_Mode => Off
   is
      --  Simple pattern matching with '*' (any sequence of code points) and
      --  '?' (exactly one code point).  Both operands are decoded once, so
      --  every backend walks code points (KI-046 H, 2026-11-18); literal
      --  characters compare case-insensitively on ASCII letters only.
      Subject : constant Wide_Wide_String := To_Wide_Wide_String (To_String_Type (Value));
      Glob    : constant Wide_Wide_String := To_Wide_Wide_String (To_String_Type (Pattern));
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
             (Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the value does not match the pattern '{0}'",
                       Ctxt    => "error",
                       Params  =>
                         [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Pattern)))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type ("the value does not match the pattern '")
                            & To_String_Type (Pattern)
                            & To_String_Type ("'"))))));
      end if;
   end Matches_Pattern;

   --  Dispatch a chain entry on its kind.  A parameterized entry reads the
   --  bound it carries, never a package-level slot (llr_9_val.2).
   function Apply (Validator : Parameterized_Validator; Value : Aclida.UTF_8.UTF_8_String) return Validation_Result
   with SPARK_Mode => Off
   is
   begin
      case Validator.Kind is
         when Function_Kind   =>
            return Validator.Function_Value.all (Value);

         when Max_Length_Kind =>
            return Max_Length (Value, Validator.Max);

         when Min_Length_Kind =>
            return Min_Length (Value, Validator.Min);

         when Pattern_Kind    =>
            return Matches_Pattern (Value, Aclida.UTF_8_Storage.Value (Validator.Pattern));
      end case;
   end Apply;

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

   function Make_Pattern_Validator (Pattern : Aclida.UTF_8.UTF_8_String) return Parameterized_Validator is
   begin
      return (Kind => Pattern_Kind, Pattern => Aclida.UTF_8_Storage.To_Stored (Pattern), others => <>);
   end Make_Pattern_Validator;

end Aclida.CLI.Validation;
