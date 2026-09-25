-------------------------------------------------------------------------------
--  aclida_man - Roff_Escape: ROFF protection of model text and output lines
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The two exactly-once escaping passes (tech spec section 3.4).  Reader
--  side: escape-to-escape translation per the section 3.3 table (no decode
--  to characters anywhere; surrogate pairs fold by plain integer math on
--  the hex digits).  Render side: universal hyphen escaping then the
--  dot/quote line-start guard.

package body Aclida_Man.Roff_Escape
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Character classes (byte-level; the tool is a plain-String crate)
   ---------------------------------------------------------------------------

   --  Lowercase hex digit (the producer's \\uXXXX policy is lowercase,
   --  REQ-IRJSON-009).  Uppercase surrogates are tolerated ONLY for the
   --  surrogate range itself (see Has_Well_Formed_Escapes): the tech
   --  spec's own pair spelling "\uD8xx\uDcxx" uses uppercase range
   --  letters, while BMP/control escapes stay lowercase-only.
   function Is_Hex_Digit (C : Character) return Boolean is
     (C in '0' .. '9' or else C in 'a' .. 'f' or else C in 'A' .. 'F');

   function Hex_Value (C : Character) return Natural
   with Pre => Is_Hex_Digit (C);

   function Hex_Value (C : Character) return Natural is
   begin
      if C in '0' .. '9' then
         return Character'Pos (C) - Character'Pos ('0');
      elsif C in 'a' .. 'f' then
         return Character'Pos (C) - Character'Pos ('a') + 10;
      else
         return Character'Pos (C) - Character'Pos ('A') + 10;
      end if;
   end Hex_Value;

   --  True when between the parsed digits one was an uppercase letter.
   function Has_Uppercase_Digit (Hex : String) return Boolean is
     (for some C of Hex => C in 'A' .. 'F');

   --  Lowercase hex image of Value without leading zeros (the folded
   --  astral escape shape, e.g. 16#1F600# -> "1f600").
   function Hex_Image (Value : Natural) return String
   with Post => Hex_Image'Result'Length >= 1;

   function Hex_Image (Value : Natural) return String is
      Reversed : String (1 .. 6) := [others => '0'];
      Result   : String (1 .. 6);
      Tmp      : Natural         := Value;
      Len      : Natural         := 0;
   begin
      loop
         declare
            Dt : constant Natural := Tmp mod 16;
         begin
            Len           := Len + 1;
            Reversed (Len) :=
              (if Dt < 10
               then Character'Val (Character'Pos ('0') + Dt)
               else Character'Val (Character'Pos ('a') + Dt - 10));
         end;
         Tmp := Tmp / 16;
         exit when Tmp = 0;
      end loop;
      for J in 1 .. Len loop
         Result (J) := Reversed (Len - J + 1);
      end loop;
      return Result (1 .. Len);
   end Hex_Image;

   ---------------------------------------------------------------------------
   --  Reader-side pass (tech spec section 3.3)
   ---------------------------------------------------------------------------


   --  Parses the 4 hex digits after "\u" (Scan and the escape head are
   --  already validated); returns False when the spelling is not
   --  lowercase and the value is not itself in the surrogate range (the
   --  only uppercase-tolerated form, matching the spec's "\uD8xx\uDcxx"
   --  pair spelling).
   function Parse_Unicode_Hex
     (Text : String; Value : out Natural) return Boolean
   is
      Offset : constant Natural := Text'First;
      Doubt  : Natural := 0;
   begin
      if Text'Length /= 4 then
         Value := 0;
         return False;
      end if;
      for K in Text'Range loop
         if not Is_Hex_Digit (Text (K)) then
            Value := 0;
            return False;
         end if;
         if Text (K) in 'A' .. 'F' then
            Doubt := Doubt + 1;
         end if;
      end loop;
      Value :=
        Hex_Value (Text (Offset)) * 16#1000#
        + Hex_Value (Text (Offset + 1)) * 16#100#
        + Hex_Value (Text (Offset + 2)) * 16#10#
        + Hex_Value (Text (Offset + 3));
      if Doubt > 0 then
         --  Uppercase tolerated only within the surrogate range itself
         --  (the spec's "\uD8xx\uDcxx" pair spelling); BMP and control
         --  escapes stay lowercase-only per the producer policy.
         return Value in 16#D800# .. 16#DFFF#;
      end if;
      return True;
   end Parse_Unicode_Hex;

   --  @relation(REQ-MAN-001)
   function Has_Well_Formed_Escapes (Raw : String) return Boolean is
      I     : Natural := Raw'First;
      Value : Natural;
      J     : Natural;
   begin
      while I <= Raw'Last loop
         if Raw (I) /= '\' then
            I := I + 1;
         else
            --  An escape head needs at least one following character.
            if I + 1 > Raw'Last then
               return False;
            end if;
            case Raw (I + 1) is
               when 'b' | 'f' | 't' | 'n' | 'r' | '"' | '/' | '\' =>
                  I := I + 2;
               when 'u' =>
                  if I + 5 > Raw'Last then
                     return False;         --  incomplete hex run
                  end if;
                  if not Parse_Unicode_Hex (Raw (I + 2 .. I + 5), Value) then
                     return False;
                  end if;
                  if Value in 16#D800# .. 16#DBFF# then
                     --  High surrogate: a complete low-surrogate escape
                     --  MUST follow.
                     J := I + 6;
                     if J + 5 > Raw'Last
                       or else Raw (J) /= '\'
                       or else Raw (J + 1) /= 'u'
                     then
                        return False;
                     end if;
                     if not Parse_Unicode_Hex (Raw (J + 2 .. J + 5), Value)
                     then
                        return False;
                     end if;
                     if Value not in 16#DC00# .. 16#DFFF# then
                        return False;
                     end if;
                     I := J + 6;
                  elsif Value in 16#DC00# .. 16#DFFF# then
                     return False;         --  leading / unmatched low surrogate
                  else
                     I := I + 6;
                  end if;
               when others =>
                  return False;            --  unknown escape letter
            end case;
         end if;
      end loop;
      return True;
   end Has_Well_Formed_Escapes;

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   function Protect_String (Raw : String) return String is
      Out_Buf : String (1 .. 2 * Raw'Length + 8) := [others => ' '];
      Out_Len : Natural                          := 0;
      I       : Natural                          := Raw'First;

      procedure Put (C : Character);
      procedure Put (C : Character) is
      begin
         Out_Len                := Out_Len + 1;
         Out_Buf (Out_Len)      := C;
      end Put;

      procedure Put (S : String);
      procedure Put (S : String) is
      begin
         Out_Buf (Out_Len + 1 .. Out_Len + S'Length) := S;
         Out_Len                                     := Out_Len + S'Length;
      end Put;

      --  Copies the 4 source hex digits verbatim into an escape head
      --  (BMP transliteration: digits preserved, already lowercase).
      procedure Put_Protected_4 (Hex : String);
      procedure Put_Protected_4 (Hex : String) is
      begin
         Put ("\[u");
         Put (Hex);
         Put (']');
      end Put_Protected_4;

   begin
      while I <= Raw'Last loop
         if Raw (I) = '\' then
            --  Escape processing FIRST (a backslash would otherwise be
            --  swallowed by the printable pass-through, which is why
            --  this branch leads).
            case Raw (I + 1) is
               when 't' =>
                  Put (ASCII.HT);                --  structural byte
                  I := I + 2;
               when 'n' | 'r' | 'f' | 'b' =>
                  Put (ASCII.LF);                --  CR normalisation /
                  I := I + 2;                    --  structural break -> LF
                  if Raw (I - 1) = 'r' then
                     --  CRLF normalises to ONE LF: a following LF escape
                     --  (short or \u000a) is consumed with it.
                     if I + 1 <= Raw'Last and then Raw (I) = '\' then
                        if I + 1 <= Raw'Last
                          and then Raw (I + 1) = 'n'
                        then
                           I := I + 2;
                        elsif I + 5 <= Raw'Last
                          and then Raw (I + 1) = 'u'
                          and then Raw (I + 2) = '0'
                          and then Raw (I + 3) = '0'
                          and then Raw (I + 4) = '0'
                          and then Raw (I + 5) = 'a'
                        then
                           I := I + 6;
                        end if;
                     end if;
                  end if;
               when '"' =>
                  Put ('"');
                  I := I + 2;
               when '/' =>
                  Put ('/');
                  I := I + 2;
               when '\' =>
                  Put ("\\");                    --  escaped-literal form
                  I := I + 2;
               when 'u' =>
                  declare
                     Value : Natural := 0;
                  begin
                     if not Parse_Unicode_Hex (Raw (I + 2 .. I + 5), Value) then
                        I := I + 6;            --  unreachable (precondition)
                     else
                     case Value is
                        when 16#0009# =>
                           Put (ASCII.HT);       --  equivalent short escape
                           I := I + 6;
                        when 16#000A# =>
                           Put (ASCII.LF);       --  equivalent short escape
                           I := I + 6;
                        when 16#000D# =>
                           Put (ASCII.LF);       --  CR -> LF normalisation
                           I := I + 6;
                           --  CRLF normalises to ONE LF: a following LF
                           --  escape (short or \u000a) is consumed too.
                           if I + 1 <= Raw'Last and then Raw (I) = '\' then
                              if I + 1 <= Raw'Last
                                and then Raw (I + 1) = 'n'
                              then
                                 I := I + 2;
                              elsif I + 5 <= Raw'Last
                                and then Raw (I + 1) = 'u'
                                and then Raw (I + 2) = '0'
                                and then Raw (I + 3) = '0'
                                and then Raw (I + 4) = '0'
                                and then Raw (I + 5) = 'a'
                              then
                                 I := I + 6;
                              end if;
                           end if;
                        when 16#D800# .. 16#DBFF# =>
                           --  Fold the complete pair by integer math on the
                           --  hex digits (no UTF-8 anywhere).
                           declare
                              J   : constant Natural := I + 6;
                              Low : Natural := 0;
                           begin
                              if not Parse_Unicode_Hex
                                      (Raw (J + 2 .. J + 5), Low)
                              then
                                 Low := 16#DC00#; --  unreachable (precondition)
                              end if;
                              declare
                                 Combined : constant Natural :=
                                   16#10000#
                                   + (Value - 16#D800#) * 16#400#
                                   + (Low - 16#DC00#);
                              begin
                                 Put ("\[u");
                                 Put (Hex_Image (Combined));
                                 Put (']');
                                 I := J + 6;
                              end;
                           end;
                        when others =>
                           --  Other \uXXXX < 0x20 and \u007F: kept losslessly
                           --  as a visible \[uXXXX] escape (groff diagnoses a
                           --  missing glyph on text devices - honest, rare).
                           --  0x20..0x7E: literal pass-through.  Non-printable
                           --  BMP and non-ASCII BMP: direct transliteration,
                           --  source digits preserved.
                           if Value in 16#20# .. 16#7E# then
                              Put (Character'Val (Value));
                           else
                              Put_Protected_4 (Raw (I + 2 .. I + 5));
                           end if;
                           I := I + 6;
                     end case;
                     end if;
                  end;
               when others =>
                  null;                          --  unreachable (precondition)
            end case;
         else
            Put (Raw (I));                       --  printable pass-through
            I := I + 1;
         end if;
      end loop;
      return Out_Buf (1 .. Out_Len);
   end Protect_String;

   ---------------------------------------------------------------------------
   --  Render-side pass (applied per OUTPUT text line)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-013)
   function Escape_Line (Text : String) return String is
      Out_Buf : String (1 .. 2 * Text'Length) := [others => ' '];
      Out_Len : Natural                       := 0;
   begin
      for C of Text loop
         if C = '-' then
            Out_Buf (Out_Len + 1) := '\';
            Out_Buf (Out_Len + 2) := '-';
            Out_Len               := Out_Len + 2;
         else
            Out_Len               := Out_Len + 1;
            Out_Buf (Out_Len)     := C;
         end if;
      end loop;
      return Out_Buf (1 .. Out_Len);
   end Escape_Line;

   --  @relation(FUNC-MAN-013)
   function Guard_Line_Start (Text : String) return String is
   begin
      if Text'Length > 0
        and then (Text (Text'First) = '.' or else Text (Text'First) = ''')
      then
         return "\&" & Text;
      end if;
      return Text;
   end Guard_Line_Start;


end Aclida_Man.Roff_Escape;
