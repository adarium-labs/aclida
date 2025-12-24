-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Fixed_Point - Fixed-Point Type Arguments (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Aclida.Conversion;

package body Aclida.CLI.Types.Constrained.Fixed_Point with SPARK_Mode is

   --  Instantiate Vaton's generic fixed-point converter for our type
   package Fixed_Conv is new Aclida.Conversion.Fixed_Point_Conversion
     (Fixed_Type => T);

   --  Internal: Apply all validators (Type_Validator + instance validators)
   function Apply_Validators
     (Holder : Fixed_Holder;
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
      Required    : Boolean := True) return Fixed_Holder
   is
      Holder : Fixed_Holder (Value_Capacity => Default_Value_Capacity);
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
      Default     : T) return Fixed_Holder
   is
      Holder : Fixed_Holder := Create_Argument (Name, Description, Required);
   begin
      Value_Vectors.Append (Holder.Values, Default);
      return Holder;
   end Create_Argument;

   function Create_Option
     (Long_Name   : String;
      Short_Name  : Character := Character'Val (0);
      Description : String := "";
      Required    : Boolean := False) return Fixed_Holder
   is
      Holder : Fixed_Holder (Value_Capacity => Default_Value_Capacity);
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
      Default     : T) return Fixed_Holder
   is
      Holder : Fixed_Holder := Create_Option (Long_Name, Short_Name, Description, Required);
   begin
      Value_Vectors.Append (Holder.Values, Default);
      return Holder;
   end Create_Option;

   ---------------------------------------------------------------------------
   --  Value Access
   ---------------------------------------------------------------------------

   function Has_Value (Holder : Fixed_Holder) return Boolean is
   begin
      return not Value_Vectors.Is_Empty (Holder.Values);
   end Has_Value;

   function Value_Count (Holder : Fixed_Holder) return Natural is
   begin
      return Natural (Value_Vectors.Length (Holder.Values));
   end Value_Count;

   function Get_Value (Holder : Fixed_Holder) return T is
   begin
      return Value_Vectors.Element (Holder.Values, 1);
   end Get_Value;

   function Get_Values (Holder : Fixed_Holder) return Value_Vector is
   begin
      return Holder.Values;
   end Get_Values;

   function Get_Value_At (Holder : Fixed_Holder; Index : Positive) return T is
   begin
      return Value_Vectors.Element (Holder.Values, Index);
   end Get_Value_At;

   ---------------------------------------------------------------------------
   --  Validation and Parsing
   ---------------------------------------------------------------------------

   function Parse (Holder : Fixed_Holder; Input : String) return Parse_Result is
      Conv_Result : constant Fixed_Conv.Fixed_Results.Result :=
        Fixed_Conv.To_Fixed (Input);
   begin
      --  Check if conversion succeeded
      if Fixed_Conv.Fixed_Results.Is_Failure (Conv_Result) then
         return Fixed_Parse_Results.Failure
           ("Invalid fixed-point value: '" & Input & "'. " &
            Aclida.Errors.Get_Message (Fixed_Conv.Fixed_Results.Get_Error (Conv_Result)));
      end if;

      --  Value is already range-checked by Fixed_Point_Conversion
      declare
         Parsed_Value : constant T := Fixed_Conv.Fixed_Results.Get_Value (Conv_Result);
         Val_Result : constant Validation_Result := Apply_Validators (Holder, Parsed_Value);
      begin
         if Validation_Results.Is_Failure (Val_Result) then
            return Fixed_Parse_Results.Failure
              (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Val_Result)));
         end if;

         return Fixed_Parse_Results.Success (Parsed_Value);
      end;
   end Parse;

   function Validate (Holder : Fixed_Holder; Value : T) return Validation_Result is
   begin
      return Apply_Validators (Holder, Value);
   end Validate;

   ---------------------------------------------------------------------------
   --  Value Manipulation
   ---------------------------------------------------------------------------

   procedure Add_Value
     (Holder : in out Fixed_Holder;
      Input  : String;
      Result : out Parse_Result)
   is
      Parse_Res : constant Parse_Result := Parse (Holder, Input);
   begin
      Result := Parse_Res;
      if Fixed_Parse_Results.Is_Success (Parse_Res) then
         Value_Vectors.Append (Holder.Values, Fixed_Parse_Results.Get_Value (Parse_Res));
      end if;
   end Add_Value;

   procedure Add_Value
     (Holder : in out Fixed_Holder;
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

   procedure Clear_Values (Holder : in out Fixed_Holder) is
   begin
      Value_Vectors.Clear (Holder.Values);
   end Clear_Values;

   ---------------------------------------------------------------------------
   --  Custom Validator Registration
   ---------------------------------------------------------------------------

   procedure Add_Validator
     (Holder    : in out Fixed_Holder;
      Validator : not null Validator_Function)
   is
   begin
      if Holder.Validator_Count < Max_Validators then
         Holder.Validator_Count := Holder.Validator_Count + 1;
         Holder.Validators (Holder.Validator_Count) := Validator;
      end if;
   end Add_Validator;

   procedure Set_Type_Validator
     (Holder    : in out Fixed_Holder;
      Validator : Type_Validator_Access)
   is
   begin
      Holder.Type_Validator := Validator;
   end Set_Type_Validator;

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   function Get_Name (Holder : Fixed_Holder) return String is
   begin
      return Holder.Name (1 .. Holder.Name_Length);
   end Get_Name;

   function Get_Description (Holder : Fixed_Holder) return String is
   begin
      return Holder.Description (1 .. Holder.Description_Len);
   end Get_Description;

   function Is_Required (Holder : Fixed_Holder) return Boolean is
   begin
      return Holder.Required;
   end Is_Required;

   function Get_Short_Name (Holder : Fixed_Holder) return Character is
   begin
      return Holder.Short_Name;
   end Get_Short_Name;

   function Is_Option (Holder : Fixed_Holder) return Boolean is
   begin
      return Holder.Is_Opt;
   end Is_Option;

   ---------------------------------------------------------------------------
   --  Range Information
   ---------------------------------------------------------------------------

   function Range_Description return String is
      First_Img : constant String := T'First'Image;
      Last_Img  : constant String := T'Last'Image;
   begin
      --  Trim leading space from 'Image for positive numbers
      if First_Img (First_Img'First) = ' ' then
         if Last_Img (Last_Img'First) = ' ' then
            return First_Img (First_Img'First + 1 .. First_Img'Last) &
                   " .. " &
                   Last_Img (Last_Img'First + 1 .. Last_Img'Last);
         else
            return First_Img (First_Img'First + 1 .. First_Img'Last) &
                   " .. " & Last_Img;
         end if;
      else
         if Last_Img (Last_Img'First) = ' ' then
            return First_Img & " .. " &
                   Last_Img (Last_Img'First + 1 .. Last_Img'Last);
         else
            return First_Img & " .. " & Last_Img;
         end if;
      end if;
   end Range_Description;

end Aclida.CLI.Types.Constrained.Fixed_Point;
