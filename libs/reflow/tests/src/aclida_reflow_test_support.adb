-------------------------------------------------------------------------------
--  Aclida_Reflow_Test_Support — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions;

package body Aclida_Reflow_Test_Support is

   ---------------------------------------------------------------------------
   --  Hex nibble helper
   ---------------------------------------------------------------------------

   Hex_Chars : constant String := "0123456789ABCDEF";

   function Byte_To_Hex (B : Character) return String is
      V : constant Natural := Character'Pos (B);
   begin
      return [Hex_Chars (Hex_Chars'First + V / 16), Hex_Chars (Hex_Chars'First + V mod 16)];
   end Byte_To_Hex;

   ---------------------------------------------------------------------------

   function To_Indent (Text : String) return String_Types.String_Type is
   begin
      return String_Types.To_String_Type (Text);
   end To_Indent;

   function Indent_Octets (Value : String_Types.String_Type) return String is
   begin
      return String_Types.To_UTF_8 (Value);
   end Indent_Octets;

   ---------------------------------------------------------------------------

   function Hex_Dump (Value : String) return String is
      Raw    : constant String := Value;
      Result : String (1 .. Raw'Length * 3);
      Pos    : Positive := 1;
   begin
      for I in Raw'Range loop
         declare
            H : constant String := Byte_To_Hex (Raw (I));
         begin
            Result (Pos) := H (H'First);
            Result (Pos + 1) := H (H'Last);
            if I < Raw'Last then
               Result (Pos + 2) := ' ';
               Pos := Pos + 3;
            else
               Pos := Pos + 2;
            end if;
         end;
      end loop;
      return Result (1 .. Pos - 1);
   end Hex_Dump;

   ---------------------------------------------------------------------------

   procedure Assert_Equal (Actual : String; Expected : String; Message : String) is
      use AUnit.Assertions;
   begin
      Assert
        (Actual = Expected, Message & " - expected: [" & Hex_Dump (Expected) & "] got: [" & Hex_Dump (Actual) & "]");
   end Assert_Equal;

end Aclida_Reflow_Test_Support;
