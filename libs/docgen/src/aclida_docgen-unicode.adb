-------------------------------------------------------------------------------
--  aclida_docgen - Unicode: UTF-8 codec and roff scalar image (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Strict UTF-8 encode/decode (shortest form only, no surrogates, no
--  overlongs, no truncated sequences) plus the golden-preserving groff
--  scalar image (tech spec section 3.3).  Byte-level plain-String code:
--  one byte == one character, no Character_Type at any boundary.

package body Aclida_Docgen.Unicode
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Hex helpers
   ---------------------------------------------------------------------------

   Hex_Digits : constant array (Natural range 0 .. 15) of Character :=
     "0123456789abcdef";

   --  Minimal-width lowercase hex image of Value (at least one digit).
   function Hex_Minimal (Value : Natural) return String
   with Post => Hex_Minimal'Result'Length >= 1;

   function Hex_Minimal (Value : Natural) return String is
      Reversed : String (1 .. 6) := [others => '0'];
      Result   : String (1 .. 6);
      Tmp      : Natural         := Value;
      Len      : Natural         := 0;
   begin
      loop
         Len           := Len + 1;
         Reversed (Len) := Hex_Digits (Tmp mod 16);
         Tmp           := Tmp / 16;
         exit when Tmp = 0;
      end loop;
      for J in 1 .. Len loop
         Result (J) := Reversed (Len - J + 1);
      end loop;
      return Result (1 .. Len);
   end Hex_Minimal;

   --  Exactly-four-digit lowercase hex image of Value (Value <= 0xFFFF).
   function Hex_Four (Value : Natural) return String
   with Pre => Value <= 16#FFFF#;

   function Hex_Four (Value : Natural) return String is
      Result : String (1 .. 4);
      Tmp    : Natural := Value;
   begin
      for J in reverse Result'Range loop
         Result (J) := Hex_Digits (Tmp mod 16);
         Tmp        := Tmp / 16;
      end loop;
      return Result;
   end Hex_Four;

   ---------------------------------------------------------------------------
   --  Encode
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MKDN-017)
   function Encode (C : Code_Point) return String is
   begin
      if C <= 16#7F# then
         return [1 => Character'Val (C)];
      elsif C <= 16#7FF# then
         return
           [1 => Character'Val (16#C0# + (C / 16#40#)),
            2 => Character'Val (16#80# + (C mod 16#40#))];
      elsif C <= 16#FFFF# then
         return
           [1 => Character'Val (16#E0# + (C / 16#1000#)),
            2 => Character'Val (16#80# + ((C / 16#40#) mod 16#40#)),
            3 => Character'Val (16#80# + (C mod 16#40#))];
      else
         return
           [1 => Character'Val (16#F0# + (C / 16#40000#)),
            2 => Character'Val (16#80# + ((C / 16#1000#) mod 16#40#)),
            3 => Character'Val (16#80# + ((C / 16#40#) mod 16#40#)),
            4 => Character'Val (16#80# + (C mod 16#40#))];
      end if;
   end Encode;

   ---------------------------------------------------------------------------
   --  Decode_Next
   ---------------------------------------------------------------------------

   --  True when B is a UTF-8 continuation byte (0x80..0xBF).
   function Is_Continuation (B : Character) return Boolean is
     (Character'Pos (B) in 16#80# .. 16#BF#);

   --  @relation(FUNC-MKDN-017)
   procedure Decode_Next
     (S     : String;
      Index : in out Positive;
      Code  : out Code_Point;
      Ok    : out Boolean)
   is
      Start : constant Positive := Index;
      B0    : constant Natural  := Character'Pos (S (Start));
      Len   : Natural;
      Value : Natural;
      Next  : Positive;
   begin
      Code := 0;
      Ok   := False;

      if B0 <= 16#7F# then
         Code  := B0;
         Index := Start + 1;
         Ok    := True;
         return;
      elsif B0 in 16#C2# .. 16#DF# then
         Len   := 2;
         Value := B0 - 16#C0#;
      elsif B0 in 16#E0# .. 16#EF# then
         Len   := 3;
         Value := B0 - 16#E0#;
      elsif B0 in 16#F0# .. 16#F4# then
         Len   := 4;
         Value := B0 - 16#F0#;
      else
         --  0x80..0xC1 (continuation/overlong lead) or 0xF5..0xFF.
         return;
      end if;

      if Start + Len - 1 > S'Last then
         return;  --  truncated sequence
      end if;

      Next := Start + 1;
      while Next < Start + Len loop
         if not Is_Continuation (S (Next)) then
            return;
         end if;
         Value := Value * 16#40# + (Character'Pos (S (Next)) - 16#80#);
         Next  := Next + 1;
      end loop;

      --  Shortest-form + range checks (overlong, surrogate, > 0x10FFFF).
      if (Len = 2 and then Value < 16#80#)
        or else (Len = 3 and then Value < 16#800#)
        or else (Len = 4 and then Value < 16#10000#)
        or else Value > 16#10_FFFF#
        or else (Value in 16#D800# .. 16#DFFF#)
      then
         return;
      end if;

      Code  := Value;
      Index := Start + Len;
      Ok    := True;
   end Decode_Next;

   ---------------------------------------------------------------------------
   --  Is_Valid_UTF8
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MKDN-017)
   function Is_Valid_UTF8 (S : String) return Boolean is
      I    : Positive := S'First;
      Code : Code_Point;
      Good : Boolean;
   begin
      if S'Length = 0 then
         return True;
      end if;
      while I <= S'Last loop
         Decode_Next (S, I, Code, Good);
         if not Good then
            return False;
         end if;
      end loop;
      return True;
   end Is_Valid_UTF8;

   ---------------------------------------------------------------------------
   --  Roff_Image
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   --  @relation(FUNC-MKDN-017)
   function Roff_Image (C : Code_Point) return String is
   begin
      if C <= 16#FFFF# then
         return "\[u" & Hex_Four (C) & "]";
      end if;
      return "\[u" & Hex_Minimal (C) & "]";
   end Roff_Image;

end Aclida_Docgen.Unicode;
