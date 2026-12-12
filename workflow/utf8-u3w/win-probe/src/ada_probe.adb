with Ada.Command_Line; use Ada.Command_Line;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada.Unchecked_Conversion;
with Interfaces; use Interfaces;
with System;

procedure Ada_Probe is

   function GetCommandLineW return System.Address;
   pragma Import (Stdcall, GetCommandLineW, "GetCommandLineW");

   type U16_Array is array (Natural range 0 .. 1_000_000) of Unsigned_16;
   type U16_Ptr is access all U16_Array;
   function To_U16_Ptr is new Ada.Unchecked_Conversion (System.Address, U16_Ptr);

   Hex_Digits : constant String := "0123456789ABCDEF";

   function Hex_Bytes (S : String) return String is
      Result : String (1 .. 2 * S'Length);
      J      : Positive := 1;
   begin
      for C of S loop
         Result (J)     := Hex_Digits (Character'Pos (C) / 16 + 1);
         Result (J + 1) := Hex_Digits (Character'Pos (C) mod 16 + 1);
         J := J + 2;
      end loop;
      return Result;
   end Hex_Bytes;

   function Hex4 (U : Unsigned_16) return String is
      R : String (1 .. 4);
      V : Unsigned_16 := U;
   begin
      for I in reverse R'Range loop
         R (I) := Hex_Digits (Natural (V and 16#F#) + 1);
         V := Shift_Right (V, 4);
      end loop;
      return R;
   end Hex4;

   function Hex_Units (P : U16_Ptr) return String is
      use Ada.Strings.Unbounded;
      R : Unbounded_String;
      I : Natural := 0;
   begin
      while P (I) /= 0 loop
         if I > 0 then
            Append (R, ' ');
         end if;
         Append (R, Hex4 (P (I)));
         I := I + 1;
      end loop;
      return To_String (R);
   end Hex_Units;

   Cmd : constant U16_Ptr := To_U16_Ptr (GetCommandLineW);

begin
   Ada.Text_IO.Put_Line ("CMDW " & Hex_Units (Cmd));
   Ada.Text_IO.Put_Line ("NAME " & Hex_Bytes (Command_Name));
   Ada.Text_IO.Put_Line ("COUNT" & Natural'Image (Argument_Count));
   for I in 1 .. Argument_Count loop
      Ada.Text_IO.Put_Line ("ARG" & Natural'Image (I) & " " & Hex_Bytes (Argument (I)));
   end loop;
end Ada_Probe;
