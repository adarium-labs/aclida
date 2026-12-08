with Ada.Characters.Conversions;

package body Harness_Utf16 is

   Hex_Digits : constant String := "0123456789ABCDEF";

   function To_Text (Text : String) return Wide_String is
     (Ada.Characters.Conversions.To_Wide_String (Text));

   function From_Wide (Text : Wide_String) return Unit_Array is
      Result : Unit_Array (1 .. Text'Length + 1) := [others => 0];
   begin
      for Offset in Text'Range loop
         Result (Offset - Text'First + 1) := Unit (Wide_Character'Pos (Text (Offset)));
      end loop;
      return Result;
   end From_Wide;

   function To_Wide (Units : Unit_Array) return Wide_String is
      Result : Wide_String (1 .. Units'Length);
   begin
      for Offset in Units'Range loop
         Result (Offset - Units'First + 1) := Wide_Character'Val (Natural (Units (Offset)));
      end loop;
      return Result;
   end To_Wide;

   function To_Hex (Units : Unit_Array) return String is
      Result   : String (1 .. 4 * Units'Length);
      Position : Natural := 0;
   begin
      for Item of Units loop
         for Shift in reverse 0 .. 3 loop
            Position := Position + 1;
            Result (Position) := Hex_Digits (((Natural (Item) / (16 ** Shift)) mod 16) + 1);
         end loop;
      end loop;
      return Result;
   end To_Hex;

   function Hex_Of (Text : Wide_String) return String is
   begin
      return To_Hex (From_Wide (Text) (1 .. Text'Length));
   end Hex_Of;

   function First_Difference (Expected, Actual : String) return Natural is
      Common : constant Integer := Integer'Min (Expected'Length, Actual'Length);
   begin
      for Offset in 0 .. Common - 1 loop
         if Expected (Expected'First + Offset) /= Actual (Actual'First + Offset) then
            return Offset + 1;
         end if;
      end loop;

      if Expected'Length /= Actual'Length then
         return Common + 1;
      end if;

      return 0;
   end First_Difference;

end Harness_Utf16;
