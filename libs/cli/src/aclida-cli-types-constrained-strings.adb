-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Strings - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-CS-001)
--    @relation(FUNC-CS-002)
--    @relation(FUNC-CS-003)
--    @relation(FUNC-CS-004)
--    @relation(FUNC-CS-005)
--    @relation(FUNC-CS-006)
--    @relation(FUNC-CS-007)
--    @relation(FUNC-CS-008)
--    @relation(FUNC-CS-009)
--    @relation(FUNC-CS-010)
--    @relation(FUNC-CS-011)
--    @relation(FUNC-CS-012)
--    @relation(FUNC-CS-013)

with Ada.Exceptions;
with Ada.Strings.Fixed;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.Types.Numeric_Conversions;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Descriptions;

package body Aclida.CLI.Types.Constrained.Strings
  with SPARK_Mode => Off
is

   --  Facade over the stored values (D-T2, A-T2-1): view conversions to the
   --  stored vector of Aclida.CLI.Stored_String_Vectors.
   package body Value_Vectors is

      function Empty_Vector return Value_Vector
      is (Value_Vector (Aclida.CLI.Stored_String_Vectors.Empty_Vector));

      function Length (Container : Value_Vector) return Ada.Containers.Count_Type
      is (Aclida.CLI.Stored_String_Vectors.Length (Aclida.CLI.Stored_String_Vectors.Vector (Container)));

      function Is_Empty (Container : Value_Vector) return Boolean
      is (Aclida.CLI.Stored_String_Vectors.Is_Empty (Aclida.CLI.Stored_String_Vectors.Vector (Container)));

      function Element (Container : Value_Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
      is (Aclida.CLI.Stored_String_Vectors.Text_At (Aclida.CLI.Stored_String_Vectors.Vector (Container), Index));

      function First_Element (Container : Value_Vector) return Aclida.UTF_8.UTF_8_String
      is (Aclida.CLI.Stored_String_Vectors.First_Text (Aclida.CLI.Stored_String_Vectors.Vector (Container)));

      procedure Append (Container : in out Value_Vector; Item : Aclida.UTF_8.UTF_8_String) is
      begin
         Aclida.CLI.Stored_String_Vectors.Append_Text (Aclida.CLI.Stored_String_Vectors.Vector (Container), Item);
      end Append;

      procedure Clear (Container : in out Value_Vector) is
      begin
         Aclida.CLI.Stored_String_Vectors.Clear (Aclida.CLI.Stored_String_Vectors.Vector (Container));
      end Clear;

   end Value_Vectors;

   function "&" (Left : Value_Vector; Right : Aclida.UTF_8.UTF_8_String) return Value_Vector is
      Result : Value_Vector := Left;
   begin
      Aclida.CLI.Stored_String_Vectors.Append_Text (Aclida.CLI.Stored_String_Vectors.Vector (Result), Right);
      return Result;
   end "&";

   --  I18N-LOCALIZATION (§4.6.Z, ctxt "error", D4): the constraint-
   --  violation and conversion messages below are routed through the seam.
   --  A constraint violation is returned as a Validation_Failure whose
   --  message the run path renders (Track 2 A34); a conversion error is the
   --  failure outcome of Add_Value_From_String (ADR-0041), never an exception.
   --  Identity composes exactly today's bytes (FUNC-I18N-003).
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   LOWER_ALPHA_CHARACTERS   : constant String := "abcdefghijklmnopqrstuvwxyz";
   UPPER_ALPHA_CHARACTERS   : constant String := "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
   DECIMAL_DIGIT_CHARACTERS : constant String := "0123456789";
   LOWER_ALPHA_STRING       : constant String_Type := To_String_Type (LOWER_ALPHA_CHARACTERS);
   UPPER_ALPHA_STRING       : constant String_Type := To_String_Type (UPPER_ALPHA_CHARACTERS);
   ALPHABETIC_STRING        : constant String_Type := LOWER_ALPHA_STRING & UPPER_ALPHA_STRING;

   type Character_Set is array (Character) of Boolean;

   ---------------------------------------------------------------------------
   --  Argument_Access equality (re-export for client visibility)   @relation(FUNC-CS-001)
   ---------------------------------------------------------------------------

   function "=" (Left, Right : Argument_Access) return Boolean is
   begin
      return Aclida.CLI.Arguments.Argument_Access (Left) = Aclida.CLI.Arguments.Argument_Access (Right);
   end "=";

   ---------------------------------------------------------------------------
   --  Internal helper: check if String_Type contains a substring
   ---------------------------------------------------------------------------

   function Has_Substring (Source : String_Type; Sub : String_Type) return Boolean is
      Source_Len : constant Natural := Length (Source);
      Sub_Len    : constant Natural := Length (Sub);
   begin
      if Sub_Len = 0 then
         return True;
      end if;
      if Source_Len < Sub_Len then
         return False;
      end if;
      for I in 1 .. Source_Len - Sub_Len + 1 loop
         declare
            Match : Boolean := True;
         begin
            for J in 1 .. Sub_Len loop
               if Element (Source, I + J - 1) /= Element (Sub, J) then
                  Match := False;
                  exit;
               end if;
            end loop;
            if Match then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Substring;

   --  Decimal image of N without the leading blank of 'Image.
   function Count_Image (N : Natural) return String
   is (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Left));

   --  The decimal text of a bound, as UTF-8 (no leading blank).
   package Bound_Text is new Aclida.CLI.Types.Numeric_Conversions (T => Positive, Image_Of => Positive'Wide_Wide_Image);

   function To_Character_Set (Characters : String) return Character_Set is
      Result : Character_Set := [others => False];
   begin
      for C of Characters loop
         Result (C) := True;
      end loop;

      return Result;
   end To_Character_Set;

   function To_Character_Set (Characters : String_Type) return Character_Set is
      --  One entry per code point on every back end (KI-046 H, 2026-11-18).
      Points : constant Wide_Wide_String := To_Wide_Wide_String (Characters);
      Result : Character_Set := [others => False];
   begin
      for CP of Points loop
         declare
            Pos : constant Natural := Wide_Wide_Character'Pos (CP);
         begin
            if Pos in Character'Pos (Character'First) .. Character'Pos (Character'Last) then
               Result (Character'Val (Pos)) := True;
            end if;
         end;
      end loop;
      return Result;
   end To_Character_Set;

   --  True when Set holds the code point CP.
   function Has_Code_Point (Set : Wide_Wide_String; CP : Wide_Wide_Character) return Boolean is
   begin
      for Member of Set loop
         if Member = CP then
            return True;
         end if;
      end loop;
      return False;
   end Has_Code_Point;

   function Format_Character_Literal (CT : Wide_Wide_Character) return String_Type;
   function Format_Character_Literals_Only (Characters : String_Type) return String_Type;

   function Is_Subset (Candidate : Character_Set; Container : Character_Set) return Boolean is
   begin
      for C in Candidate'Range loop
         if Candidate (C) and then not Container (C) then
            return False;
         end if;
      end loop;

      return True;
   end Is_Subset;

   function Extract_Extra_Characters (Characters : String_Type; Base_Set : Character_Set) return String_Type is
      Seen   : Character_Set := Base_Set;
      Points : constant Wide_Wide_String := To_Wide_Wide_String (Characters);
      Result : String_Type := Empty_String;
   begin
      for CT of Points loop
         declare
            Pos : constant Natural := Wide_Wide_Character'Pos (CT);
         begin
            if Pos in Character'Pos (Character'First) .. Character'Pos (Character'Last) then
               declare
                  C : constant Character := Character'Val (Pos);
               begin
                  if not Seen (C) then
                     Seen (C) := True;
                     Result := Result & From_Wide_Wide_String ([CT]);
                  end if;
               end;
            else
               --  Non-Latin-1 code points cannot be tracked in the Character_Set
               --  bitmap; include them once each (best-effort de-duplication).
               Result := Result & From_Wide_Wide_String ([CT]);
            end if;
         end;
      end loop;

      return Result;
   end Extract_Extra_Characters;

   function Format_Recognized_Character_Set (Characters : String_Type) return String_Type is
      Provided_Set           : constant Character_Set := To_Character_Set (Characters);
      Lower_Alpha_Set        : constant Character_Set := To_Character_Set (LOWER_ALPHA_CHARACTERS);
      Upper_Alpha_Set        : constant Character_Set := To_Character_Set (UPPER_ALPHA_CHARACTERS);
      Alphabetic_Set         : constant Character_Set :=
        To_Character_Set (LOWER_ALPHA_CHARACTERS & UPPER_ALPHA_CHARACTERS);
      Digit_Set              : constant Character_Set := To_Character_Set (DECIMAL_DIGIT_CHARACTERS);
      Lower_Alphanumeric_Set : constant Character_Set :=
        To_Character_Set (LOWER_ALPHA_CHARACTERS & DECIMAL_DIGIT_CHARACTERS);
      Upper_Alphanumeric_Set : constant Character_Set :=
        To_Character_Set (UPPER_ALPHA_CHARACTERS & DECIMAL_DIGIT_CHARACTERS);
      Alphanumeric_Set       : constant Character_Set :=
        To_Character_Set (LOWER_ALPHA_CHARACTERS & UPPER_ALPHA_CHARACTERS & DECIMAL_DIGIT_CHARACTERS);
      Base_Name              : String_Type := Empty_String;
      Base_Set               : Character_Set := [others => False];
      Extra_Characters       : String_Type := Empty_String;
   begin
      if Is_Subset (Alphanumeric_Set, Provided_Set) then
         Base_Name := To_String_Type ("alphanumeric");
         Base_Set := Alphanumeric_Set;
      elsif Is_Subset (Alphabetic_Set, Provided_Set) then
         Base_Name := To_String_Type ("alphabetic");
         Base_Set := Alphabetic_Set;
      elsif Is_Subset (Lower_Alphanumeric_Set, Provided_Set) then
         Base_Name := To_String_Type ("lower-alphanumeric");
         Base_Set := Lower_Alphanumeric_Set;
      elsif Is_Subset (Upper_Alphanumeric_Set, Provided_Set) then
         Base_Name := To_String_Type ("upper-alphanumeric");
         Base_Set := Upper_Alphanumeric_Set;
      elsif Is_Subset (Lower_Alpha_Set, Provided_Set) then
         Base_Name := To_String_Type ("lower-alpha");
         Base_Set := Lower_Alpha_Set;
      elsif Is_Subset (Upper_Alpha_Set, Provided_Set) then
         Base_Name := To_String_Type ("upper-alpha");
         Base_Set := Upper_Alpha_Set;
      elsif Is_Subset (Digit_Set, Provided_Set) then
         Base_Name := To_String_Type ("digits");
         Base_Set := Digit_Set;
      end if;

      if Length (Base_Name) = 0 then
         return Empty_String;
      end if;

      Extra_Characters := Extract_Extra_Characters (Characters, Base_Set);

      if Length (Extra_Characters) = 0 then
         return Base_Name;
      end if;

      return
        Base_Name & To_String_Type (" + [") & Format_Character_Literals_Only (Extra_Characters) & To_String_Type ("]");
   end Format_Recognized_Character_Set;

   function Format_Character_Literal (CT : Wide_Wide_Character) return String_Type is
      HT_CT  : constant Wide_Wide_Character := Wide_Wide_Character'Val (Character'Pos (ASCII.HT));
      LF_CT  : constant Wide_Wide_Character := Wide_Wide_Character'Val (Character'Pos (ASCII.LF));
      CR_CT  : constant Wide_Wide_Character := Wide_Wide_Character'Val (Character'Pos (ASCII.CR));
      NUL_CT : constant Wide_Wide_Character := Wide_Wide_Character'Val (Character'Pos (ASCII.NUL));
      BSL_CT : constant Wide_Wide_Character := Wide_Wide_Character'Val (Character'Pos ('\'));
   begin
      if CT = HT_CT then
         return To_String_Type ("'\t'");
      elsif CT = LF_CT then
         return To_String_Type ("'\n'");
      elsif CT = CR_CT then
         return To_String_Type ("'\r'");
      elsif CT = NUL_CT then
         return To_String_Type ("'\0'");
      elsif CT = BSL_CT then
         return To_String_Type ("'\\'");
      else
         return To_String_Type ("'") & From_Wide_Wide_String ([CT]) & To_String_Type ("'");
      end if;
   end Format_Character_Literal;

   function Format_Character_Literals_Only (Characters : String_Type) return String_Type is
      Points : constant Wide_Wide_String := To_Wide_Wide_String (Characters);
      Result : String_Type := Empty_String;
   begin
      for I in Points'Range loop
         if I > Points'First then
            Result := Result & To_String_Type (", ");
         end if;

         Result := Result & Format_Character_Literal (Points (I));
      end loop;

      return Result;
   end Format_Character_Literals_Only;

   function Format_Value_List (Values : Value_Vector) return String_Type is
      Result : String_Type := Empty_String;
   begin
      for I in 1 .. Natural (Value_Vectors.Length (Values)) loop
         if I > 1 then
            Result := Result & To_String_Type (", ");
         end if;

         Result :=
           Result & To_String_Type ("'") & To_String_Type (Value_Vectors.Element (Values, I)) & To_String_Type ("'");
      end loop;

      return Result;
   end Format_Value_List;

   function Format_Character_List (Characters : String_Type) return String_Type is
      Named_Set : constant String_Type := Format_Recognized_Character_Set (Characters);
   begin
      if Length (Named_Set) > 0 then
         return Named_Set;
      end if;

      return Format_Character_Literals_Only (Characters);
   end Format_Character_List;

   function Alphabetic_Characters (Case_Sensitive : Case_Sensitivity := False) return Aclida.UTF_8.UTF_8_String is
   begin
      case Case_Sensitive is
         when False     =>
            return To_UTF_8 (ALPHABETIC_STRING);

         when Uppercase =>
            return To_UTF_8 (UPPER_ALPHA_STRING);

         when Lowercase =>
            return To_UTF_8 (LOWER_ALPHA_STRING);
      end case;
   end Alphabetic_Characters;

   ---------------------------------------------------------------------------
   --  Internal: Check built-in string constraints
   ---------------------------------------------------------------------------

   function Check_String_Constraints (C : String_Constraint_Set; Value : String_Type) return Validation_Result is
      --  Length bounds count Unicode code points, not storage units: Length
      --  counts bytes on standard (KI-046 H, 2026-11-18).
      Len : constant Natural := Code_Point_Length (Value);
   begin
      --  Require_Non_Empty
      if C.Require_Non_Empty and then Len = 0 then
         return Validation_Failure (To_String_Type (I18n_Calls.Tr ("the value is empty", "error")));
      end if;

      --  Min length
      if C.Min_Length_Bound > 0 and then Len < C.Min_Length_Bound then
         --  The counts travel AS-IS as decimal images without the leading
         --  blank of 'Image.
         return
           Validation_Failure
             (String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the length of the value is {0}, expected at least {1}",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Count_Image (Len)))),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Count_Image (C.Min_Length_Bound))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type
                           ("the length of the value is "
                            & Count_Image (Len)
                            & ", expected at least "
                            & Count_Image (C.Min_Length_Bound))))));
      end if;

      --  Max length
      if C.Max_Length_Bound < Natural'Last and then Len > C.Max_Length_Bound then
         return
           Validation_Failure
             (String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the length of the value is {0}, expected at most {1}",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Count_Image (Len)))),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Count_Image (C.Max_Length_Bound))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type
                           ("the length of the value is "
                            & Count_Image (Len)
                            & ", expected at most "
                            & Count_Image (C.Max_Length_Bound))))));
      end if;

      --  Allowed values
      if C.Has_Allowed_Values then
         declare
            Found : Boolean := False;
         begin
            for I in 1 .. Natural (Value_Vectors.Length (C.Allowed_Values)) loop
               if Value = To_String_Type (Value_Vectors.Element (C.Allowed_Values, I)) then
                  Found := True;
                  exit;
               end if;
            end loop;
            if not Found then
               --  The quoted allowed-values list is framework-composed and
               --  travels as one parameter (4.6.G limitation).
               return
                 Validation_Failure
                   (String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "value '{0}' is not one of the allowed values: {1}",
                          Ctxt    => "error",
                          Params  =>
                            [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Value)),
                             I18n_Calls.To_Param
                               (Aclida.CLI.Text_Seam.Message_Text_Of (Format_Value_List (C.Allowed_Values)))],
                          Default =>
                            Aclida.CLI.Text_Seam.Message_Text_Of
                              (To_String_Type ("value '")
                               & Value
                               & To_String_Type ("' is not one of the allowed values: ")
                               & Format_Value_List (C.Allowed_Values)))));
            end if;
         end;
      end if;

      --  Forbidden values
      if C.Has_Forbidden_Values then
         for I in 1 .. Natural (Value_Vectors.Length (C.Forbidden_Values)) loop
            if Value = To_String_Type (Value_Vectors.Element (C.Forbidden_Values, I)) then
               return
                 Validation_Failure
                   (String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "value '{0}' is one of the forbidden values: {1}",
                          Ctxt    => "error",
                          Params  =>
                            [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Value)),
                             I18n_Calls.To_Param
                               (Aclida.CLI.Text_Seam.Message_Text_Of (Format_Value_List (C.Forbidden_Values)))],
                          Default =>
                            Aclida.CLI.Text_Seam.Message_Text_Of
                              (To_String_Type ("value '")
                               & Value
                               & To_String_Type ("' is one of the forbidden values: ")
                               & Format_Value_List (C.Forbidden_Values)))));
            end if;
         end loop;
      end if;

      --  Allowed characters
      if C.Has_Allowed_Characters then
         declare
            --  Code points on every back end (KI-046 H, 2026-11-18).
            Allowed : constant Wide_Wide_String :=
              To_Wide_Wide_String (To_String_Type (Aclida.UTF_8_Storage.Value (C.Allowed_Characters)));
            Points  : constant Wide_Wide_String := To_Wide_Wide_String (Value);
         begin
            for CT of Points loop
               if not Has_Code_Point (Allowed, CT) then
                  return
                    Validation_Failure
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "the character {0} is not one of the allowed characters: {1}",
                             Ctxt    => "error",
                             Params  =>
                               [I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of (Format_Character_Literal (CT))),
                                I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (Format_Character_List
                                        (To_String_Type (Aclida.UTF_8_Storage.Value (C.Allowed_Characters)))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type ("the character ")
                                  & Format_Character_Literal (CT)
                                  & To_String_Type (" is not one of the allowed characters: ")
                                  & Format_Character_List
                                      (To_String_Type (Aclida.UTF_8_Storage.Value (C.Allowed_Characters)))))));
               end if;
            end loop;
         end;
      end if;

      --  Forbidden characters
      if C.Has_Forbidden_Characters then
         declare
            Forbidden : constant Wide_Wide_String :=
              To_Wide_Wide_String (To_String_Type (Aclida.UTF_8_Storage.Value (C.Forbidden_Characters)));
            Points    : constant Wide_Wide_String := To_Wide_Wide_String (Value);
         begin
            for CT of Points loop
               if Has_Code_Point (Forbidden, CT) then
                  return
                    Validation_Failure
                      (String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "the character {0} is one of the forbidden characters: {1}",
                             Ctxt    => "error",
                             Params  =>
                               [I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of (Format_Character_Literal (CT))),
                                I18n_Calls.To_Param
                                  (Aclida.CLI.Text_Seam.Message_Text_Of
                                     (Format_Character_List
                                        (To_String_Type (Aclida.UTF_8_Storage.Value (C.Forbidden_Characters)))))],
                             Default =>
                               Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type ("the character ")
                                  & Format_Character_Literal (CT)
                                  & To_String_Type (" is one of the forbidden characters: ")
                                  & Format_Character_List
                                      (To_String_Type (Aclida.UTF_8_Storage.Value (C.Forbidden_Characters)))))));
               end if;
            end loop;
         end;
      end if;

      --  Required prefix
      if C.Has_Required_Prefix then
         declare
            Prefix_Len : constant Natural := Length (To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Prefix)));
            OK         : Boolean := Len >= Prefix_Len;
         begin
            if OK then
               for I in 1 .. Prefix_Len loop
                  if Element (Value, I) /= Element (To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Prefix)), I)
                  then
                     OK := False;
                     exit;
                  end if;
               end loop;
            end if;
            if not OK then
               return
                 Validation_Failure
                   (String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "the value does not start with '{0}'",
                          Ctxt    => "error",
                          Params  =>
                            [1 =>
                               I18n_Calls.To_Param
                                 (Aclida.CLI.Text_Seam.Message_Text_Of
                                    (To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Prefix))))],
                          Default =>
                            Aclida.CLI.Text_Seam.Message_Text_Of
                              (To_String_Type ("the value does not start with '")
                               & To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Prefix))
                               & To_String_Type ("'")))));
            end if;
         end;
      end if;

      --  Required suffix
      if C.Has_Required_Suffix then
         declare
            Suffix_Len : constant Natural := Length (To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Suffix)));
            OK         : Boolean := Len >= Suffix_Len;
         begin
            if OK then
               for I in 1 .. Suffix_Len loop
                  if Element (Value, Len - Suffix_Len + I)
                    /= Element (To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Suffix)), I)
                  then
                     OK := False;
                     exit;
                  end if;
               end loop;
            end if;
            if not OK then
               return
                 Validation_Failure
                   (String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "the value does not end with '{0}'",
                          Ctxt    => "error",
                          Params  =>
                            [1 =>
                               I18n_Calls.To_Param
                                 (Aclida.CLI.Text_Seam.Message_Text_Of
                                    (To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Suffix))))],
                          Default =>
                            Aclida.CLI.Text_Seam.Message_Text_Of
                              (To_String_Type ("the value does not end with '")
                               & To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Suffix))
                               & To_String_Type ("'")))));
            end if;
         end;
      end if;

      --  Required substring
      if C.Has_Required_Substring then
         if not Has_Substring (Value, To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Substring))) then
            return
              Validation_Failure
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the value does not contain '{0}'",
                       Ctxt    => "error",
                       Params  =>
                         [1 =>
                            I18n_Calls.To_Param
                              (Aclida.CLI.Text_Seam.Message_Text_Of
                                 (To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Substring))))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type ("the value does not contain '")
                            & To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Substring))
                            & To_String_Type ("'")))));
         end if;
      end if;

      return Validation_Success;
   end Check_String_Constraints;

   ---------------------------------------------------------------------------
   --  Internal: Apply all validators on a String_Type value
   ---------------------------------------------------------------------------

   --  Validator store (ADR-0042 layer 8).  Off: the formal vector of access
   --  values is not in SPARK; the store is declared in the Validator_Store
   --  package of the specification.  A list is copied, changed and copied back.

   function Empty_Validators return Validator_List with SPARK_Mode => Off is
   begin
      return Validator_List (Validator_Store.Vectors.Empty_Vector);
   end Empty_Validators;

   function Count_Of_Validators (List : Validator_List) return Natural with SPARK_Mode => Off is
   begin
      return Natural (Validator_Store.Vectors.Length (Validator_Store.Vectors.Vector (List)));
   end Count_Of_Validators;

   procedure Append_Validator (List : in out Validator_List; Validator : Validator_Function) with SPARK_Mode => Off is
      Vec : Validator_Store.Vectors.Vector := Validator_Store.Vectors.Vector (List);
   begin
      Validator_Store.Vectors.Append (Vec, Validator);
      List := Validator_List (Vec);
   end Append_Validator;

   --  The outcome of a user validator that raised (ADR-0042 § 3).
   function Raised_By (Error : Ada.Exceptions.Exception_Occurrence) return Aclida.CLI.Callback_Outcome.Outcome
   is (Aclida.CLI.Callback_Outcome.Raised_Outcome
         (String_Types.To_String_Type (Ada.Exceptions.Exception_Name (Error)),
          String_Types.To_String_Type (Ada.Exceptions.Exception_Message (Error))));

   --  Runs the type-level validator, then the instance validators, in order,
   --  and stops at the first failure or raise.  A raise is caught here and is
   --  reported as Outcome, with a failure Result so that the value is never
   --  read as valid.
   procedure Apply_Validators_String
     (Type_Validator : Type_Validator_Access;
      Validators     : Validator_List;
      Value          : String_Type;
      Result         : out Validation_Result;
      Outcome        : out Aclida.CLI.Callback_Outcome.Outcome)
   with SPARK_Mode => Off
   is
      Vec : constant Validator_Store.Vectors.Vector := Validator_Store.Vectors.Vector (Validators);
   begin
      Result := Validation_Success;
      Outcome := Aclida.CLI.Callback_Outcome.Success;

      if Type_Validator /= null then
         begin
            Result := Type_Validator (To_UTF_8 (Value));
         exception
            when Error : others =>
               Outcome := Raised_By (Error);
               Result := Validation_Failure (Outcome.Exception_Message);
               return;
         end;

         if Validation_Results.Is_Failure (Result) then
            return;
         end if;
      end if;

      for I in 1 .. Natural (Validator_Store.Vectors.Length (Vec)) loop
         declare
            Validator : constant Validator_Function := Validator_Store.Vectors.Element (Vec, I);
         begin
            Result := Validator (To_UTF_8 (Value));
         exception
            when Error : others =>
               Outcome := Raised_By (Error);
               Result := Validation_Failure (Outcome.Exception_Message);
               return;
         end;

         if Validation_Results.Is_Failure (Result) then
            return;
         end if;
      end loop;
   end Apply_Validators_String;

   --  Checks every value of an argument (built-in constraints, then the
   --  validators).  Returns the first failure, or the first raise as Outcome.
   procedure Check_Values
     (Constraints    : String_Constraint_Set;
      Values         : Value_Vector;
      Type_Validator : Type_Validator_Access;
      Validators     : Validator_List;
      Result         : out Validation_Result;
      Outcome        : out Aclida.CLI.Callback_Outcome.Outcome)
   with SPARK_Mode => Off
   is
   begin
      Result := Validation_Success;
      Outcome := Aclida.CLI.Callback_Outcome.Success;

      for I in 1 .. Natural (Value_Vectors.Length (Values)) loop
         declare
            Value : constant String_Type := To_String_Type (Value_Vectors.Element (Values, I));
         begin
            Result := Check_String_Constraints (Constraints, Value);
            if Validation_Results.Is_Failure (Result) then
               return;
            end if;

            Apply_Validators_String (Type_Validator, Validators, Value, Result, Outcome);
            if not Aclida.CLI.Callback_Outcome.Is_Ok (Outcome) or else Validation_Results.Is_Failure (Result) then
               return;
            end if;
         end;
      end loop;
   end Check_Values;

   ---------------------------------------------------------------------------
   --  Internal: Build constraint description string
   ---------------------------------------------------------------------------

   --  The declared Allow_Values list, as completion candidates
   --  (FUNC-SHELL-019).
   function Completion_Values_Of (C : String_Constraint_Set) return Aclida.Containers.String_Vectors.Vector is
   begin
      if not C.Has_Allowed_Values then
         return Aclida.Containers.String_Vectors.Empty_Vector (0);
      end if;
      declare
         Count  : constant Natural := Natural (Value_Vectors.Length (C.Allowed_Values));
         Result : Aclida.Containers.String_Vectors.Vector :=
           Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Count));
      begin
         for I in 1 .. Count loop
            pragma
              Loop_Invariant (Aclida.Containers.String_Vectors.Length (Result) = Ada.Containers.Count_Type (I - 1));
            Aclida.Containers.String_Vectors.Append (Result, Value_Vectors.Element (C.Allowed_Values, I));
         end loop;
         return Result;
      end;
   end Completion_Values_Of;

   function Build_Constraint_Description (C : String_Constraint_Set) return String_Type is
      Desc : String_Type := Empty_String;

      --  Natural'Image without its leading blank.
      function Image (N : Natural) return String_Type is
         S : constant String := Natural'Image (N);
      begin
         return To_String_Type (S (S'First + 1 .. S'Last));
      end Image;

      procedure Append (S : String_Type) is
      begin
         if Length (Desc) > 0 then
            Desc := Desc & To_String_Type ("; ");
         end if;
         Desc := Desc & S;
      end Append;

   begin
      if C.Require_Non_Empty then
         Append (To_String_Type ("non-empty"));
      end if;
      if C.Min_Length_Bound > 0 or else C.Max_Length_Bound < Natural'Last then
         if C.Min_Length_Bound > 0 and then C.Max_Length_Bound < Natural'Last then
            Append
              (To_String_Type ("length ")
               & Image (C.Min_Length_Bound)
               & To_String_Type (" .. ")
               & Image (C.Max_Length_Bound));
         elsif C.Min_Length_Bound > 0 then
            Append (To_String_Type ("length >= ") & Image (C.Min_Length_Bound));
         else
            Append (To_String_Type ("length <= ") & Image (C.Max_Length_Bound));
         end if;
      end if;
      --  The help prints "Allowed: " before this text: the list carries no
      --  label of its own (FUNC-HELP-017).
      if C.Has_Allowed_Values then
         Append (Format_Value_List (C.Allowed_Values));
      end if;
      if C.Has_Forbidden_Values then
         Append (To_String_Type ("forbidden values: ") & Format_Value_List (C.Forbidden_Values));
      end if;
      if C.Has_Allowed_Characters then
         Append
           (To_String_Type ("allowed characters: ")
            & Format_Character_List (To_String_Type (Aclida.UTF_8_Storage.Value (C.Allowed_Characters))));
      end if;
      if C.Has_Forbidden_Characters then
         Append
           (To_String_Type ("forbidden characters: ")
            & Format_Character_List (To_String_Type (Aclida.UTF_8_Storage.Value (C.Forbidden_Characters))));
      end if;
      if C.Has_Required_Prefix then
         Append
           (To_String_Type ("starts with '")
            & To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Prefix))
            & To_String_Type ("'"));
      end if;
      if C.Has_Required_Suffix then
         Append
           (To_String_Type ("ends with '")
            & To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Suffix))
            & To_String_Type ("'"));
      end if;
      if C.Has_Required_Substring then
         Append
           (To_String_Type ("contains '")
            & To_String_Type (Aclida.UTF_8_Storage.Value (C.Required_Substring))
            & To_String_Type ("'"));
      end if;
      return Desc;
   end Build_Constraint_Description;

   ---------------------------------------------------------------------------
   --  Internal: Helper to get typed values or defaults for an argument
   ---------------------------------------------------------------------------

   function Get_Effective_Values_Arg (Arg : String_Argument'Class; Defaults_Apply : Boolean) return Value_Vector is
   begin
      if Value_Vectors.Length (Arg.Typed_Values) > 0 or else not Defaults_Apply then
         return Arg.Typed_Values;
      else
         return Arg.Default_Values;
      end if;
   end Get_Effective_Values_Arg;

   function Get_Effective_Values_Opt (Arg : String_Option'Class; Defaults_Apply : Boolean) return Value_Vector is
   begin
      if Value_Vectors.Length (Arg.Typed_Values) > 0 or else not Defaults_Apply then
         return Arg.Typed_Values;
      else
         return Arg.Default_Values;
      end if;
   end Get_Effective_Values_Opt;

   ---------------------------------------------------------------------------
   --  Constructor: Argument (no default)                             @relation(FUNC-CS-003)
   ---------------------------------------------------------------------------

   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False) return Argument_Access
   is
      Result : constant String_Argument_Access := new String_Argument;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, Deprecation_Message);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, Env_Name);
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      return Argument_Access (Result);
   end Create_Argument;

   ---------------------------------------------------------------------------
   --  Constructor: Argument with single default                      @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : Aclida.UTF_8.UTF_8_String) return Argument_Access
   is
      Result : constant String_Argument_Access := new String_Argument;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, Deprecation_Message);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, Env_Name);
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Value_Vectors.Append (Result.Default_Values, Default);
      return Argument_Access (Result);
   end Create_Argument;

   ---------------------------------------------------------------------------
   --  Constructor: Argument with default collection                  @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access
   is
      Result : constant String_Argument_Access := new String_Argument;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, Deprecation_Message);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, Env_Name);
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Result.Default_Values := Defaults;
      return Argument_Access (Result);
   end Create_Argument;

   ---------------------------------------------------------------------------
   --  Constructor: Option (no default)                               @relation(FUNC-CS-003)
   ---------------------------------------------------------------------------

   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default_Hint        : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   is
      Result : constant String_Option_Access := new String_Option;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Long_Name);
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Aclida.CLI.Arity.Arity (Arity_In));
      Aclida.CLI.Arguments.Set_Delimiters
        (Result.all, Aclida.CLI.Arguments.Delimiter_String (Delimiters));  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Word_Capture (Result.all, Word_Capture);  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, Deprecation_Message);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Inheritable (Argument_Access (Result), Inheritable);
      Aclida.CLI.Arguments.Set_Occurrences (Result.all, Occurrences);  --  @relation(FUNC-PARSE-025)
      Aclida.CLI.Arguments.Set_Required (Result.all, Required);  --  @relation(FUNC-PARSE-026)
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, Env_Name);
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Aclida.CLI.Arguments.Set_Default_Hint
        (Result.all, Aclida.CLI.Arguments.Hint_String (Default_Hint));  --  @relation(FUNC-HELP-020)
      return Argument_Access (Result);
   end Create_Option;

   ---------------------------------------------------------------------------
   --  Constructor: Option with single default                        @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : Aclida.UTF_8.UTF_8_String) return Argument_Access
   is
      Result : constant String_Option_Access := new String_Option;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Long_Name);
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Aclida.CLI.Arity.Arity (Arity_In));
      Aclida.CLI.Arguments.Set_Delimiters
        (Result.all, Aclida.CLI.Arguments.Delimiter_String (Delimiters));  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Word_Capture (Result.all, Word_Capture);  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, Deprecation_Message);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Inheritable (Argument_Access (Result), Inheritable);
      Aclida.CLI.Arguments.Set_Occurrences (Result.all, Occurrences);  --  @relation(FUNC-PARSE-025)
      Aclida.CLI.Arguments.Set_Required (Result.all, Required);  --  @relation(FUNC-PARSE-026)
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, Env_Name);
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Value_Vectors.Append (Result.Default_Values, Default);
      return Argument_Access (Result);
   end Create_Option;

   ---------------------------------------------------------------------------
   --  Constructor: Option with default collection                    @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access
   is
      Result : constant String_Option_Access := new String_Option;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Long_Name);
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Aclida.CLI.Arity.Arity (Arity_In));
      Aclida.CLI.Arguments.Set_Delimiters
        (Result.all, Aclida.CLI.Arguments.Delimiter_String (Delimiters));  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Word_Capture (Result.all, Word_Capture);  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, Deprecation_Message);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Inheritable (Argument_Access (Result), Inheritable);
      Aclida.CLI.Arguments.Set_Occurrences (Result.all, Occurrences);  --  @relation(FUNC-PARSE-025)
      Aclida.CLI.Arguments.Set_Required (Result.all, Required);  --  @relation(FUNC-PARSE-026)
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, Env_Name);
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Result.Default_Values := Defaults;
      return Argument_Access (Result);
   end Create_Option;

   ---------------------------------------------------------------------------
   --  Typed Value Accessors                                          @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   function Has_Value (Arg : Argument_Access) return Boolean is
   begin
      if Arg.all in String_Argument'Class then
         declare
            A : String_Argument'Class renames String_Argument'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (A.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (A.Default_Values) > 0);
         end;
      elsif Arg.all in String_Option'Class then
         declare
            O : String_Option'Class renames String_Option'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (O.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (O.Default_Values) > 0);
         end;
      elsif Arg.all in String_Environment_Variable'Class then
         declare
            V : String_Environment_Variable'Class renames String_Environment_Variable'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (V.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (V.Default_Values) > 0);
         end;
      else
         return False;
      end if;
   end Has_Value;

   function Value_Count (Arg : Argument_Access) return Natural is
   begin
      if Arg.all in String_Argument'Class then
         declare
            A : String_Argument'Class renames String_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (A.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (A.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (A.Default_Values))
                  else 0);
            end if;
         end;
      elsif Arg.all in String_Option'Class then
         declare
            O : String_Option'Class renames String_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (O.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (O.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (O.Default_Values))
                  else 0);
            end if;
         end;
      elsif Arg.all in String_Environment_Variable'Class then
         declare
            V : String_Environment_Variable'Class renames String_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (V.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (V.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (V.Default_Values))
                  else 0);
            end if;
         end;
      else
         return 0;
      end if;
   end Value_Count;

   function Get_Value (Arg : Argument_Access) return Aclida.UTF_8.UTF_8_String is
      function First_Text (Values : Value_Vector) return Aclida.UTF_8.UTF_8_String
      is (Aclida.CLI.Stored_String_Vectors.First_Text (Aclida.CLI.Stored_String_Vectors.Vector (Values)));
   begin
      if Arg.all in String_Argument'Class then
         declare
            A : String_Argument'Class renames String_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (A.Typed_Values) > 0 then
               return First_Text (A.Typed_Values);
            else
               return
                 First_Text
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg) then A.Default_Values else A.Typed_Values);
            end if;
         end;
      elsif Arg.all in String_Option'Class then
         declare
            O : String_Option'Class renames String_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (O.Typed_Values) > 0 then
               return First_Text (O.Typed_Values);
            else
               return
                 First_Text
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg) then O.Default_Values else O.Typed_Values);
            end if;
         end;
      elsif Arg.all in String_Environment_Variable'Class then
         declare
            V : String_Environment_Variable'Class renames String_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (V.Typed_Values) > 0 then
               return First_Text (V.Typed_Values);
            else
               return
                 First_Text
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg) then V.Default_Values else V.Typed_Values);
            end if;
         end;
      else
         --  EXCLUSION (I18N-LOCALIZATION): internal misuse guard
         --  (wrong argument class — programming error, never user-visible).
         raise Constraint_Error with "Not a string argument";
      end if;
   end Get_Value;

   function Get_Values (Arg : Argument_Access) return Value_Vector is
   begin
      if Arg.all in String_Argument'Class then
         return
           Get_Effective_Values_Arg (String_Argument'Class (Arg.all), Aclida.CLI.Arguments.Uses_Declared_Default (Arg));
      elsif Arg.all in String_Option'Class then
         return
           Get_Effective_Values_Opt (String_Option'Class (Arg.all), Aclida.CLI.Arguments.Uses_Declared_Default (Arg));
      elsif Arg.all in String_Environment_Variable'Class then
         declare
            V : String_Environment_Variable'Class renames String_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (V.Typed_Values) > 0 then
               return V.Typed_Values;
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then V.Default_Values
                  else Value_Vectors.Empty_Vector);
            end if;
         end;
      else
         return Value_Vectors.Empty_Vector;
      end if;
   end Get_Values;

   function Get_Value_At (Arg : Argument_Access; Index : Positive) return Aclida.UTF_8.UTF_8_String is
      Values : constant Value_Vector := Get_Values (Arg);
      function Text_At (Container : Value_Vector; Position : Positive) return Aclida.UTF_8.UTF_8_String
      is (Aclida.CLI.Stored_String_Vectors.Text_At (Aclida.CLI.Stored_String_Vectors.Vector (Container), Position));
   begin
      return Text_At (Values, Index);
   end Get_Value_At;

   function Get_Raw_Value (Arg : Argument_Access) return String is
      Values : constant Value_Vector := Get_Values (Arg);
   begin
      return Aclida.CLI.Stored_String_Vectors.Raw_At (Aclida.CLI.Stored_String_Vectors.Vector (Values), 1);
   end Get_Raw_Value;

   function Get_Raw_Values (Arg : Argument_Access) return Aclida.CLI.Native_Vectors.Vector is
      Result : Aclida.CLI.Native_Vectors.Vector := Aclida.CLI.Native_Vectors.Empty_Vector;
   begin
      for I in 1 .. Value_Count (Arg) loop
         pragma Loop_Invariant (Aclida.CLI.Native_Vectors.Length (Result) = Ada.Containers.Count_Type (I - 1));
         pragma
           Loop_Invariant
             (for all J in 1 .. I - 1 => Aclida.CLI.Native_Vectors.Element (Result, J) = Get_Raw_Value_At (Arg, J));
         Aclida.CLI.Native_Vectors.Append (Result, Get_Raw_Value_At (Arg, I));
      end loop;
      return Result;
   end Get_Raw_Values;

   function Get_Raw_Value_At (Arg : Argument_Access; Index : Positive) return String is
      Values : constant Value_Vector := Get_Values (Arg);
   begin
      return Aclida.CLI.Stored_String_Vectors.Raw_At (Aclida.CLI.Stored_String_Vectors.Vector (Values), Index);
   end Get_Raw_Value_At;

   ---------------------------------------------------------------------------
   --  Internal helpers for constraint modification                   @relation(FUNC-CS-005)
   ---------------------------------------------------------------------------

   procedure Modify_Arg_Constraints
     (Arg : Argument_Access; Modify : not null access procedure (C : in out String_Constraint_Set)) is
   begin
      if Arg.all in String_Argument'Class then
         Modify (String_Argument'Class (Arg.all).Constraints);
      elsif Arg.all in String_Option'Class then
         Modify (String_Option'Class (Arg.all).Constraints);
      end if;
   end Modify_Arg_Constraints;

   ---------------------------------------------------------------------------
   --  Built-In String Validation Operations                          @relation(FUNC-CS-005)
   ---------------------------------------------------------------------------

   procedure Length_At_Least (Arg : Argument_Access; Min : Positive) is
      procedure Set_Min (C : in out String_Constraint_Set) is
      begin
         C.Min_Length_Bound := Min;
      end Set_Min;
   begin
      Modify_Arg_Constraints (Arg, Set_Min'Access);
   end Length_At_Least;

   procedure Length_At_Most (Arg : Argument_Access; Max : Positive) is
      procedure Set_Max (C : in out String_Constraint_Set) is
      begin
         C.Max_Length_Bound := Max;
      end Set_Max;
   begin
      Modify_Arg_Constraints (Arg, Set_Max'Access);
   end Length_At_Most;

   procedure Length_In_Range (Arg : Argument_Access; Min : Positive; Max : Positive) is
      procedure Set_Range (C : in out String_Constraint_Set) is
      begin
         C.Min_Length_Bound := Min;
         C.Max_Length_Bound := Max;
      end Set_Range;
   begin
      Modify_Arg_Constraints (Arg, Set_Range'Access);
   end Length_In_Range;

   procedure Require_Non_Empty (Arg : Argument_Access) is
      procedure Set_Non_Empty (C : in out String_Constraint_Set) is
      begin
         C.Require_Non_Empty := True;
      end Set_Non_Empty;
   begin
      Modify_Arg_Constraints (Arg, Set_Non_Empty'Access);
   end Require_Non_Empty;

   procedure Allow_Values (Arg : Argument_Access; Allowed : Value_Vector) is
      procedure Set_Allowed (C : in out String_Constraint_Set) is
      begin
         C.Allowed_Values := Allowed;
         C.Has_Allowed_Values := True;
      end Set_Allowed;
   begin
      Modify_Arg_Constraints (Arg, Set_Allowed'Access);
   end Allow_Values;

   procedure Forbid_Values (Arg : Argument_Access; Forbidden : Value_Vector) is
      procedure Set_Forbidden (C : in out String_Constraint_Set) is
      begin
         C.Forbidden_Values := Forbidden;
         C.Has_Forbidden_Values := True;
      end Set_Forbidden;
   begin
      Modify_Arg_Constraints (Arg, Set_Forbidden'Access);
   end Forbid_Values;

   procedure Allow_Only_Characters (Arg : Argument_Access; Allowed_Characters : Aclida.UTF_8.UTF_8_String) is
      procedure Set_Allowed_Chars (C : in out String_Constraint_Set) is
      begin
         C.Allowed_Characters := Aclida.UTF_8_Storage.To_Stored (Allowed_Characters);
         C.Has_Allowed_Characters := True;
      end Set_Allowed_Chars;
   begin
      Modify_Arg_Constraints (Arg, Set_Allowed_Chars'Access);
   end Allow_Only_Characters;

   procedure Forbid_Characters (Arg : Argument_Access; Forbidden_Characters : Aclida.UTF_8.UTF_8_String) is
      procedure Set_Forbidden_Chars (C : in out String_Constraint_Set) is
      begin
         C.Forbidden_Characters := Aclida.UTF_8_Storage.To_Stored (Forbidden_Characters);
         C.Has_Forbidden_Characters := True;
      end Set_Forbidden_Chars;
   begin
      Modify_Arg_Constraints (Arg, Set_Forbidden_Chars'Access);
   end Forbid_Characters;

   procedure Require_Prefix (Arg : Argument_Access; Prefix : Aclida.UTF_8.UTF_8_String) is
      procedure Set_Prefix (C : in out String_Constraint_Set) is
      begin
         C.Required_Prefix := Aclida.UTF_8_Storage.To_Stored (Prefix);
         C.Has_Required_Prefix := True;
      end Set_Prefix;
   begin
      Modify_Arg_Constraints (Arg, Set_Prefix'Access);
   end Require_Prefix;

   procedure Require_Suffix (Arg : Argument_Access; Suffix : Aclida.UTF_8.UTF_8_String) is
      procedure Set_Suffix (C : in out String_Constraint_Set) is
      begin
         C.Required_Suffix := Aclida.UTF_8_Storage.To_Stored (Suffix);
         C.Has_Required_Suffix := True;
      end Set_Suffix;
   begin
      Modify_Arg_Constraints (Arg, Set_Suffix'Access);
   end Require_Suffix;

   procedure Require_Substring (Arg : Argument_Access; Substring : Aclida.UTF_8.UTF_8_String) is
      procedure Set_Substring (C : in out String_Constraint_Set) is
      begin
         C.Required_Substring := Aclida.UTF_8_Storage.To_Stored (Substring);
         C.Has_Required_Substring := True;
      end Set_Substring;
   begin
      Modify_Arg_Constraints (Arg, Set_Substring'Access);
   end Require_Substring;

   ---------------------------------------------------------------------------
   --  Validator Registration                                         @relation(FUNC-CS-007)
   ---------------------------------------------------------------------------

   procedure Add_Validator (Arg : Argument_Access; Validator : not null Validator_Function) is
   begin
      if Arg.all in String_Argument'Class then
         Append_Validator (String_Argument'Class (Arg.all).Validators, Validator);
      elsif Arg.all in String_Option'Class then
         Append_Validator (String_Option'Class (Arg.all).Validators, Validator);
      elsif Arg.all in String_Environment_Variable'Class then
         Append_Validator (String_Environment_Variable'Class (Arg.all).Validators, Validator);
      end if;
   end Add_Validator;

   procedure Set_Type_Validator (Arg : Argument_Access; Validator : Type_Validator_Access) is
   begin
      if Arg.all in String_Argument'Class then
         String_Argument'Class (Arg.all).Type_Validator := Validator;
      elsif Arg.all in String_Option'Class then
         String_Option'Class (Arg.all).Type_Validator := Validator;
      end if;
   end Set_Type_Validator;

   ---------------------------------------------------------------------------
   --  Typed Accessors for Constraint System                          @relation(FUNC-CS-010)
   ---------------------------------------------------------------------------

   function Has_Typed_Value (Arg : Argument_Access) return Boolean is
   begin
      return Has_Value (Arg);
   end Has_Typed_Value;

   function Get_Typed_Value (Arg : Argument_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      if Arg.all in String_Argument'Class then
         declare
            A : String_Argument'Class renames String_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (A.Typed_Values) > 0 then
               return Value_Vectors.First_Element (A.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg) then A.Default_Values else A.Typed_Values);
            end if;
         end;
      elsif Arg.all in String_Option'Class then
         declare
            O : String_Option'Class renames String_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (O.Typed_Values) > 0 then
               return Value_Vectors.First_Element (O.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg) then O.Default_Values else O.Typed_Values);
            end if;
         end;
      elsif Arg.all in String_Environment_Variable'Class then
         declare
            V : String_Environment_Variable'Class renames String_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (V.Typed_Values) > 0 then
               return Value_Vectors.First_Element (V.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg) then V.Default_Values else V.Typed_Values);
            end if;
         end;
      else
         --  EXCLUSION (I18N-LOCALIZATION): internal misuse guard
         --  (wrong argument class — programming error, never user-visible).
         raise Constraint_Error with "Not a string argument";
      end if;
   end Get_Typed_Value;

   ---------------------------------------------------------------------------
   --  String_Argument Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access String_Argument) return Boolean is
   begin
      return Value_Vectors.Length (Arg.Typed_Values) > 0;
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Arg : in out String_Argument; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
   begin
      --  Not an ingress path: the value's own octets are its raw value (no raw copy).
      Add_Value_From_Ingress (Arg, Value, Value, Outcome);
   end Add_Value_From_String;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out String_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Aclida.CLI.Arguments.Argument (Arg), Value, Raw, Outcome);
      --  Store typed value (for strings, typed = raw): the substituted text, and the native octets.
      Aclida.CLI.Stored_String_Vectors.Append_Ingress
        (Aclida.CLI.Stored_String_Vectors.Vector (Arg.Typed_Values), Value, Raw);
   end Add_Value_From_Ingress;

   overriding
   procedure Reset (Arg : in out String_Argument) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Argument (Arg));
      Value_Vectors.Clear (Arg.Typed_Values);
   end Reset;

   overriding
   procedure Check_Validators
     (Arg : access String_Argument; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   is
   begin
      Check_Values (Arg.Constraints, Arg.Typed_Values, Arg.Type_Validator, Arg.Validators, Result, Outcome);
   end Check_Validators;

   overriding
   function Get_Allowed_Values_Description (Arg : String_Argument) return Aclida.UTF_8.UTF_8_String is
      Desc : constant String_Type := Build_Constraint_Description (Arg.Constraints);
   begin
      if Length (Desc) > 0 then
         return "[" & To_UTF_8 (Desc) & "]";
      else
         return "";
      end if;
   end Get_Allowed_Values_Description;

   overriding
   function Get_Completion_Values (Arg : String_Argument) return Aclida.Containers.String_Vectors.Vector is
   begin
      return Completion_Values_Of (Arg.Constraints);
   end Get_Completion_Values;

   overriding
   function Get_Default_Value_As_String (Arg : access String_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Value_Vectors.First_Element (Arg.Default_Values);
      else
         return "";
      end if;
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access String_Argument) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   overriding
   function Get_Default_Value (Arg : access String_Argument; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index));
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  String_Option Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access String_Option) return Boolean is
   begin
      return Value_Vectors.Length (Arg.Typed_Values) > 0;
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Arg : in out String_Option; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
   begin
      --  Not an ingress path: the value's own octets are its raw value (no raw copy).
      Add_Value_From_Ingress (Arg, Value, Value, Outcome);
   end Add_Value_From_String;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out String_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Aclida.CLI.Arguments.Argument (Arg), Value, Raw, Outcome);
      --  Store typed value (for strings, typed = raw): the substituted text, and the native octets.
      Aclida.CLI.Stored_String_Vectors.Append_Ingress
        (Aclida.CLI.Stored_String_Vectors.Vector (Arg.Typed_Values), Value, Raw);
   end Add_Value_From_Ingress;

   overriding
   procedure Reset (Arg : in out String_Option) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Option (Arg));
      Value_Vectors.Clear (Arg.Typed_Values);
   end Reset;

   overriding
   procedure Check_Validators
     (Arg : access String_Option; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Check_Values (Arg.Constraints, Arg.Typed_Values, Arg.Type_Validator, Arg.Validators, Result, Outcome);
   end Check_Validators;

   overriding
   function Get_Allowed_Values_Description (Arg : String_Option) return Aclida.UTF_8.UTF_8_String is
      Desc : constant String_Type := Build_Constraint_Description (Arg.Constraints);
   begin
      if Length (Desc) > 0 then
         return "[" & To_UTF_8 (Desc) & "]";
      else
         return "";
      end if;
   end Get_Allowed_Values_Description;

   overriding
   function Get_Completion_Values (Arg : String_Option) return Aclida.Containers.String_Vectors.Vector is
   begin
      return Completion_Values_Of (Arg.Constraints);
   end Get_Completion_Values;

   overriding
   function Get_Default_Value_As_String (Arg : access String_Option) return Aclida.UTF_8.UTF_8_String is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Value_Vectors.First_Element (Arg.Default_Values);
      else
         return "";
      end if;
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access String_Option) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   overriding
   function Get_Default_Value (Arg : access String_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index));
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  Constraint Builder Implementation                              @relation(FUNC-CS-008)
   --
   --  String conditions are implemented directly here using String_Type
   --  comparisons, since the generic Typed_Constraints is designed for
   --  ordered types with relational operators.  String-specific conditions
   --  (length, prefix, suffix, contains, character sets, value membership)
   --  are implemented as tagged types local to this package body.
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Internal: String-specific condition types
   ---------------------------------------------------------------------------

   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Dsc renames Aclida.CLI.Validation.Descriptions;

   --  The option as the diagnostics name it, with its dashes (FUNC-DIAG-010)
   function Quoted_Name (Arg : Argument_Access) return Aclida.UTF_8.UTF_8_String
   is ("'" & Aclida.CLI.Arguments.Get_Display_Name (Arg) & "'");

   --  The witness of a string leaf and its outcome (see Explain_Value below)
   function Explain_Value
     (Arg        : Argument_Access;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Holds      : Boolean;
      Into       : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   --  -----------------------------------------------------------------------
   --  Equals condition
   --  -----------------------------------------------------------------------
   type String_Equals_Condition is new Cond_If.Condition_Interface with record
      Option_Ref : Argument_Access;
      Expected   : Aclida.UTF_8_Storage.Stored_String;
      Negated    : Boolean := False;
   end record;

   overriding
   function Evaluate
     (Self       : String_Equals_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : String_Equals_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : String_Equals_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : String_Equals_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : String_Equals_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   overriding
   function Evaluate
     (Self       : String_Equals_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      if not Is_Present (Self.Option_Ref) then
         return False;
      end if;
      if not Has_Typed_Value (Self.Option_Ref) then
         return False;
      end if;
      declare
         Val : constant Aclida.UTF_8.UTF_8_String :=
           Aclida.CLI.Types.Constrained.Strings.Get_Typed_Value (Self.Option_Ref);
         Eq  : constant Boolean := Val = Aclida.UTF_8_Storage.Value (Self.Expected);
      begin
         if Self.Negated then
            return not Eq;
         else
            return Eq;
         end if;
      end;
   end Evaluate;

   overriding
   function To_String (Self : String_Equals_Condition) return Aclida.UTF_8.UTF_8_String is
      Expected : constant Aclida.UTF_8.UTF_8_String := Aclida.UTF_8_Storage.Value (Self.Expected);
   begin
      if Self.Negated then
         return Quoted_Name (Self.Option_Ref) & " /= '" & Expected & "'";
      else
         return Quoted_Name (Self.Option_Ref) & " = '" & Expected & "'";
      end if;
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : String_Equals_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Arguments.Get_Name (Self.Option_Ref);
   end Get_Primary_Option_Name;

   --  -----------------------------------------------------------------------
   --  One_Of / Not_One_Of condition
   --  -----------------------------------------------------------------------
   type String_One_Of_Condition is new Cond_If.Condition_Interface with record
      Option_Ref : Argument_Access;
      Allowed    : Value_Vector;
      Negated    : Boolean := False;
   end record;

   overriding
   function Evaluate
     (Self       : String_One_Of_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : String_One_Of_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : String_One_Of_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : String_One_Of_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : String_One_Of_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   overriding
   function Evaluate
     (Self       : String_One_Of_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      if not Is_Present (Self.Option_Ref) then
         return False;
      end if;
      if not Has_Typed_Value (Self.Option_Ref) then
         return False;
      end if;
      declare
         Val   : constant String_Type :=
           To_String_Type (Aclida.CLI.Types.Constrained.Strings.Get_Typed_Value (Self.Option_Ref));
         Found : Boolean := False;
      begin
         for I in 1 .. Natural (Value_Vectors.Length (Self.Allowed)) loop
            if Val = To_String_Type (Value_Vectors.Element (Self.Allowed, I)) then
               Found := True;
               exit;
            end if;
         end loop;
         if Self.Negated then
            return not Found;
         else
            return Found;
         end if;
      end;
   end Evaluate;

   overriding
   function To_String (Self : String_One_Of_Condition) return Aclida.UTF_8.UTF_8_String is
      Name : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Display_Name (Self.Option_Ref);
   begin
      --  I18N-LOCALIZATION (§4.6.Z, ctxt "error", D4 identity): condition
      --  descriptions surface in typed-rule " when …" messages.
      if Self.Negated then
         return
           Aclida.CLI.Text_Seam.Message_Text_Of
             (String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the value of '{0}' is not one of the allowed values",
                    Ctxt    => "error",
                    Params  =>
                      [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name)))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the value of '" & Name & "' is not one of the allowed values")))));
      else
         return
           Aclida.CLI.Text_Seam.Message_Text_Of
             (String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the value of '{0}' is one of the allowed values",
                    Ctxt    => "error",
                    Params  =>
                      [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name)))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the value of '" & Name & "' is one of the allowed values")))));
      end if;
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : String_One_Of_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Arguments.Get_Name (Self.Option_Ref);
   end Get_Primary_Option_Name;

   --  -----------------------------------------------------------------------
   --  Length comparison conditions
   --  -----------------------------------------------------------------------
   type Length_Comparison_Kind is (Lt, Le, Gt, Ge, In_Range_Kind);

   type String_Length_Condition is new Cond_If.Condition_Interface with record
      Option_Ref    : Argument_Access;
      Kind          : Length_Comparison_Kind;
      Threshold     : Positive;
      Max_Threshold : Positive := 1;
   end record;

   overriding
   function Evaluate
     (Self       : String_Length_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : String_Length_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : String_Length_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : String_Length_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : String_Length_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   overriding
   function Evaluate
     (Self       : String_Length_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      if not Is_Present (Self.Option_Ref) then
         return False;
      end if;
      if not Has_Typed_Value (Self.Option_Ref) then
         return False;
      end if;
      declare
         Val : constant String_Type :=
           To_String_Type (Aclida.CLI.Types.Constrained.Strings.Get_Typed_Value (Self.Option_Ref));
         --  Code points, as the built-in length checks (KI-046 H, 2026-11-18).
         Len : constant Natural := Code_Point_Length (Val);
      begin
         case Self.Kind is
            when Lt            =>
               return Len < Self.Threshold;

            when Le            =>
               return Len <= Self.Threshold;

            when Gt            =>
               return Len > Self.Threshold;

            when Ge            =>
               return Len >= Self.Threshold;

            when In_Range_Kind =>
               return Len >= Self.Threshold and then Len <= Self.Max_Threshold;
         end case;
      end;
   end Evaluate;

   overriding
   function To_String (Self : String_Length_Condition) return Aclida.UTF_8.UTF_8_String is
      --  I18N-LOCALIZATION (§4.6.Z, D4 identity): one msgid per comparison;
      --  the bounds travel AS-IS.
      Name : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Display_Name (Self.Option_Ref);
      Low  : constant Aclida.UTF_8.UTF_8_String := Bound_Text.Image (Self.Threshold);
      High : constant Aclida.UTF_8.UTF_8_String := Bound_Text.Image (Self.Max_Threshold);
      Head : constant Aclida.UTF_8.UTF_8_String := "the length of '" & Name & "' ";
   begin
      case Self.Kind is
         when Lt            =>
            return
              Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the length of '{0}' is less than {1}",
                       Ctxt    => "error",
                       Params  =>
                         [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Low)))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Head & "is less than " & Low)))));

         when Le            =>
            return
              Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the length of '{0}' is at most {1}",
                       Ctxt    => "error",
                       Params  =>
                         [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Low)))],
                       Default => Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Head & "is at most " & Low)))));

         when Gt            =>
            return
              Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the length of '{0}' is more than {1}",
                       Ctxt    => "error",
                       Params  =>
                         [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Low)))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Head & "is more than " & Low)))));

         when Ge            =>
            return
              Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the length of '{0}' is at least {1}",
                       Ctxt    => "error",
                       Params  =>
                         [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Low)))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Head & "is at least " & Low)))));

         when In_Range_Kind =>
            return
              Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the length of '{0}' is in the range {1} .. {2}",
                       Ctxt    => "error",
                       Params  =>
                         [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Low))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (High)))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type (Head & "is in the range " & Low & " .. " & High)))));
      end case;
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : String_Length_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Arguments.Get_Name (Self.Option_Ref);
   end Get_Primary_Option_Name;

   --  -----------------------------------------------------------------------
   --  Starts_With / Ends_With / Contains conditions
   --  -----------------------------------------------------------------------
   type String_Pattern_Kind is (Starts_With_Kind, Ends_With_Kind, Contains_Kind);

   type String_Pattern_Condition is new Cond_If.Condition_Interface with record
      Option_Ref : Argument_Access;
      Kind       : String_Pattern_Kind;
      Pattern    : Aclida.UTF_8_Storage.Stored_String;
   end record;

   overriding
   function Evaluate
     (Self       : String_Pattern_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : String_Pattern_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : String_Pattern_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : String_Pattern_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : String_Pattern_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   overriding
   function Evaluate
     (Self       : String_Pattern_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      if not Is_Present (Self.Option_Ref) then
         return False;
      end if;
      if not Has_Typed_Value (Self.Option_Ref) then
         return False;
      end if;
      declare
         Val     : constant String_Type :=
           To_String_Type (Aclida.CLI.Types.Constrained.Strings.Get_Typed_Value (Self.Option_Ref));
         Pattern : constant String_Type := To_String_Type (Aclida.UTF_8_Storage.Value (Self.Pattern));
         Val_Len : constant Natural := Length (Val);
         Pat_Len : constant Natural := Length (Pattern);
      begin
         case Self.Kind is
            when Starts_With_Kind =>
               if Val_Len < Pat_Len then
                  return False;
               end if;
               for I in 1 .. Pat_Len loop
                  if Element (Val, I) /= Element (Pattern, I) then
                     return False;
                  end if;
               end loop;
               return True;

            when Ends_With_Kind   =>
               if Val_Len < Pat_Len then
                  return False;
               end if;
               for I in 1 .. Pat_Len loop
                  if Element (Val, Val_Len - Pat_Len + I) /= Element (Pattern, I) then
                     return False;
                  end if;
               end loop;
               return True;

            when Contains_Kind    =>
               return Has_Substring (Val, Pattern);
         end case;
      end;
   end Evaluate;

   overriding
   function To_String (Self : String_Pattern_Condition) return Aclida.UTF_8.UTF_8_String is
      Name    : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Display_Name (Self.Option_Ref);
      Pattern : constant Aclida.UTF_8.UTF_8_String := Aclida.UTF_8_Storage.Value (Self.Pattern);
   begin
      --  I18N-LOCALIZATION (§4.6.Z, D4 identity): one msgid per pattern
      --  kind; the pattern travels AS-IS as slot 1.
      case Self.Kind is
         when Starts_With_Kind =>
            return
              Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the value of '{0}' starts with '{1}'",
                       Ctxt    => "error",
                       Params  =>
                         [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Pattern)))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type ("the value of '" & Name & "' starts with '" & Pattern & "'")))));

         when Ends_With_Kind   =>
            return
              Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the value of '{0}' ends with '{1}'",
                       Ctxt    => "error",
                       Params  =>
                         [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Pattern)))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type ("the value of '" & Name & "' ends with '" & Pattern & "'")))));

         when Contains_Kind    =>
            return
              Aclida.CLI.Text_Seam.Message_Text_Of
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "the value of '{0}' contains '{1}'",
                       Ctxt    => "error",
                       Params  =>
                         [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name))),
                          I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Pattern)))],
                       Default =>
                         Aclida.CLI.Text_Seam.Message_Text_Of
                           (To_String_Type ("the value of '" & Name & "' contains '" & Pattern & "'")))));
      end case;
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : String_Pattern_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Arguments.Get_Name (Self.Option_Ref);
   end Get_Primary_Option_Name;

   --  -----------------------------------------------------------------------
   --  Character-set conditions
   --  -----------------------------------------------------------------------
   type String_Char_Set_Kind is (Only_Chars_Kind, Without_Chars_Kind);

   type String_Char_Set_Condition is new Cond_If.Condition_Interface with record
      Option_Ref : Argument_Access;
      Kind       : String_Char_Set_Kind;
      Char_Set   : Aclida.UTF_8_Storage.Stored_String;
   end record;

   overriding
   function Evaluate
     (Self       : String_Char_Set_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : String_Char_Set_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : String_Char_Set_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : String_Char_Set_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : String_Char_Set_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   overriding
   function Evaluate
     (Self       : String_Char_Set_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      if not Is_Present (Self.Option_Ref) then
         return False;
      end if;
      if not Has_Typed_Value (Self.Option_Ref) then
         return False;
      end if;
      declare
         --  Code points on every back end (KI-046 H, 2026-11-18).
         Points : constant Wide_Wide_String :=
           To_Wide_Wide_String
             (To_String_Type (Aclida.CLI.Types.Constrained.Strings.Get_Typed_Value (Self.Option_Ref)));
         Set    : constant Wide_Wide_String :=
           To_Wide_Wide_String (To_String_Type (Aclida.UTF_8_Storage.Value (Self.Char_Set)));
      begin
         case Self.Kind is
            when Only_Chars_Kind    =>
               for CT of Points loop
                  if not Has_Code_Point (Set, CT) then
                     return False;
                  end if;
               end loop;
               return True;

            when Without_Chars_Kind =>
               for CT of Points loop
                  if Has_Code_Point (Set, CT) then
                     return False;
                  end if;
               end loop;
               return True;
         end case;
      end;
   end Evaluate;

   overriding
   function To_String (Self : String_Char_Set_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      case Self.Kind is
         when Only_Chars_Kind    =>
            return Quoted_Name (Self.Option_Ref) & " uses only allowed characters";

         when Without_Chars_Kind =>
            return Quoted_Name (Self.Option_Ref) & " has no forbidden characters";
      end case;
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : String_Char_Set_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Arguments.Get_Name (Self.Option_Ref);
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Constraint Builder Functions                                   @relation(FUNC-CS-008)
   ---------------------------------------------------------------------------

   function Constraints (Option_Instance : Argument_Access) return Constraint_Builder is
   begin
      return Constraint_Builder'(Option_Ref => Option_Instance);
   end Constraints;

   function Equals
     (Self : Constraint_Builder; Value : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Equals_Condition'
          (Option_Ref => Self.Option_Ref, Expected => Aclida.UTF_8_Storage.To_Stored (Value), Negated => False);
   end Equals;

   function Not_Equals
     (Self : Constraint_Builder; Value : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Equals_Condition'
          (Option_Ref => Self.Option_Ref, Expected => Aclida.UTF_8_Storage.To_Stored (Value), Negated => True);
   end Not_Equals;

   function One_Of
     (Self : Constraint_Builder; Allowed : Value_Vector)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return new String_One_Of_Condition'(Option_Ref => Self.Option_Ref, Allowed => Allowed, Negated => False);
   end One_Of;

   function Not_One_Of
     (Self : Constraint_Builder; Forbidden : Value_Vector)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return new String_One_Of_Condition'(Option_Ref => Self.Option_Ref, Allowed => Forbidden, Negated => True);
   end Not_One_Of;

   function Length_Less_Than
     (Self : Constraint_Builder; Max_Length : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Length_Condition'
          (Option_Ref => Self.Option_Ref, Kind => Lt, Threshold => Max_Length, Max_Threshold => Max_Length);
   end Length_Less_Than;

   function Length_Less_Or_Equal
     (Self : Constraint_Builder; Max_Length : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Length_Condition'
          (Option_Ref => Self.Option_Ref, Kind => Le, Threshold => Max_Length, Max_Threshold => Max_Length);
   end Length_Less_Or_Equal;

   function Length_Greater_Than
     (Self : Constraint_Builder; Min_Length : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Length_Condition'
          (Option_Ref => Self.Option_Ref, Kind => Gt, Threshold => Min_Length, Max_Threshold => Min_Length);
   end Length_Greater_Than;

   function Length_Greater_Or_Equal
     (Self : Constraint_Builder; Min_Length : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Length_Condition'
          (Option_Ref => Self.Option_Ref, Kind => Ge, Threshold => Min_Length, Max_Threshold => Min_Length);
   end Length_Greater_Or_Equal;

   function Length_In_Range
     (Self : Constraint_Builder; Min_Len : Positive; Max_Len : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Length_Condition'
          (Option_Ref => Self.Option_Ref, Kind => In_Range_Kind, Threshold => Min_Len, Max_Threshold => Max_Len);
   end Length_In_Range;

   function Starts_With
     (Self : Constraint_Builder; Prefix : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Pattern_Condition'
          (Option_Ref => Self.Option_Ref, Kind => Starts_With_Kind, Pattern => Aclida.UTF_8_Storage.To_Stored (Prefix));
   end Starts_With;

   function Ends_With
     (Self : Constraint_Builder; Suffix : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Pattern_Condition'
          (Option_Ref => Self.Option_Ref, Kind => Ends_With_Kind, Pattern => Aclida.UTF_8_Storage.To_Stored (Suffix));
   end Ends_With;

   function Contains
     (Self : Constraint_Builder; Substring : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Pattern_Condition'
          (Option_Ref => Self.Option_Ref, Kind => Contains_Kind, Pattern => Aclida.UTF_8_Storage.To_Stored (Substring));
   end Contains;

   function Only_Characters
     (Self : Constraint_Builder; Allowed_Characters : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Char_Set_Condition'
          (Option_Ref => Self.Option_Ref,
           Kind       => Only_Chars_Kind,
           Char_Set   => Aclida.UTF_8_Storage.To_Stored (Allowed_Characters));
   end Only_Characters;

   function Without_Characters
     (Self : Constraint_Builder; Forbidden_Characters : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        new String_Char_Set_Condition'
          (Option_Ref => Self.Option_Ref,
           Kind       => Without_Chars_Kind,
           Char_Set   => Aclida.UTF_8_Storage.To_Stored (Forbidden_Characters));
   end Without_Characters;

   ---------------------------------------------------------------------------
   --  Relationship Helpers Implementation                            @relation(FUNC-CS-009)
   ---------------------------------------------------------------------------

   function When_Value_Requires
     (Option_Instance : Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Equals (Expected),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Value_Requires;

   function When_Value_Forbids
     (Option_Instance : Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Equals (Expected),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Value_Forbids;

   function When_Not_Value_Requires
     (Option_Instance : Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Not_Equals (Expected),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Not_Value_Requires;

   function When_Not_Value_Forbids
     (Option_Instance : Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Not_Equals (Expected),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Not_Value_Forbids;

   function When_One_Of_Requires
     (Option_Instance : Argument_Access; Candidates : Value_Vector; Required_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).One_Of (Candidates),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_One_Of_Requires;

   function When_One_Of_Forbids
     (Option_Instance : Argument_Access; Candidates : Value_Vector; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).One_Of (Candidates),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_One_Of_Forbids;

   function When_Length_Less_Than_Requires
     (Option_Instance : Argument_Access; Threshold : Positive; Required_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Length_Less_Than (Threshold),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Length_Less_Than_Requires;

   function When_Length_Less_Than_Forbids
     (Option_Instance : Argument_Access; Threshold : Positive; Forbidden_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Length_Less_Than (Threshold),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Length_Less_Than_Forbids;

   function When_Length_Greater_Than_Requires
     (Option_Instance : Argument_Access; Threshold : Positive; Required_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Length_Greater_Than (Threshold),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Length_Greater_Than_Requires;

   function When_Length_Greater_Than_Forbids
     (Option_Instance : Argument_Access; Threshold : Positive; Forbidden_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Length_Greater_Than (Threshold),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Length_Greater_Than_Forbids;

   function When_Length_In_Range_Requires
     (Option_Instance : Argument_Access;
      Min_Length      : Positive;
      Max_Length      : Positive;
      Required_Args   : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    =>
             Present (Option_Instance) and Constraints (Option_Instance).Length_In_Range (Min_Length, Max_Length),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Length_In_Range_Requires;

   function When_Length_In_Range_Forbids
     (Option_Instance : Argument_Access;
      Min_Length      : Positive;
      Max_Length      : Positive;
      Forbidden_Args  : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    =>
             Present (Option_Instance) and Constraints (Option_Instance).Length_In_Range (Min_Length, Max_Length),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Length_In_Range_Forbids;

   function When_Starts_With_Requires
     (Option_Instance : Argument_Access; Prefix : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Starts_With (Prefix),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Starts_With_Requires;

   function When_Starts_With_Forbids
     (Option_Instance : Argument_Access; Prefix : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Starts_With (Prefix),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Starts_With_Forbids;

   function When_Ends_With_Requires
     (Option_Instance : Argument_Access; Suffix : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Ends_With (Suffix),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Ends_With_Requires;

   function When_Ends_With_Forbids
     (Option_Instance : Argument_Access; Suffix : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Ends_With (Suffix),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Ends_With_Forbids;

   function When_Contains_Requires
     (Option_Instance : Argument_Access; Substring : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Contains (Substring),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Contains_Requires;

   function When_Contains_Forbids
     (Option_Instance : Argument_Access; Substring : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Contains (Substring),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Contains_Forbids;

   ---------------------------------------------------------------------------
   --  String_Environment_Variable Bodies  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Default_Hint    : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   is
      Result : constant Argument_Access := new String_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Aclida.CLI.Arguments.Set_Default_Hint
        (Result.all, Aclida.CLI.Arguments.Hint_String (Default_Hint));  --  @relation(FUNC-HELP-020)
      return Result;
   end Create_Environment_Variable;

   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Default         : Aclida.UTF_8.UTF_8_String) return Argument_Access
   is
      Result : constant Argument_Access := new String_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Value_Vectors.Append (String_Environment_Variable (Result.all).Default_Values, Default);
      return Result;
   end Create_Environment_Variable;

   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Defaults        : Value_Vector) return Argument_Access
   is
      Result : constant Argument_Access := new String_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      String_Environment_Variable (Result.all).Default_Values := Defaults;
      return Result;
   end Create_Environment_Variable;

   overriding
   function Is_Set (Arg : access String_Environment_Variable) return Boolean is
   begin
      return not Value_Vectors.Is_Empty (Arg.Typed_Values);
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out String_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Value_From_Ingress (Arg, Value, Value, Outcome);
   end Add_Value_From_String;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out String_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Arguments.Store_Environment_Ingress (Arg, Value, Raw, Outcome);
      --  Store typed value (for strings, typed = raw): the text, and the native octets.
      Aclida.CLI.Stored_String_Vectors.Append_Ingress
        (Aclida.CLI.Stored_String_Vectors.Vector (Arg.Typed_Values), Value, Raw);
   end Add_Value_From_Ingress;

   overriding
   procedure Reset (Arg : in out String_Environment_Variable) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Environment_Variable (Arg));
      Arg.Typed_Values := Value_Vectors.Empty_Vector;
   --  Default_Values are declaration data: a per-run reset keeps them (KI-009)
   end Reset;

   overriding
   procedure Check_Validators
     (Arg     : access String_Environment_Variable;
      Result  : out Validation_Result;
      Outcome : out Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Check_Values (Arg.Constraints, Arg.Typed_Values, Arg.Type_Validator, Arg.Validators, Result, Outcome);
   end Check_Validators;

   overriding
   function Get_Allowed_Values_Description (Arg : String_Environment_Variable) return Aclida.UTF_8.UTF_8_String is
      Desc : constant String_Type := Build_Constraint_Description (Arg.Constraints);
   begin
      if Length (Desc) > 0 then
         return "[" & To_UTF_8 (Desc) & "]";
      else
         return "";
      end if;
   end Get_Allowed_Values_Description;

   overriding
   function Get_Default_Value_As_String (Arg : access String_Environment_Variable) return Aclida.UTF_8.UTF_8_String is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Value_Vectors.First_Element (Arg.Default_Values);
      else
         return "";
      end if;
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access String_Environment_Variable) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   overriding
   function Get_Default_Value
     (Arg : access String_Environment_Variable; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index));
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  Involved arguments of the string conditions (FUNC-DIAG-007): each one
   --  reads the value of its option.
   ---------------------------------------------------------------------------

   --  The witness of a string leaf (D-i, lot 1b; B.2): a present option is named by
   --  its value, an absent one by its absence.  A string leaf is never Unknown (F5),
   --  so its outcome is the boolean Evaluate.
   function Explain_Value
     (Arg        : Argument_Access;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Holds      : Boolean;
      Into       : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome is
   begin
      if Is_Present (Arg) then
         Cond_If.Add (Into, Arg, Cond_If.Role_Value);
      else
         Cond_If.Add (Into, Arg, Cond_If.Role_Absent);
      end if;
      return (if Holds then Cond_If.Condition_True else Cond_If.Condition_False);
   end Explain_Value;

   ---------------------------------------------------------------------------
   --  Structural description of the string conditions (ADR-0033 §9)
   ---------------------------------------------------------------------------

   function Handle (Arg : Argument_Access) return Argument_Access
   is (Arg);

   overriding
   procedure Describe (Self : String_Equals_Condition; Into : in out Cond_If.Description) is
   begin
      if Self.Negated then
         Into := Dsc.Not_Equal (Handle (Self.Option_Ref), Aclida.UTF_8_Storage.Value (Self.Expected));
      else
         Into := Dsc.Equal (Handle (Self.Option_Ref), Aclida.UTF_8_Storage.Value (Self.Expected));
      end if;
   end Describe;

   overriding
   procedure Describe (Self : String_One_Of_Condition; Into : in out Cond_If.Description) is
      Values : Dsc.Value_Vectors.Vector;
   begin
      for I in 1 .. Natural (Value_Vectors.Length (Self.Allowed)) loop
         Dsc.Value_Vectors.Append (Values, Value_Vectors.Element (Self.Allowed, I));
      end loop;
      if Self.Negated then
         Into := Dsc.Not_One_Of (Handle (Self.Option_Ref), Values);
      else
         Into := Dsc.One_Of (Handle (Self.Option_Ref), Values);
      end if;
   end Describe;

   overriding
   procedure Describe (Self : String_Length_Condition; Into : in out Cond_If.Description) is
      Threshold : constant Aclida.UTF_8.UTF_8_String := Bound_Text.Image (Self.Threshold);
      Upper     : constant Aclida.UTF_8.UTF_8_String := Bound_Text.Image (Self.Max_Threshold);
   begin
      case Self.Kind is
         when Lt            =>
            Into := Dsc.Length_Less (Handle (Self.Option_Ref), Threshold);

         when Le            =>
            Into := Dsc.Length_Less_Or_Equal (Handle (Self.Option_Ref), Threshold);

         when Gt            =>
            Into := Dsc.Length_Greater (Handle (Self.Option_Ref), Threshold);

         when Ge            =>
            Into := Dsc.Length_Greater_Or_Equal (Handle (Self.Option_Ref), Threshold);

         when In_Range_Kind =>
            Into := Dsc.Length_In_Range (Handle (Self.Option_Ref), Threshold, Upper);
      end case;
   end Describe;

   overriding
   procedure Describe (Self : String_Pattern_Condition; Into : in out Cond_If.Description) is
   begin
      case Self.Kind is
         when Starts_With_Kind =>
            Into := Dsc.Starts_With (Handle (Self.Option_Ref), Aclida.UTF_8_Storage.Value (Self.Pattern));

         when Ends_With_Kind   =>
            Into := Dsc.Ends_With (Handle (Self.Option_Ref), Aclida.UTF_8_Storage.Value (Self.Pattern));

         when Contains_Kind    =>
            Into := Dsc.Contains (Handle (Self.Option_Ref), Aclida.UTF_8_Storage.Value (Self.Pattern));
      end case;
   end Describe;

   overriding
   procedure Describe (Self : String_Char_Set_Condition; Into : in out Cond_If.Description) is
   begin
      case Self.Kind is
         when Only_Chars_Kind    =>
            Into := Dsc.Only_Characters (Handle (Self.Option_Ref), Aclida.UTF_8_Storage.Value (Self.Char_Set));

         when Without_Chars_Kind =>
            Into := Dsc.Without_Characters (Handle (Self.Option_Ref), Aclida.UTF_8_Storage.Value (Self.Char_Set));
      end case;
   end Describe;

   overriding
   function Explain
     (Self              : String_Equals_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      pragma Unreferenced (Conversion_Failed);
   begin
      return Explain_Value (Self.Option_Ref, Is_Present, Self.Evaluate (Is_Present, Get_Value), Into);
   end Explain;

   overriding
   function Explain
     (Self              : String_One_Of_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      pragma Unreferenced (Conversion_Failed);
   begin
      return Explain_Value (Self.Option_Ref, Is_Present, Self.Evaluate (Is_Present, Get_Value), Into);
   end Explain;

   overriding
   function Explain
     (Self              : String_Length_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      pragma Unreferenced (Conversion_Failed);
   begin
      return Explain_Value (Self.Option_Ref, Is_Present, Self.Evaluate (Is_Present, Get_Value), Into);
   end Explain;

   overriding
   function Explain
     (Self              : String_Pattern_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      pragma Unreferenced (Conversion_Failed);
   begin
      return Explain_Value (Self.Option_Ref, Is_Present, Self.Evaluate (Is_Present, Get_Value), Into);
   end Explain;

   overriding
   function Explain
     (Self              : String_Char_Set_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      pragma Unreferenced (Conversion_Failed);
   begin
      return Explain_Value (Self.Option_Ref, Is_Present, Self.Evaluate (Is_Present, Get_Value), Into);
   end Explain;

   ---------------------------------------------------------------------------
   --  Constructor: Optional-Value Option (FUNC-PARSE-029)
   --  Delegates to Create_Option, then records the implicit values as text
   --  (the image used by Get_Default_Value_As_String).
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-029)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Value      : Aclida.UTF_8.UTF_8_String;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default_Hint        : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   is
      Result : constant Argument_Access :=
        Create_Option
          (Long_Name           => Long_Name,
           Short_Name          => Short_Name,
           Description         => Description,
           Arity_In            => Arity_In,
           Delimiters          => Delimiters,
           Is_Deprecated       => Is_Deprecated,
           Deprecation_Message => Deprecation_Message,
           Group_ID            => Group_ID,
           Category            => Category,
           Hidden              => Hidden,
           Inheritable         => Inheritable,
           Occurrences         => Occurrences,
           Required            => Required,
           Value_Hint          => Value_Hint,
           Completion_Provider => Completion_Provider,
           Env_Name            => Env_Name,
           Env_Is_Explicit     => Env_Is_Explicit,
           Sensitive           => Sensitive,
           Default_Hint        => Default_Hint,
           Allow_Empty_Env     => Allow_Empty_Env);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => 1);
   begin
      Aclida.Containers.String_Vectors.Append (Images, Implicit_Value);
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   --  @relation(FUNC-PARSE-029)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Value      : Aclida.UTF_8.UTF_8_String;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : Aclida.UTF_8.UTF_8_String) return Argument_Access
   is
      Result : constant Argument_Access :=
        Create_Option
          (Long_Name           => Long_Name,
           Short_Name          => Short_Name,
           Description         => Description,
           Arity_In            => Arity_In,
           Delimiters          => Delimiters,
           Is_Deprecated       => Is_Deprecated,
           Deprecation_Message => Deprecation_Message,
           Group_ID            => Group_ID,
           Category            => Category,
           Hidden              => Hidden,
           Inheritable         => Inheritable,
           Occurrences         => Occurrences,
           Required            => Required,
           Value_Hint          => Value_Hint,
           Completion_Provider => Completion_Provider,
           Env_Name            => Env_Name,
           Env_Is_Explicit     => Env_Is_Explicit,
           Sensitive           => Sensitive,
           Allow_Empty_Env     => Allow_Empty_Env,
           Default             => Default);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => 1);
   begin
      Aclida.Containers.String_Vectors.Append (Images, Implicit_Value);
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   --  @relation(FUNC-PARSE-029)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Values     : Value_Vector;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default_Hint        : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   is
      Result : constant Argument_Access :=
        Create_Option
          (Long_Name           => Long_Name,
           Short_Name          => Short_Name,
           Description         => Description,
           Arity_In            => Arity_In,
           Delimiters          => Delimiters,
           Is_Deprecated       => Is_Deprecated,
           Deprecation_Message => Deprecation_Message,
           Group_ID            => Group_ID,
           Category            => Category,
           Hidden              => Hidden,
           Inheritable         => Inheritable,
           Occurrences         => Occurrences,
           Required            => Required,
           Value_Hint          => Value_Hint,
           Completion_Provider => Completion_Provider,
           Env_Name            => Env_Name,
           Env_Is_Explicit     => Env_Is_Explicit,
           Sensitive           => Sensitive,
           Default_Hint        => Default_Hint,
           Allow_Empty_Env     => Allow_Empty_Env);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => Value_Vectors.Length (Implicit_Values));
   begin
      for I in 1 .. Natural (Value_Vectors.Length (Implicit_Values)) loop
         Aclida.Containers.String_Vectors.Append (Images, Value_Vectors.Element (Implicit_Values, I));
      end loop;
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   --  @relation(FUNC-PARSE-029)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Values     : Value_Vector;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access
   is
      Result : constant Argument_Access :=
        Create_Option
          (Long_Name           => Long_Name,
           Short_Name          => Short_Name,
           Description         => Description,
           Arity_In            => Arity_In,
           Delimiters          => Delimiters,
           Is_Deprecated       => Is_Deprecated,
           Deprecation_Message => Deprecation_Message,
           Group_ID            => Group_ID,
           Category            => Category,
           Hidden              => Hidden,
           Inheritable         => Inheritable,
           Occurrences         => Occurrences,
           Required            => Required,
           Value_Hint          => Value_Hint,
           Completion_Provider => Completion_Provider,
           Env_Name            => Env_Name,
           Env_Is_Explicit     => Env_Is_Explicit,
           Sensitive           => Sensitive,
           Allow_Empty_Env     => Allow_Empty_Env,
           Defaults            => Defaults);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => Value_Vectors.Length (Implicit_Values));
   begin
      for I in 1 .. Natural (Value_Vectors.Length (Implicit_Values)) loop
         Aclida.Containers.String_Vectors.Append (Images, Value_Vectors.Element (Implicit_Values, I));
      end loop;
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   ---------------------------------------------------------------------------
   --  Typed-Value Introspection (ADR-0033 §5)  @relation(FUNC-HELP-007)
   ---------------------------------------------------------------------------

   --  The facts shared by the three entity types: the built-in string
   --  constraints and the validators.
   function String_Type_Info
     (Constraints : String_Constraint_Set; Validators : Validator_List; Type_Validator : Type_Validator_Access)
      return Aclida.CLI.Arguments.Type_Info
   is
      function To_Texts (Values : Value_Vector) return Aclida.CLI.Arguments.Text_Lists.List is
         Result : Aclida.CLI.Arguments.Text_Lists.List := Aclida.CLI.Arguments.Text_Lists.Empty_List;
      begin
         for I in 1 .. Natural (Value_Vectors.Length (Values)) loop
            Aclida.CLI.Arguments.Text_Lists.Append (Result, Value_Vectors.Element (Values, I));
         end loop;
         return Result;
      end To_Texts;

      Has_Max : constant Boolean := Constraints.Max_Length_Bound /= Natural'Last;
   begin
      return
        (Kind                  => Aclida.CLI.Arguments.Kind_Text,
         Has_Min_Length        => Constraints.Min_Length_Bound > 0,
         Min_Length            => Constraints.Min_Length_Bound,
         Has_Max_Length        => Has_Max,
         Max_Length            => (if Has_Max then Constraints.Max_Length_Bound else 0),
         Non_Empty             => Constraints.Require_Non_Empty,
         Has_Charset           => Constraints.Has_Allowed_Characters,
         Texts                 =>
           Aclida.CLI.Arguments.Type_Info_Text.Make
             (Charset_Text           => Aclida.UTF_8_Storage.Value (Constraints.Allowed_Characters),
              Forbidden_Charset_Text => Aclida.UTF_8_Storage.Value (Constraints.Forbidden_Characters),
              Prefix_Text            => Aclida.UTF_8_Storage.Value (Constraints.Required_Prefix),
              Suffix_Text            => Aclida.UTF_8_Storage.Value (Constraints.Required_Suffix),
              Contains_Text          => Aclida.UTF_8_Storage.Value (Constraints.Required_Substring)),
         Has_Forbidden_Charset => Constraints.Has_Forbidden_Characters,
         Has_Prefix            => Constraints.Has_Required_Prefix,
         Has_Suffix            => Constraints.Has_Required_Suffix,
         Has_Contains          => Constraints.Has_Required_Substring,
         Has_Allowed_Values    => Constraints.Has_Allowed_Values,
         Allowed_Values        => To_Texts (Constraints.Allowed_Values),
         Has_Forbidden_Values  => Constraints.Has_Forbidden_Values,
         Forbidden_Values      => To_Texts (Constraints.Forbidden_Values),
         Validator_Count       => Count_Of_Validators (Validators),
         Has_Type_Validator    => Type_Validator /= null,
         others                => <>);
   end String_Type_Info;

   overriding
   function Get_Type_Info (Arg : String_Argument) return Aclida.CLI.Arguments.Type_Info
   is (String_Type_Info (Arg.Constraints, Arg.Validators, Arg.Type_Validator));

   overriding
   function Get_Type_Info (Arg : String_Option) return Aclida.CLI.Arguments.Type_Info
   is (String_Type_Info (Arg.Constraints, Arg.Validators, Arg.Type_Validator));

   overriding
   function Get_Type_Info (Arg : String_Environment_Variable) return Aclida.CLI.Arguments.Type_Info
   is (String_Type_Info (Arg.Constraints, Arg.Validators, Arg.Type_Validator));

end Aclida.CLI.Types.Constrained.Strings;
