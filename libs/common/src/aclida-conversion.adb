-------------------------------------------------------------------------------
--  Aclida.Conversion - Type-Safe Numeric String Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with String_Types; use String_Types;
with Vaton;

package body Aclida.Conversion
  with SPARK_Mode
is

   use type Vaton.Number_Kind;

   ---------------------------------------------------------------------------
   --  Internal Helper: Parse String to Vaton.Number
   ---------------------------------------------------------------------------

   --  Parses a Standard.String into a Vaton.Number
   --  Returns NaN kind if parsing fails
   function Parse_String (Source : String_Type) return Vaton.Number is
      --  Bridge String_Type to Vaton by encoding to UTF-8 bytes. Numeric
      --  literals are ASCII, so UTF-8 is byte-identical to Latin-1 for
      --  every valid numeric input.
      Bytes   : constant String := As_UTF_8 (Source);
      Pieces  : Vaton.Number_Pieces;
      Success : Boolean;
   begin
      --  Handle empty string
      if Bytes'Length = 0 then
         return (Kind => Vaton.NaN);
      end if;

      --  Append each byte from the encoded string
      for I in Bytes'Range loop
         declare
            --  Convert Character to Wide_Character for Vaton API
            Wide_Char : constant Wide_Character := Wide_Character'Val (Character'Pos (Bytes (I)));
         begin
            Vaton.Append (Pieces, Wide_Char, Success);

            if not Success then
               return (Kind => Vaton.NaN);
            end if;
         end;
      end loop;

      --  Convert to final number (To_Number handles validation internally)
      return Vaton.To_Number (Pieces);
   end Parse_String;

   ---------------------------------------------------------------------------
   --  Integer Conversion Functions
   ---------------------------------------------------------------------------

   function To_Integer (Source : String_Type) return Integer_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         return Integer_Results.Success (Num.Integer);
      elsif Num.Kind = Vaton.NaN then
         return Integer_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      else
         --  Number parsed but is too large/small for Integer
         --  or is a floating-point value
         return
           Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Value out of Integer range or not an integer: '") & Source & To_String_Type ("'")));
      end if;
   end To_Integer;

   function To_Long_Integer (Source : String_Type) return Long_Integer_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         --  Integer fits in Long_Integer
         return Long_Integer_Results.Success (Long_Integer (Num.Integer));
      elsif Num.Kind = Vaton.Long_Integer then
         return Long_Integer_Results.Success (Num.Long_Integer);
      elsif Num.Kind = Vaton.NaN then
         return Long_Integer_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      else
         return
           Long_Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Value out of Long_Integer range or not an integer: '") & Source & To_String_Type ("'")));
      end if;
   end To_Long_Integer;

   function To_Long_Long_Integer (Source : String_Type) return Long_Long_Integer_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         return Long_Long_Integer_Results.Success (Long_Long_Integer (Num.Integer));
      elsif Num.Kind = Vaton.Long_Integer then
         return Long_Long_Integer_Results.Success (Long_Long_Integer (Num.Long_Integer));
      elsif Num.Kind = Vaton.Long_Long_Integer then
         return Long_Long_Integer_Results.Success (Num.Long_Long_Integer);
      elsif Num.Kind = Vaton.NaN then
         return
           Long_Long_Integer_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Invalid integer format: '") & Source & To_String_Type ("'")));
      else
         return
           Long_Long_Integer_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Value out of Long_Long_Integer range or not an integer: '") & Source & To_String_Type ("'")));
      end if;
   end To_Long_Long_Integer;

   ---------------------------------------------------------------------------
   --  Floating-Point Conversion Functions
   ---------------------------------------------------------------------------

   function To_Float (Source : String_Type) return Float_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         return Float_Results.Success (Float (Num.Integer));
      elsif Num.Kind = Vaton.Long_Integer then
         return Float_Results.Success (Float (Num.Long_Integer));
      elsif Num.Kind = Vaton.Float then
         return Float_Results.Success (Num.Float);
      elsif Num.Kind = Vaton.Long_Float then
         --  Convert from Long_Float (may lose precision)
         return Float_Results.Success (Float (Num.Long_Float));
      elsif Num.Kind = Vaton.Long_Long_Float then
         --  Convert from Long_Long_Float (may lose precision)
         return Float_Results.Success (Float (Num.Long_Long_Float));
      elsif Num.Kind = Vaton.NaN then
         return Float_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Invalid number format: '") & Source & To_String_Type ("'")));
      else
         --  Value is too large for Float or is Big_Integer/Big_Real
         return Float_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Value out of Float range: '") & Source & To_String_Type ("'")));
      end if;
   end To_Float;

   function To_Long_Float (Source : String_Type) return Long_Float_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         return Long_Float_Results.Success (Long_Float (Num.Integer));
      elsif Num.Kind = Vaton.Long_Integer then
         return Long_Float_Results.Success (Long_Float (Num.Long_Integer));
      elsif Num.Kind = Vaton.Float then
         return Long_Float_Results.Success (Long_Float (Num.Float));
      elsif Num.Kind = Vaton.Long_Float then
         return Long_Float_Results.Success (Num.Long_Float);
      elsif Num.Kind = Vaton.Long_Long_Float then
         --  Convert from Long_Long_Float (may lose some precision)
         return Long_Float_Results.Success (Long_Float (Num.Long_Long_Float));
      elsif Num.Kind = Vaton.NaN then
         return Long_Float_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Invalid number format: '") & Source & To_String_Type ("'")));
      else
         return
           Long_Float_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Value out of Long_Float range: '") & Source & To_String_Type ("'")));
      end if;
   end To_Long_Float;

   function To_Long_Long_Float (Source : String_Type) return Long_Long_Float_Results.Result is
      Num : constant Vaton.Number := Parse_String (Source);
   begin
      if Num.Kind = Vaton.Integer then
         return Long_Long_Float_Results.Success (Long_Long_Float (Num.Integer));
      elsif Num.Kind = Vaton.Long_Integer then
         return Long_Long_Float_Results.Success (Long_Long_Float (Num.Long_Integer));
      elsif Num.Kind = Vaton.Long_Long_Integer then
         return Long_Long_Float_Results.Success (Long_Long_Float (Num.Long_Long_Integer));
      elsif Num.Kind = Vaton.Float then
         return Long_Long_Float_Results.Success (Long_Long_Float (Num.Float));
      elsif Num.Kind = Vaton.Long_Float then
         return Long_Long_Float_Results.Success (Long_Long_Float (Num.Long_Float));
      elsif Num.Kind = Vaton.Long_Long_Float then
         return Long_Long_Float_Results.Success (Num.Long_Long_Float);
      elsif Num.Kind = Vaton.NaN then
         return Long_Long_Float_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Invalid number format: '") & Source & To_String_Type ("'")));
      else
         --  Big_Integer or Big_Real - too large
         return
           Long_Long_Float_Results.Failure
             (Aclida.Errors.Make_Error (To_String_Type ("Value out of Long_Long_Float range: '") & Source & To_String_Type ("'")));
      end if;
   end To_Long_Long_Float;

   ---------------------------------------------------------------------------
   --  Generic Fixed-Point Conversion
   ---------------------------------------------------------------------------

   package body Fixed_Point_Conversion is

      function To_Fixed (Source : String_Type) return Fixed_Results.Result is
         Long_Float_Result : constant Long_Float_Results.Result := To_Long_Float (Source);
      begin
         if Long_Float_Results.Is_Failure (Long_Float_Result) then
            --  Propagate the parsing error
            return Fixed_Results.Failure (Long_Float_Results.Get_Error (Long_Float_Result));
         end if;

         declare
            Float_Value : constant Long_Float := Long_Float_Results.Get_Value (Long_Float_Result);
         begin
            --  Check if value is within fixed-point range
            if Float_Value < Long_Float (Fixed_Type'First) or else Float_Value > Long_Float (Fixed_Type'Last) then
               return
                 Fixed_Results.Failure (Aclida.Errors.Make_Error (To_String_Type ("Value out of fixed-point range: '") & Source & To_String_Type ("'")));
            end if;

            --  Convert to fixed-point type
            return Fixed_Results.Success (Fixed_Type (Float_Value));
         end;
      end To_Fixed;

   end Fixed_Point_Conversion;

end Aclida.Conversion;
