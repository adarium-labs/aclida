-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations - Enumeration Type Arguments (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Handling;

package body Aclida.CLI.Types.Constrained.Enumerations with SPARK_Mode is

   --  Internal: Apply all validators (Type_Validator + instance validators)
   function Apply_Validators
     (Holder : Enum_Holder;
      Value  : T) return Validation_Result
   is
      Result : Validation_Result;
   begin
      --  First apply the type-level validator if set
      if Holder.Type_Validator /= null then
         Result := Holder.Type_Validator (Value);
         if Validation_Results.Is_Failure (Result) then
            return Result;
         end if;
      end if;

      --  Then apply instance validators in order
      for I in 1 .. Holder.Validator_Count loop
         if Holder.Validators (I) /= null then
            Result := Holder.Validators (I) (Value);
            if Validation_Results.Is_Failure (Result) then
               return Result;
            end if;
         end if;
      end loop;

      return Validation_Success;
   end Apply_Validators;

   ---------------------------------------------------------------------------
   --  Argument/Option Creation
   ---------------------------------------------------------------------------

   function Create_Argument
     (Name        : String;
      Description : String := "";
      Required    : Boolean := True) return Enum_Holder
   is
      Holder : Enum_Holder (Value_Capacity => Default_Value_Capacity);
      Name_Len : constant Natural := Natural'Min (Name'Length, Max_Name_Length);
      Desc_Len : constant Natural := Natural'Min (Description'Length, Max_Description_Length);
   begin
      Holder.Name (1 .. Name_Len) := Name (Name'First .. Name'First + Name_Len - 1);
      Holder.Name_Length := Name_Len;
      Holder.Description (1 .. Desc_Len) := Description (Description'First .. Description'First + Desc_Len - 1);
      Holder.Description_Len := Desc_Len;
      Holder.Is_Opt := False;
      Holder.Required := Required;
      return Holder;
   end Create_Argument;

   function Create_Argument
     (Name        : String;
      Description : String := "";
      Required    : Boolean := True;
      Default     : T) return Enum_Holder
   is
      Holder : Enum_Holder := Create_Argument (Name, Description, Required);
   begin
      Value_Vectors.Append (Holder.Values, Default);
      return Holder;
   end Create_Argument;

   function Create_Option
     (Long_Name   : String;
      Short_Name  : Character := Character'Val (0);
      Description : String := "";
      Required    : Boolean := False) return Enum_Holder
   is
      Holder : Enum_Holder (Value_Capacity => Default_Value_Capacity);
      Name_Len : constant Natural := Natural'Min (Long_Name'Length, Max_Name_Length);
      Desc_Len : constant Natural := Natural'Min (Description'Length, Max_Description_Length);
   begin
      Holder.Name (1 .. Name_Len) := Long_Name (Long_Name'First .. Long_Name'First + Name_Len - 1);
      Holder.Name_Length := Name_Len;
      Holder.Description (1 .. Desc_Len) := Description (Description'First .. Description'First + Desc_Len - 1);
      Holder.Description_Len := Desc_Len;
      Holder.Short_Name := Short_Name;
      Holder.Is_Opt := True;
      Holder.Required := Required;
      return Holder;
   end Create_Option;

   function Create_Option
     (Long_Name   : String;
      Short_Name  : Character := Character'Val (0);
      Description : String := "";
      Required    : Boolean := False;
      Default     : T) return Enum_Holder
   is
      Holder : Enum_Holder := Create_Option (Long_Name, Short_Name, Description, Required);
   begin
      Value_Vectors.Append (Holder.Values, Default);
      return Holder;
   end Create_Option;

   ---------------------------------------------------------------------------
   --  Value Access
   ---------------------------------------------------------------------------

   function Has_Value (Holder : Enum_Holder) return Boolean is
   begin
      return not Value_Vectors.Is_Empty (Holder.Values);
   end Has_Value;

   function Value_Count (Holder : Enum_Holder) return Natural is
   begin
      return Natural (Value_Vectors.Length (Holder.Values));
   end Value_Count;

   function Get_Value (Holder : Enum_Holder) return T is
   begin
      return Value_Vectors.Element (Holder.Values, 1);
   end Get_Value;

   function Get_Values (Holder : Enum_Holder) return Value_Vector is
   begin
      return Holder.Values;
   end Get_Values;

   function Get_Value_At (Holder : Enum_Holder; Index : Positive) return T is
   begin
      return Value_Vectors.Element (Holder.Values, Index);
   end Get_Value_At;

   ---------------------------------------------------------------------------
   --  Validation and Parsing
   ---------------------------------------------------------------------------

   function Parse (Holder : Enum_Holder; Input : String) return Parse_Result is
      Parsed_Value : T;
   begin
      --  Use T'Value for string-to-enum conversion
      --  T'Value is case-insensitive in Ada
      begin
         Parsed_Value := T'Value (Input);
      exception
         when Constraint_Error =>
            return Enum_Parse_Results.Failure
              ("Invalid enumeration value: '" & Input & "'. " &
               "Valid values are: " & Valid_Values_Description);
      end;

      --  Now apply custom validators
      declare
         Val_Result : constant Validation_Result := Apply_Validators (Holder, Parsed_Value);
      begin
         if Validation_Results.Is_Failure (Val_Result) then
            return Enum_Parse_Results.Failure
              (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Val_Result)));
         end if;
      end;

      return Enum_Parse_Results.Success (Parsed_Value);
   end Parse;

   function Validate (Holder : Enum_Holder; Value : T) return Validation_Result is
   begin
      return Apply_Validators (Holder, Value);
   end Validate;

   ---------------------------------------------------------------------------
   --  Value Manipulation
   ---------------------------------------------------------------------------

   procedure Add_Value
     (Holder : in out Enum_Holder;
      Input  : String;
      Result : out Parse_Result)
   is
      Parse_Res : constant Parse_Result := Parse (Holder, Input);
   begin
      Result := Parse_Res;
      if Enum_Parse_Results.Is_Success (Parse_Res) then
         Value_Vectors.Append (Holder.Values, Enum_Parse_Results.Get_Value (Parse_Res));
      end if;
   end Add_Value;

   procedure Add_Value
     (Holder : in out Enum_Holder;
      Value  : T;
      Result : out Validation_Result)
   is
      Val_Res : constant Validation_Result := Apply_Validators (Holder, Value);
   begin
      Result := Val_Res;
      if Validation_Results.Is_Success (Val_Res) then
         Value_Vectors.Append (Holder.Values, Value);
      end if;
   end Add_Value;

   procedure Clear_Values (Holder : in out Enum_Holder) is
   begin
      Value_Vectors.Clear (Holder.Values);
   end Clear_Values;

   ---------------------------------------------------------------------------
   --  Custom Validator Registration
   ---------------------------------------------------------------------------

   procedure Add_Validator
     (Holder    : in out Enum_Holder;
      Validator : not null Validator_Function)
   is
   begin
      if Holder.Validator_Count < Max_Validators then
         Holder.Validator_Count := Holder.Validator_Count + 1;
         Holder.Validators (Holder.Validator_Count) := Validator;
      end if;
   end Add_Validator;

   procedure Set_Type_Validator
     (Holder    : in out Enum_Holder;
      Validator : Type_Validator_Access)
   is
   begin
      Holder.Type_Validator := Validator;
   end Set_Type_Validator;

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   function Get_Name (Holder : Enum_Holder) return String is
   begin
      return Holder.Name (1 .. Holder.Name_Length);
   end Get_Name;

   function Get_Description (Holder : Enum_Holder) return String is
   begin
      return Holder.Description (1 .. Holder.Description_Len);
   end Get_Description;

   function Is_Required (Holder : Enum_Holder) return Boolean is
   begin
      return Holder.Required;
   end Is_Required;

   function Get_Short_Name (Holder : Enum_Holder) return Character is
   begin
      return Holder.Short_Name;
   end Get_Short_Name;

   function Is_Option (Holder : Enum_Holder) return Boolean is
   begin
      return Holder.Is_Opt;
   end Is_Option;

   ---------------------------------------------------------------------------
   --  Enumeration Information
   ---------------------------------------------------------------------------

   function Valid_Values_Description return String is
      --  Build a comma-separated list of valid enumeration values
      --  Using a simple string concatenation approach

      --  Calculate maximum possible length
      --  Each enum value: max ~64 chars for identifier + ", " separator
      Max_Enum_Values : constant := 256;  --  Conservative max
      Max_Result_Length : constant := Max_Enum_Values * 68;

      Result : String (1 .. Max_Result_Length);
      Pos    : Natural := 0;
      First  : Boolean := True;
   begin
      for E in T'First .. T'Last loop
         declare
            Img : constant String := T'Image (E);
            --  Convert to lowercase for user-friendly display
            Lower_Img : String := Img;
         begin
            for I in Lower_Img'Range loop
               Lower_Img (I) := Ada.Characters.Handling.To_Lower (Lower_Img (I));
            end loop;

            if not First then
               --  Add separator
               if Pos + 2 <= Max_Result_Length then
                  Result (Pos + 1 .. Pos + 2) := ", ";
                  Pos := Pos + 2;
               end if;
            end if;

            --  Add enum value
            if Pos + Lower_Img'Length <= Max_Result_Length then
               Result (Pos + 1 .. Pos + Lower_Img'Length) := Lower_Img;
               Pos := Pos + Lower_Img'Length;
            end if;

            First := False;
         end;
      end loop;

      return Result (1 .. Pos);
   end Valid_Values_Description;

end Aclida.CLI.Types.Constrained.Enumerations;
