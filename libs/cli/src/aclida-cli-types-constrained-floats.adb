-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Floats - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-001)
--    @relation(FUNC-VAL-002)
--    @relation(FUNC-VAL-010)
--    @relation(FUNC-VAL-011)

with Aclida.Containers.String_Vectors;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with Aclida.CLI.Ingress;
with Aclida.UTF_8.Substitution;
with Aclida.CLI.Stored_String_Vectors;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.Types.Numeric_Conversions;
with Aclida.CLI.Validation.Typed_Constraints;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Validation.Concrete_Conditions;

package body Aclida.CLI.Types.Constrained.Floats
  with SPARK_Mode => Off
is

   package Seam renames Aclida.CLI.Text_Seam;

   --  The UTF-8 text of a message (user data included), byte for byte at any length: no bound, no
   --  replacement. The caller establishes that the octets are well formed (contract, not a guard).
   function Text_Of (Value : String_Type) return Aclida.UTF_8.UTF_8_String
   is (String_Types.To_UTF_8 (Value))
   with Pre => Aclida.UTF_8.Is_Well_Formed (String_Types.To_UTF_8 (Value));

   --  Generic adapter bridging T'Wide_Wide_Image with String_Type (display path).
   --  The parse path uses Aclida.Conversion.To_Long_Float for finer-grained
   --  error reporting and is intentionally left untouched.
   package Numeric is new Aclida.CLI.Types.Numeric_Conversions (T => T, Image_Of => T'Wide_Wide_Image);

   --  A decimal image for messages and help: "0.1", "3600" (no exponent,
   --  no trailing zero); the exponent form from 1.0E15 on.
   --  The same image as UTF-8 text (ASCII by construction): the factories store it
   --  as the implicit value (Aclida.CLI.Arguments), with no String_Type detour.
   function Implicit_Image (Value : T) return Aclida.UTF_8.UTF_8_String is
      package F_IO is new Ada.Text_IO.Float_IO (T);
      Buffer : String (1 .. 64);
   begin
      if abs Long_Long_Float (Value) >= 1.0E15 then
         return Numeric.Image (Value);
      end if;
      F_IO.Put (Buffer, Value, Aft => Natural'Min (T'Digits - 1, 15), Exp => 0);
      declare
         Text : constant String := Ada.Strings.Fixed.Trim (Buffer, Ada.Strings.Both);
         Last : Natural := Text'Last;
      begin
         while Last > Text'First and then Text (Last) = '0' loop
            Last := Last - 1;
         end loop;
         if Text (Last) = '.' then
            Last := Last - 1;
         end if;
         declare
            Wide : Wide_Wide_String (Text'First .. Last);
         begin
            for I in Wide'Range loop
               Wide (I) := Wide_Wide_Character'Val (Character'Pos (Text (I)));
            end loop;
            --  The encoding of Numeric.Image: Wide_Wide text, String_Type, UTF-8, bounded by the seam.
            return
              Seam.Message_Text
                (String_Types.To_UTF_8 (String_Types.From_Wide_Wide_String (Wide)),
                 Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
         end;
      end;
   end Implicit_Image;

   function Display_Image (Value : T) return String_Type
   is (To_String_Type (Implicit_Image (Value)));

   ---------------------------------------------------------------------------
   --  Validator dispatch (ADR-0042 layer 8)
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Argument/Option Creation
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
      Result : constant Float_Argument_Access := new Float_Argument;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, To_String_Type (Deprecation_Message));
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Env_Name));
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      return Argument_Access (Result);
   end Create_Argument;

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
      Default             : T) return Argument_Access
   is
      Result : constant Float_Argument_Access := new Float_Argument;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, To_String_Type (Deprecation_Message));
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Env_Name));
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Value_Vectors.Append (Result.Default_Values, Default);
      return Argument_Access (Result);
   end Create_Argument;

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
      Result : constant Float_Argument_Access := new Float_Argument;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, To_String_Type (Deprecation_Message));
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Env_Name));
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Result.Default_Values := Defaults;
      return Argument_Access (Result);
   end Create_Argument;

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
      Result : constant Float_Option_Access := new Float_Option;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Long_Name));
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Aclida.CLI.Arity.Arity (Arity_In));
      Aclida.CLI.Arguments.Set_Delimiters
        (Result.all, Aclida.CLI.Arguments.Delimiter_String (Delimiters));  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Word_Capture (Result.all, Word_Capture);  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, To_String_Type (Deprecation_Message));
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Inheritable (Argument_Access (Result), Inheritable);
      Aclida.CLI.Arguments.Set_Occurrences (Result.all, Occurrences);  --  @relation(FUNC-PARSE-025)
      Aclida.CLI.Arguments.Set_Required (Result.all, Required);  --  @relation(FUNC-PARSE-026)
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Env_Name));
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Aclida.CLI.Arguments.Set_Default_Hint
        (Result.all, Aclida.CLI.Arguments.Hint_String (Default_Hint));  --  @relation(FUNC-HELP-020)
      return Argument_Access (Result);
   end Create_Option;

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
      Default             : T) return Argument_Access
   is
      Result : constant Float_Option_Access := new Float_Option;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Long_Name));
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Aclida.CLI.Arity.Arity (Arity_In));
      Aclida.CLI.Arguments.Set_Delimiters
        (Result.all, Aclida.CLI.Arguments.Delimiter_String (Delimiters));  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Word_Capture (Result.all, Word_Capture);  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, To_String_Type (Deprecation_Message));
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Inheritable (Argument_Access (Result), Inheritable);
      Aclida.CLI.Arguments.Set_Occurrences (Result.all, Occurrences);  --  @relation(FUNC-PARSE-025)
      Aclida.CLI.Arguments.Set_Required (Result.all, Required);  --  @relation(FUNC-PARSE-026)
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Env_Name));
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Value_Vectors.Append (Result.Default_Values, Default);
      return Argument_Access (Result);
   end Create_Option;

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
      Result : constant Float_Option_Access := new Float_Option;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Long_Name));
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Aclida.CLI.Arity.Arity (Arity_In));
      Aclida.CLI.Arguments.Set_Delimiters
        (Result.all, Aclida.CLI.Arguments.Delimiter_String (Delimiters));  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Word_Capture (Result.all, Word_Capture);  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, To_String_Type (Deprecation_Message));
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Inheritable (Argument_Access (Result), Inheritable);
      Aclida.CLI.Arguments.Set_Occurrences (Result.all, Occurrences);  --  @relation(FUNC-PARSE-025)
      Aclida.CLI.Arguments.Set_Required (Result.all, Required);  --  @relation(FUNC-PARSE-026)
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Env_Name));
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Result.Default_Values := Defaults;
      return Argument_Access (Result);
   end Create_Option;

   ---------------------------------------------------------------------------
   --  Typed Value Access
   ---------------------------------------------------------------------------

   function Has_Value (Arg : Argument_Access) return Boolean is
   begin
      if Arg.all in Float_Argument'Class then
         declare
            Flt_Arg : Float_Argument'Class renames Float_Argument'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Flt_Arg.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Flt_Arg.Default_Values) > 0);
         end;
      elsif Arg.all in Float_Option'Class then
         declare
            Flt_Opt : Float_Option'Class renames Float_Option'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Flt_Opt.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Flt_Opt.Default_Values) > 0);
         end;
      elsif Arg.all in Float_Environment_Variable'Class then
         declare
            Flt_Env : Float_Environment_Variable'Class renames Float_Environment_Variable'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Flt_Env.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Flt_Env.Default_Values) > 0);
         end;
      else
         return False;
      end if;
   end Has_Value;

   function Value_Count (Arg : Argument_Access) return Natural is
   begin
      if Arg.all in Float_Argument'Class then
         declare
            Flt_Arg : Float_Argument'Class renames Float_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Arg.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (Flt_Arg.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (Flt_Arg.Default_Values))
                  else 0);
            end if;
         end;
      elsif Arg.all in Float_Option'Class then
         declare
            Flt_Opt : Float_Option'Class renames Float_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Opt.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (Flt_Opt.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (Flt_Opt.Default_Values))
                  else 0);
            end if;
         end;
      elsif Arg.all in Float_Environment_Variable'Class then
         declare
            Flt_Env : Float_Environment_Variable'Class renames Float_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Env.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (Flt_Env.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (Flt_Env.Default_Values))
                  else 0);
            end if;
         end;
      else
         return 0;
      end if;
   end Value_Count;

   function Get_Value (Arg : Argument_Access) return T is
   begin
      if Arg.all in Float_Argument'Class then
         declare
            Flt_Arg : Float_Argument'Class renames Float_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Arg.Typed_Values) > 0 then
               return Value_Vectors.First_Element (Flt_Arg.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                    then Flt_Arg.Default_Values
                    else Flt_Arg.Typed_Values);
            end if;
         end;
      elsif Arg.all in Float_Option'Class then
         declare
            Flt_Opt : Float_Option'Class renames Float_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Opt.Typed_Values) > 0 then
               return Value_Vectors.First_Element (Flt_Opt.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                    then Flt_Opt.Default_Values
                    else Flt_Opt.Typed_Values);
            end if;
         end;
      elsif Arg.all in Float_Environment_Variable'Class then
         declare
            Flt_Env : Float_Environment_Variable'Class renames Float_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Env.Typed_Values) > 0 then
               return Value_Vectors.First_Element (Flt_Env.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                    then Flt_Env.Default_Values
                    else Flt_Env.Typed_Values);
            end if;
         end;
      else
         raise Constraint_Error with "Not a float argument";
      end if;
   end Get_Value;

   function Get_Values (Arg : Argument_Access) return Value_Vector is
   begin
      if Arg.all in Float_Argument'Class then
         declare
            Flt_Arg : Float_Argument'Class renames Float_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Arg.Typed_Values) > 0 then
               return Flt_Arg.Typed_Values;
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Flt_Arg.Default_Values
                  else Value_Vectors.Empty_Vector);
            end if;
         end;
      elsif Arg.all in Float_Option'Class then
         declare
            Flt_Opt : Float_Option'Class renames Float_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Opt.Typed_Values) > 0 then
               return Flt_Opt.Typed_Values;
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Flt_Opt.Default_Values
                  else Value_Vectors.Empty_Vector);
            end if;
         end;
      elsif Arg.all in Float_Environment_Variable'Class then
         declare
            Flt_Env : Float_Environment_Variable'Class renames Float_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (Flt_Env.Typed_Values) > 0 then
               return Flt_Env.Typed_Values;
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Flt_Env.Default_Values
                  else Value_Vectors.Empty_Vector);
            end if;
         end;
      else
         return Value_Vectors.Empty_Vector;
      end if;
   end Get_Values;

   function Get_Value_At (Arg : Argument_Access; Index : Positive) return T is
      Values : constant Value_Vector := Get_Values (Arg);
   begin
      return Value_Vectors.Element (Values, Index);
   end Get_Value_At;

   ---------------------------------------------------------------------------
   --  Typed Accessors for Constraint System
   ---------------------------------------------------------------------------

   function Has_Typed_Value (Arg : Argument_Access) return Boolean is
   begin
      if Arg.all in Float_Argument'Class then
         declare
            Float_Arg : Float_Argument'Class renames Float_Argument'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Float_Arg.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Float_Arg.Default_Values) > 0);
         end;
      elsif Arg.all in Float_Option'Class then
         declare
            Float_Opt : Float_Option'Class renames Float_Option'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Float_Opt.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Float_Opt.Default_Values) > 0);
         end;
      elsif Arg.all in Float_Environment_Variable'Class then
         declare
            Flt_Env : Float_Environment_Variable'Class renames Float_Environment_Variable'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Flt_Env.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Flt_Env.Default_Values) > 0);
         end;
      else
         return False;
      end if;
   end Has_Typed_Value;

   function Get_Typed_Value (Arg : Argument_Access) return T is
   begin
      return Get_Value (Arg);
   end Get_Typed_Value;

   ---------------------------------------------------------------------------
   --  Validator Registration
   ---------------------------------------------------------------------------

   procedure Add_Validator (Arg : Argument_Access; Validator : not null Validator_Function) is
   begin
      if Arg.all in Float_Argument'Class then
         Append_Validator (Float_Argument'Class (Arg.all).Validators, Validator);
      elsif Arg.all in Float_Option'Class then
         Append_Validator (Float_Option'Class (Arg.all).Validators, Validator);
      elsif Arg.all in Float_Environment_Variable'Class then
         Append_Validator (Float_Environment_Variable'Class (Arg.all).Validators, Validator);
      end if;
   end Add_Validator;

   procedure Set_Type_Validator (Arg : Argument_Access; Validator : Type_Validator_Access) is
   begin
      if Arg.all in Float_Argument'Class then
         Float_Argument'Class (Arg.all).Type_Validator := Validator;
      elsif Arg.all in Float_Option'Class then
         Float_Option'Class (Arg.all).Type_Validator := Validator;
      end if;
   end Set_Type_Validator;

   ---------------------------------------------------------------------------
   --  Range Information
   ---------------------------------------------------------------------------

   function Range_Description return Aclida.UTF_8.UTF_8_String is
   begin
      return Text_Of (Display_Image (T'First) & To_String_Type (" .. ") & Display_Image (T'Last));
   end Range_Description;

   --  I18N-LOCALIZATION (§4.6.U, ctxt "error", D4): conversion-failure
   --  messages are routed through the seam BEFORE the raise (the text
   --  surfaces through the failure outcome (ADR-0041).  The value
   --  is quoted with plain single quotes, without escapes (KI-029).
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   function Invalid_Float_Message (Value : Aclida.UTF_8.UTF_8_String) return String_Type is
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "value '{0}' is not a number",
           Ctxt    => "error",
           Params  => [1 => To_String_Type (Value)],
           Default => To_String_Type ("value '") & To_String_Type (Value) & To_String_Type ("' is not a number"));
   end Invalid_Float_Message;

   function Float_Out_Of_Range_Message
     (Value : Aclida.UTF_8.UTF_8_String; Range_Description : Aclida.UTF_8.UTF_8_String) return String_Type is
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "value '{0}' is not in the range {1}",
           Ctxt    => "error",
           Params  => [To_String_Type (Value), To_String_Type (Range_Description)],
           Default =>
             To_String_Type ("value '")
             & To_String_Type (Value)
             & To_String_Type ("' is not in the range ")
             & To_String_Type (Range_Description));
   end Float_Out_Of_Range_Message;

   --  A custom validator failure is reported with the validator's own text
   --  alone (no framework header around it, KI-029): the text belongs to
   --  the application, which translates it itself.
   function Validation_Failed_Message (Inner : Aclida.UTF_8.UTF_8_String) return String_Type
   is (To_String_Type (Inner));

   --  The validator store (ADR-0042 layer 8).  Off: the formal vector of access
   --  values is not in SPARK; the store is declared in the Validator_Store
   --  package of the specification.  A list is copied, changed and copied back.

   function Empty_Validators return Validator_List is
   begin
      return Validator_List (Validator_Store.Vectors.Empty_Vector);
   end Empty_Validators;

   function Count_Of_Validators (List : Validator_List) return Natural is
   begin
      return Natural (Validator_Store.Vectors.Length (Validator_Store.Vectors.Vector (List)));
   end Count_Of_Validators;

   procedure Append_Validator (List : in out Validator_List; Validator : Validator_Function) is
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

   --  Checks each value: the type-level validator, then the instance validators,
   --  in order, and stops at the first failure or raise.  A failure is wrapped as
   --  the validation diagnostic; a raise is reported as Outcome, with a failure
   --  Result so that the value is never read as valid.
   procedure Check_Values
     (Type_Validator : Type_Validator_Access;
      Validators     : Validator_List;
      Values         : Value_Vectors.Vector;
      Result         : out Validation_Result;
      Outcome        : out Aclida.CLI.Callback_Outcome.Outcome)
   is
      Vec : constant Validator_Store.Vectors.Vector := Validator_Store.Vectors.Vector (Validators);
   begin
      Result := Validation_Success;
      Outcome := Aclida.CLI.Callback_Outcome.Success;

      for I in 1 .. Natural (Value_Vectors.Length (Values)) loop
         declare
            Value : constant T := Value_Vectors.Element (Values, I);
         begin
            if Type_Validator /= null then
               begin
                  Result := Type_Validator (Value);
               exception
                  when Error : others =>
                     Outcome := Raised_By (Error);
                     Result := Validation_Failure (Outcome.Exception_Message);
                     return;
               end;

               if Validation_Results.Is_Failure (Result) then
                  Result :=
                    Validation_Failure
                      (Validation_Failed_Message (Text_Of (Seam.Error_Text (Validation_Results.Get_Error (Result)))));
                  return;
               end if;
            end if;

            for J in 1 .. Natural (Validator_Store.Vectors.Length (Vec)) loop
               declare
                  Validator : constant Validator_Function := Validator_Store.Vectors.Element (Vec, J);
               begin
                  Result := Validator (Value);
               exception
                  when Error : others =>
                     Outcome := Raised_By (Error);
                     Result := Validation_Failure (Outcome.Exception_Message);
                     return;
               end;

               if Validation_Results.Is_Failure (Result) then
                  Result :=
                    Validation_Failure
                      (Validation_Failed_Message (Text_Of (Seam.Error_Text (Validation_Results.Get_Error (Result)))));
                  return;
               end if;
            end loop;
         end;
      end loop;
   end Check_Values;

   ---------------------------------------------------------------------------
   --  Float_Argument Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access Float_Argument) return Boolean is
   begin
      return Value_Vectors.Length (Arg.Typed_Values) > 0;
   end Is_Set;

   procedure Add_Text_Within_Limit
     (Arg     : in out Float_Argument;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_String (Arg, Seam.To_UTF_8_Text (Value), Limit, Outcome);
      end if;
   end Add_Text_Within_Limit;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Float_Argument; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Text_Within_Limit (Arg, Value, Aclida.CLI.Ingress.Argv_Limit, Outcome);
   end Add_Value_From_String;

   --  Stores a typed value: the text and raw copy of the argument, then the typed value and its raw octets.
   procedure Store_Typed
     (Arg     : in out Float_Argument;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress
        (Aclida.CLI.Arguments.Argument (Arg), To_String_Type (Text), Raw, Outcome);
      Value_Vectors.Append (Arg.Typed_Values, Parsed);
      Raw_Strings.Append (Arg.Raws, Raw);
   end Store_Typed;

   procedure Store_Typed
     (Arg     : in out Float_Option;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress
        (Aclida.CLI.Arguments.Argument (Arg), To_String_Type (Text), Raw, Outcome);
      Value_Vectors.Append (Arg.Typed_Values, Parsed);
      Raw_Strings.Append (Arg.Raws, Raw);
   end Store_Typed;

   procedure Store_Typed
     (Arg     : in out Float_Environment_Variable;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Arguments.Store_Environment_Ingress (Arg, To_String_Type (Text), Raw, Outcome);
      Value_Vectors.Append (Arg.Typed_Values, Parsed);
      Raw_Strings.Append (Arg.Raws, Raw);
   end Store_Typed;

   --  The value of an argument of Arg's kind, parsed within Limit; Raw is the raw octets the ingress received, and
   --  an empty Raw is a value that is not from the ingress (its text and raw copy are the text Get_Value renders).
   procedure Add_Raw
     (Arg     : in out Float_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       Raw'Length = 0
       or else (if Value'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
                then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)
   is
      use Aclida.Conversion;
      Conv_Result : Long_Float_Results.Result;
   begin
      if not Aclida.CLI.Ingress.Length_OK (Value'Length, Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
         return;
      end if;
      Conv_Result := To_Long_Float (Value);
      if Long_Float_Results.Is_Failure (Conv_Result) then
         Outcome := Aclida.CLI.Types.Validation_Failure (Invalid_Float_Message (Value));
         return;
      end if;

      declare
         Float_Value : constant Long_Float := Long_Float_Results.Get_Value (Conv_Result);
      begin
         if Float_Value < Long_Float (T'First) or else Float_Value > Long_Float (T'Last) then
            Outcome := Aclida.CLI.Types.Validation_Failure (Float_Out_Of_Range_Message (Value, Range_Description));
            return;
         end if;
         Store_Typed (Arg, T (Float_Value), Value, Raw, Outcome);
      end;
   end Add_Raw;

   procedure Add_Value_From_String
     (Arg     : in out Float_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      declare
         Text : constant String := Value;
      begin
         if Text'Length > Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH then
            Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
            return;
         end if;
         --  No ingress: the value received its own text, so the raw value is that text (take the text).
         Add_Raw (Arg, Value, Text, Limit, Outcome);
      end;
   end Add_Value_From_String;

   overriding
   procedure Reset (Arg : in out Float_Argument) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Argument (Arg));
      Value_Vectors.Clear (Arg.Typed_Values);
      Raw_Strings.Clear (Arg.Raws);
   end Reset;

   overriding
   procedure Check_Validators
     (Arg : access Float_Argument; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Check_Values (Arg.Type_Validator, Arg.Validators, Arg.Typed_Values, Result, Outcome);
   end Check_Validators;

   overriding
   function Get_Allowed_Values_Description (Arg : Float_Argument) return String_Type is
      pragma Unreferenced (Arg);
   begin
      return To_String_Type ("[") & Range_Description & To_String_Type ("]");
   end Get_Allowed_Values_Description;

   overriding
   function Get_Default_Value_As_String (Arg : access Float_Argument) return String_Type is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Display_Image (Value_Vectors.First_Element (Arg.Default_Values));
      else
         return Empty_String;
      end if;
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access Float_Argument) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   overriding
   function Get_Default_Value (Arg : access Float_Argument; Index : Positive) return String_Type is
   begin
      return Display_Image (Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index)));
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  Float_Option Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access Float_Option) return Boolean is
   begin
      return Value_Vectors.Length (Arg.Typed_Values) > 0;
   end Is_Set;

   procedure Add_Text_Within_Limit
     (Arg : in out Float_Option; Value : String_Type; Limit : Natural; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_String (Arg, Seam.To_UTF_8_Text (Value), Limit, Outcome);
      end if;
   end Add_Text_Within_Limit;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Float_Option; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Text_Within_Limit (Arg, Value, Aclida.CLI.Ingress.Argv_Limit, Outcome);
   end Add_Value_From_String;

   procedure Add_Raw
     (Arg     : in out Float_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       Raw'Length = 0
       or else (if Value'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
                then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)
   is
      use Aclida.Conversion;
      Conv_Result : Long_Float_Results.Result;
   begin
      if not Aclida.CLI.Ingress.Length_OK (Value'Length, Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
         return;
      end if;
      Conv_Result := To_Long_Float (Value);
      if Long_Float_Results.Is_Failure (Conv_Result) then
         Outcome := Aclida.CLI.Types.Validation_Failure (Invalid_Float_Message (Value));
         return;
      end if;

      declare
         Float_Value : constant Long_Float := Long_Float_Results.Get_Value (Conv_Result);
      begin
         if Float_Value < Long_Float (T'First) or else Float_Value > Long_Float (T'Last) then
            Outcome := Aclida.CLI.Types.Validation_Failure (Float_Out_Of_Range_Message (Value, Range_Description));
            return;
         end if;
         Store_Typed (Arg, T (Float_Value), Value, Raw, Outcome);
      end;
   end Add_Raw;

   procedure Add_Value_From_String
     (Arg     : in out Float_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      declare
         Text : constant String := Value;
      begin
         if Text'Length > Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH then
            Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
            return;
         end if;
         --  No ingress: the value received its own text, so the raw value is that text (take the text).
         Add_Raw (Arg, Value, Text, Limit, Outcome);
      end;
   end Add_Value_From_String;

   overriding
   procedure Reset (Arg : in out Float_Option) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Option (Arg));
      Value_Vectors.Clear (Arg.Typed_Values);
      Raw_Strings.Clear (Arg.Raws);
   end Reset;

   overriding
   procedure Check_Validators
     (Arg : access Float_Option; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Check_Values (Arg.Type_Validator, Arg.Validators, Arg.Typed_Values, Result, Outcome);
   end Check_Validators;

   overriding
   function Get_Allowed_Values_Description (Arg : Float_Option) return String_Type is
      pragma Unreferenced (Arg);
   begin
      return To_String_Type ("[") & Range_Description & To_String_Type ("]");
   end Get_Allowed_Values_Description;

   overriding
   function Get_Default_Value_As_String (Arg : access Float_Option) return String_Type is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Display_Image (Value_Vectors.First_Element (Arg.Default_Values));
      else
         return Empty_String;
      end if;
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access Float_Option) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   overriding
   function Get_Default_Value (Arg : access Float_Option; Index : Positive) return String_Type is
   begin
      return Display_Image (Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index)));
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  Constraint Builder Implementation
   ---------------------------------------------------------------------------

   function Image (Value : T) return String_Type
   is (Display_Image (Value));

   package Float_Typed_Constraints is new
     Aclida.CLI.Validation.Typed_Constraints
       (T               => T,
        Image           => Image,
        Has_Typed_Value => Has_Typed_Value,
        Get_Typed_Value => Get_Typed_Value);

   function Constraints (Option_Instance : Argument_Access) return Constraint_Builder is
   begin
      return Constraint_Builder'(Option_Ref => Option_Instance);
   end Constraints;

   function Less_Than
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return Float_Typed_Constraints.Make_Less_Than_Condition (Option_Instance => Self.Option_Ref, Value => Value);
   end Less_Than;

   function Less_Or_Equal
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return Float_Typed_Constraints.Make_Less_Or_Equal_Condition (Option_Instance => Self.Option_Ref, Value => Value);
   end Less_Or_Equal;

   function Greater_Than
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return Float_Typed_Constraints.Make_Greater_Than_Condition (Option_Instance => Self.Option_Ref, Value => Value);
   end Greater_Than;

   function Greater_Or_Equal
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        Float_Typed_Constraints.Make_Greater_Or_Equal_Condition (Option_Instance => Self.Option_Ref, Value => Value);
   end Greater_Or_Equal;

   function Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return Float_Typed_Constraints.Make_Equals_Condition (Option_Instance => Self.Option_Ref, Value => Value);
   end Equals;

   function Not_Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return Float_Typed_Constraints.Make_Not_Equals_Condition (Option_Instance => Self.Option_Ref, Value => Value);
   end Not_Equals;

   function In_Range
     (Self : Constraint_Builder; Min_Value : T; Max_Value : T)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return
        Float_Typed_Constraints.Make_In_Range_Condition
          (Option_Instance => Self.Option_Ref, Min_Value => Min_Value, Max_Value => Max_Value);
   end In_Range;

   ---------------------------------------------------------------------------
   --  Strongly-Typed Constraint Helpers Implementation
   ---------------------------------------------------------------------------

   function When_Less_Than_Requires
     (Option_Instance : Argument_Access; Threshold : T; Required_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Less_Than (Threshold),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Less_Than_Requires;

   function When_Less_Than_Forbids
     (Option_Instance : Argument_Access; Threshold : T; Forbidden_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Less_Than (Threshold),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Less_Than_Forbids;

   function When_Greater_Than_Requires
     (Option_Instance : Argument_Access; Threshold : T; Required_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Greater_Than (Threshold),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Greater_Than_Requires;

   function When_Greater_Than_Forbids
     (Option_Instance : Argument_Access; Threshold : T; Forbidden_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).Greater_Than (Threshold),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Greater_Than_Forbids;

   function When_In_Range_Requires
     (Option_Instance : Argument_Access; Min_Value : T; Max_Value : T; Required_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).In_Range (Min_Value, Max_Value),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_In_Range_Requires;

   function When_In_Range_Forbids
     (Option_Instance : Argument_Access; Min_Value : T; Max_Value : T; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Conditions;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Present (Option_Instance) and Constraints (Option_Instance).In_Range (Min_Value, Max_Value),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_In_Range_Forbids;

   ---------------------------------------------------------------------------
   --  Float_Environment_Variable Bodies  @relation(FUNC-ENV-002)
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
      Result : constant Argument_Access := new Float_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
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
      Default         : T) return Argument_Access
   is
      Result : constant Argument_Access := new Float_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Value_Vectors.Append (Float_Environment_Variable (Result.all).Default_Values, Default);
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
      Result : constant Argument_Access := new Float_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Float_Environment_Variable (Result.all).Default_Values := Defaults;
      return Result;
   end Create_Environment_Variable;

   overriding
   function Is_Set (Arg : access Float_Environment_Variable) return Boolean is
   begin
      return not Value_Vectors.Is_Empty (Arg.Typed_Values);
   end Is_Set;

   procedure Add_Text_Within_Limit
     (Arg     : in out Float_Environment_Variable;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_String (Arg, Seam.To_UTF_8_Text (Value), Limit, Outcome);
      end if;
   end Add_Text_Within_Limit;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Float_Environment_Variable; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Text_Within_Limit (Arg, Value, Aclida.CLI.Ingress.Argv_Limit, Outcome);
   end Add_Value_From_String;

   procedure Add_Raw
     (Arg     : in out Float_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       Raw'Length = 0
       or else (if Value'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
                then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)
   is
      use Aclida.Conversion;
      Conv_Result : Long_Float_Results.Result;
   begin
      if not Aclida.CLI.Ingress.Length_OK (Value'Length, Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
         return;
      end if;
      Conv_Result := To_Long_Float (Value);
      if Long_Float_Results.Is_Failure (Conv_Result) then
         Outcome := Aclida.CLI.Types.Validation_Failure (Invalid_Float_Message (Value));
         return;
      end if;

      declare
         Float_Value : constant Long_Float := Long_Float_Results.Get_Value (Conv_Result);
      begin
         if Float_Value < Long_Float (T'First) or else Float_Value > Long_Float (T'Last) then
            Outcome := Aclida.CLI.Types.Validation_Failure (Float_Out_Of_Range_Message (Value, Range_Description));
            return;
         end if;
         Store_Typed (Arg, T (Float_Value), Value, Raw, Outcome);
      end;
   end Add_Raw;

   procedure Add_Value_From_String
     (Arg     : in out Float_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      declare
         Text : constant String := Value;
      begin
         if Text'Length > Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH then
            Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
            return;
         end if;
         --  No ingress: the value received its own text, so the raw value is that text (take the text).
         Add_Raw (Arg, Value, Text, Limit, Outcome);
      end;
   end Add_Value_From_String;

   overriding
   procedure Reset (Arg : in out Float_Environment_Variable) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Environment_Variable (Arg));
      Arg.Typed_Values := Value_Vectors.Empty_Vector;
      Arg.Raws := Raw_Strings.Empty_Vector;
   --  Default_Values are declaration data: a per-run reset keeps them (KI-009)
   end Reset;

   overriding
   procedure Check_Validators
     (Arg     : access Float_Environment_Variable;
      Result  : out Validation_Result;
      Outcome : out Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Check_Values (Arg.Type_Validator, Arg.Validators, Arg.Typed_Values, Result, Outcome);
   end Check_Validators;

   overriding
   function Get_Allowed_Values_Description (Arg : Float_Environment_Variable) return String_Type is
      pragma Unreferenced (Arg);
   begin
      return To_String_Type ("[") & Range_Description & To_String_Type ("]");
   end Get_Allowed_Values_Description;

   overriding
   function Get_Default_Value_As_String (Arg : access Float_Environment_Variable) return String_Type is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Display_Image (Value_Vectors.First_Element (Arg.Default_Values));
      else
         return Empty_String;
      end if;
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access Float_Environment_Variable) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   overriding
   function Get_Default_Value (Arg : access Float_Environment_Variable; Index : Positive) return String_Type is
   begin
      return Display_Image (Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index)));
   end Get_Default_Value;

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
      Implicit_Value      : T;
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
           Allow_Empty_Env     => Allow_Empty_Env,
           Default_Hint        => Default_Hint);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => 1);
   begin
      Aclida.Containers.String_Vectors.Append (Images, Implicit_Image (Implicit_Value));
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
      Implicit_Value      : T;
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
      Default             : T) return Argument_Access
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
      Aclida.Containers.String_Vectors.Append (Images, Implicit_Image (Implicit_Value));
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
           Allow_Empty_Env     => Allow_Empty_Env,
           Default_Hint        => Default_Hint);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => Value_Vectors.Length (Implicit_Values));
   begin
      for V of Implicit_Values loop
         Aclida.Containers.String_Vectors.Append (Images, Implicit_Image (V));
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
      for V of Implicit_Values loop
         Aclida.Containers.String_Vectors.Append (Images, Implicit_Image (V));
      end loop;
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   ---------------------------------------------------------------------------
   --  Typed-Value Introspection (ADR-0033 §5)  @relation(FUNC-HELP-007)
   ---------------------------------------------------------------------------

   --  The facts shared by the three entity types: the bounds in the help's
   --  "[lo .. hi]" form (Display_Image), T'Digits, the validators.
   function Float_Type_Info
     (Validators : Validator_List; Type_Validator : Type_Validator_Access) return Aclida.CLI.Arguments.Type_Info
   is ((Kind               => Aclida.CLI.Arguments.Kind_Float,
        Minimum            => Display_Image (T'First),
        Maximum            => Display_Image (T'Last),
        Float_Digits       => T'Digits,
        Validator_Count    => Count_Of_Validators (Validators),
        Has_Type_Validator => Type_Validator /= null,
        others             => <>));

   overriding
   function Get_Type_Info (Arg : Float_Argument) return Aclida.CLI.Arguments.Type_Info
   is (Float_Type_Info (Arg.Validators, Arg.Type_Validator));

   overriding
   function Get_Type_Info (Arg : Float_Option) return Aclida.CLI.Arguments.Type_Info
   is (Float_Type_Info (Arg.Validators, Arg.Type_Validator));

   overriding
   function Get_Type_Info (Arg : Float_Environment_Variable) return Aclida.CLI.Arguments.Type_Info
   is (Float_Type_Info (Arg.Validators, Arg.Type_Validator));

   --  Whether Arg is an argument, an option or an environment variable of this type: the three kinds Raws_Of serves.
   function Is_Raw_Holder (Arg : Argument_Access) return Boolean
   is (Arg.all in Float_Argument'Class
       or else Arg.all in Float_Option'Class
       or else Arg.all in Float_Environment_Variable'Class);

   --  The raw octets of the typed values of Arg, which is one of the three kinds (Is_Raw_Holder).
   function Raws_Of (Arg : Argument_Access) return Raw_Strings.Vector with Pre => Is_Raw_Holder (Arg) is
   begin
      if Arg.all in Float_Argument'Class then
         return Float_Argument'Class (Arg.all).Raws;
      elsif Arg.all in Float_Option'Class then
         return Float_Option'Class (Arg.all).Raws;
      else
         return Float_Environment_Variable'Class (Arg.all).Raws;
      end if;
   end Raws_Of;

   function Get_Raw_Value_At (Arg : Argument_Access; Index : Positive) return String is
      --  1 <= Index <= Value_Count (Arg) implies a holder: Value_Count is 0 outside the three kinds.
      Raws : constant Raw_Strings.Vector := Raws_Of (Arg);
   begin
      if Index <= Natural (Raw_Strings.Length (Raws)) then
         return Aclida.CLI.Stored_String_Vectors.Rebase (Raw_Strings.Element (Raws, Index));
      end if;
      --  Not stored: the value is a default, whose raw value is the text its Get_Default_Value renders.
      if Index <= Aclida.CLI.Arguments.Default_Count (Arg) then
         return
           Aclida.CLI.Stored_String_Vectors.Rebase (To_UTF_8 (Aclida.CLI.Arguments.Get_Default_Value (Arg, Index)));
      end if;
      return "";
   end Get_Raw_Value_At;

   function Get_Raw_Value (Arg : Argument_Access) return String is
   begin
      return Get_Raw_Value_At (Arg, 1);
   end Get_Raw_Value;

   function Get_Raw_Values (Arg : Argument_Access) return Aclida.CLI.Native_Vectors.Vector is
      Result : Aclida.CLI.Native_Vectors.Vector := Aclida.CLI.Native_Vectors.Empty_Vector;
   begin
      --  A handle of another kind has no raw values: the loop below must not reach Raws_Of.
      if not Is_Raw_Holder (Arg) then
         return Result;
      end if;
      for I in 1 .. Value_Count (Arg) loop
         pragma Loop_Invariant (Aclida.CLI.Native_Vectors.Length (Result) = Ada.Containers.Count_Type (I - 1));
         pragma
           Loop_Invariant
             (for all J in 1 .. I - 1 => Aclida.CLI.Native_Vectors.Element (Result, J) = Get_Raw_Value_At (Arg, J));
         Aclida.CLI.Native_Vectors.Append (Result, Get_Raw_Value_At (Arg, I));
      end loop;
      return Result;
   end Get_Raw_Values;

   procedure Add_Ingress_Within_Limit
     (Arg     : in out Float_Argument;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Raw (Arg, Seam.To_UTF_8_Text (Value), Raw, Limit, Outcome);
      end if;
   end Add_Ingress_Within_Limit;

   overriding
   procedure Add_Value_From_Ingress
     (Arg : in out Float_Argument; Value : String_Type; Raw : String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
   begin
      Add_Ingress_Within_Limit (Arg, Value, Raw, Aclida.CLI.Ingress.Argv_Limit, Outcome);
   end Add_Value_From_Ingress;

   procedure Add_Ingress_Within_Limit
     (Arg     : in out Float_Option;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Raw (Arg, Seam.To_UTF_8_Text (Value), Raw, Limit, Outcome);
      end if;
   end Add_Ingress_Within_Limit;

   overriding
   procedure Add_Value_From_Ingress
     (Arg : in out Float_Option; Value : String_Type; Raw : String; Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Ingress_Within_Limit (Arg, Value, Raw, Aclida.CLI.Ingress.Argv_Limit, Outcome);
   end Add_Value_From_Ingress;

   procedure Add_Ingress_Within_Limit
     (Arg     : in out Float_Environment_Variable;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Raw (Arg, Seam.To_UTF_8_Text (Value), Raw, Limit, Outcome);
      end if;
   end Add_Ingress_Within_Limit;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Float_Environment_Variable;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Ingress_Within_Limit (Arg, Value, Raw, Aclida.CLI.Ingress.Argv_Limit, Outcome);
   end Add_Value_From_Ingress;

end Aclida.CLI.Types.Constrained.Floats;
