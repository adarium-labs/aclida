-------------------------------------------------------------------------------
--  aclida_docgen - Roff_Escape: render-side ROFF protection of output lines
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The man format's only re-encoding step (tech spec section 3.4): model
--  text is format-neutral decoded UTF-8, and Protect_Output_Line translates
--  it to the golden roff form ('\' -> '\\', '-' -> '\-', non-ASCII/control
--  scalars -> '\[uXXXX]') before the '.'/''' line-start guard.  Plain String
--  byte-level code (single-backend contract).

with Aclida_Docgen.Unicode;

package body Aclida_Docgen.Roff_Escape
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Render-side pass (tech spec section 3.4)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-013)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   function Protect_Inline (Text : String) return String is
      Out_Buf : String (1 .. 10 * Text'Length + 4) := [others => ' '];
      Out_Len : Natural := 0;

      procedure Put (C : Character) is
      begin
         Out_Len := Out_Len + 1;
         Out_Buf (Out_Len) := C;
      end Put;

      procedure Put (S : String) is
      begin
         Out_Buf (Out_Len + 1 .. Out_Len + S'Length) := S;
         Out_Len := Out_Len + S'Length;
      end Put;

      I    : Positive := Text'First;
      Code : Aclida_Docgen.Unicode.Code_Point;
      Good : Boolean;
   begin
      if Text'Length = 0 then
         return "";
      end if;

      while I <= Text'Last loop
         Aclida_Docgen.Unicode.Decode_Next (Text, I, Code, Good);
         if not Good then
            --  Defensive: a malformed model byte is surfaced visibly as a
            --  control escape rather than emitted raw (keeps the Post).
            Put (Aclida_Docgen.Unicode.Roff_Image (Aclida_Docgen.Unicode.Code_Point (Character'Pos (Text (I)))));
            I := I + 1;
         elsif Code = 16#5C# then
            Put ("\\");
         elsif Code = 16#2D# then
            Put ("\-");
         elsif Code = 16#09# or else Code = 16#0A# then
            Put (Character'Val (Code));
         elsif Code in 16#20# .. 16#7E# then
            Put (Character'Val (Code));
         else
            Put (Aclida_Docgen.Unicode.Roff_Image (Code));
         end if;
      end loop;

      return Out_Buf (1 .. Out_Len);
   end Protect_Inline;

   --  @relation(FUNC-MAN-013)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   function Protect_Output_Line (Text : String) return String is
   begin
      return Guard_Line_Start (Protect_Inline (Text));
   end Protect_Output_Line;

   --  @relation(FUNC-MAN-013)
   function Guard_Line_Start (Text : String) return String is
   begin
      if Text'Length > 0 and then (Text (Text'First) = '.' or else Text (Text'First) = ''') then
         return "\&" & Text;
      end if;
      return Text;
   end Guard_Line_Start;

end Aclida_Docgen.Roff_Escape;
