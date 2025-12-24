-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Modular - Modular Type Arguments (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Aclida.Conversion;

package body Aclida.CLI.Types.Constrained.Modular with SPARK_Mode is

   --  Internal: Apply all validators (Type_Validator + instance validators)
   function Apply_Validators
     (Holder : Modular_Holder;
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
      Required    : Boolean := True) return Modular_Holder
   is
      Holder : Modular_Holder (Value_Capacity => Default_Value_Capacity);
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
      Default     : T) return Modular_Holder
   is
      Holder : Modular_Holder := Create_Argument (Name, Description, Required);
   begin
      Value_Vectors.Append (Holder.Values, Default);
      return Holder;
   end Create_Argument;

   function Create_Option
     (Long_Name   : String;
      Short_Name  : Character := Character'Val (0);
      Description : String := "";
      Required    : Boolean := False) return Modular_Holder
   is
      Holder : Modular_Holder (Value_Capacity => Default_Value_Capacity);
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
      Default     : T) return Modular_Holder
   is
      Holder : Modular_Holder := Create_Option (Long_Name, Short_Name, Description, Required);
   begin
      Value_Vectors.Append (Holder.Values, Default);
      return Holder;
   end Create_Option;

   ---------------------------------------------------------------------------
   --  Value Access
   ---------------------------------------------------------------------------

   function Has_Value (Holder : Modular_Holder) return Boolean is
   begin
      return not Value_Vectors.Is_Empty (Holder.Values);
   end Has_Value;

   function Value_Count (Holder : Modular_Holder) return Natural is
   begin
      return Natural (Value_Vectors.Length (Holder.Values));
   end Value_Count;

   function Get_Value (Holder : Modular_Holder) return T is
   begin
      return Value_Vectors.Element (Holder.Values, 1);
   end Get_Value;

   function Get_Values (Holder : Modular_Holder) return Value_Vector is
   begin
      return Holder.Values;
   end Get_Values;

   function Get_Value_At (Holder : Modular_Holder; Index : Positive) return T is
   begin
      return Value_Vectors.Element (Holder.Values, Index);
   end Get_Value_At;

   ---------------------------------------------------------------------------
   --  Validation and Parsing
   ---------------------------------------------------------------------------

   function Parse (Holder : Modular_Holder; Input : String) return Parse_Result is
      use Aclida.Conversion;
      Conv_Result : constant Long_Long_Integer_Results.Result :=
        To_Long_Long_Integer (Input);
   begin
      --  Check if conversion succeeded
      if Long_Long_Integer_Results.Is_Failure (Conv_Result) then
         return Modular_Parse_Results.Failure
           ("Invalid modular value: '" & Input & "'. " &
            Aclida.Errors.Get_Message (Long_Long_Integer_Results.Get_Error (Conv_Result)));
      end if;

      --  Get the integer value and check range
      declare
         Int_Value : constant Long_Long_Integer :=
           Long_Long_Integer_Results.Get_Value (Conv_Result);
      begin
         --  Check for negative values (modular types are unsigned)
         if Int_Value < 0 then
            return Modular_Parse_Results.Failure
              ("Value must be non-negative: '" & Input & "'. " &
               "Expected value in range " & Range_Description);
         end if;

         --  Check if value is within the modular type's range
         --  T'Last gives us the maximum value (Modulus - 1)
         if Int_Value > Long_Long_Integer (T'Last) then
            return Modular_Parse_Results.Failure
              ("Value out of range: '" & Input & "'. " &
               "Expected value in range " & Range_Description);
         end if;

         --  Convert to target type
         declare
            Parsed_Value : constant T := T (Int_Value);
            Val_Result : constant Validation_Result := Apply_Validators (Holder, Parsed_Value);
         begin
            if Validation_Results.Is_Failure (Val_Result) then
               return Modular_Parse_Results.Failure
                 (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Val_Result)));
            end if;

            return Modular_Parse_Results.Success (Parsed_Value);
         end;
      end;
   end Parse;

   function Validate (Holder : Modular_Holder; Value : T) return Validation_Result is
   begin
      return Apply_Validators (Holder, Value);
   end Validate;

   ---------------------------------------------------------------------------
   --  Value Manipulation
   ---------------------------------------------------------------------------

   procedure Add_Value
     (Holder : in out Modular_Holder;
      Input  : String;
      Result : out Parse_Result)
   is
      Parse_Res : constant Parse_Result := Parse (Holder, Input);
   begin
      Result := Parse_Res;
      if Modular_Parse_Results.Is_Success (Parse_Res) then
         Value_Vectors.Append (Holder.Values, Modular_Parse_Results.Get_Value (Parse_Res));
      end if;
   end Add_Value;

   procedure Add_Value
     (Holder : in out Modular_Holder;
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

   procedure Clear_Values (Holder : in out Modular_Holder) is
   begin
      Value_Vectors.Clear (Holder.Values);
   end Clear_Values;

   ---------------------------------------------------------------------------
   --  Custom Validator Registration
   ---------------------------------------------------------------------------

   procedure Add_Validator
     (Holder    : in out Modular_Holder;
      Validator : not null Validator_Function)
   is
   begin
      if Holder.Validator_Count < Max_Validators then
         Holder.Validator_Count := Holder.Validator_Count + 1;
         Holder.Validators (Holder.Validator_Count) := Validator;
      end if;
   end Add_Validator;

   procedure Set_Type_Validator
     (Holder    : in out Modular_Holder;
      Validator : Type_Validator_Access)
   is
   begin
      Holder.Type_Validator := Validator;
   end Set_Type_Validator;

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   function Get_Name (Holder : Modular_Holder) return String is
   begin
      return Holder.Name (1 .. Holder.Name_Length);
   end Get_Name;

   function Get_Description (Holder : Modular_Holder) return String is
   begin
      return Holder.Description (1 .. Holder.Description_Len);
   end Get_Description;

   function Is_Required (Holder : Modular_Holder) return Boolean is
   begin
      return Holder.Required;
   end Is_Required;

   function Get_Short_Name (Holder : Modular_Holder) return Character is
   begin
      return Holder.Short_Name;
   end Get_Short_Name;

   function Is_Option (Holder : Modular_Holder) return Boolean is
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

end Aclida.CLI.Types.Constrained.Modular;
