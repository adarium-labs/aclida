-------------------------------------------------------------------------------
--  Raw Argv Demo - Handler body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Raw_Argv_Demo_Handler is

   package IO renames Ada.Text_IO;

   Hex_Digits : constant String := "0123456789ABCDEF";

   ---------------------------------------------------------------------------
   --  To_Hex
   --
   --  The octets of Text as two upper-case hex digits each, separated by one
   --  space: "a." is "61 2E".
   ---------------------------------------------------------------------------

   function To_Hex (Text : String) return String is
      Result : String (1 .. 3 * Text'Length - 1);
   begin
      for I in Text'Range loop
         declare
            Octet  : constant Natural := Character'Pos (Text (I));
            Offset : constant Positive := 1 + 3 * (I - Text'First);
         begin
            Result (Offset) := Hex_Digits (Octet / 16 + 1);
            Result (Offset + 1) := Hex_Digits (Octet mod 16 + 1);
            if I < Text'Last then
               Result (Offset + 2) := ' ';
            end if;
         end;
      end loop;
      return Result;
   end To_Hex;

   ---------------------------------------------------------------------------
   --  Handle_Show
   --
   --  @relation(FUNC-HCAA-002)
   ---------------------------------------------------------------------------

   procedure Handle_Show (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      if Strings.Has_Value (Path_Arg) then
         IO.Put_Line ("raw : " & To_Hex (Strings.Get_Raw_Value (Path_Arg)));
         IO.Put_Line ("text: " & To_Hex (Strings.Get_Value (Path_Arg)));
      else
         IO.Put_Line ("path: (not provided)");
      end if;
   end Handle_Show;

end Raw_Argv_Demo_Handler;
