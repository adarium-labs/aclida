-------------------------------------------------------------------------------
--  aclida_docgen - Json_Reader: strict schema-only dump reader (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Hand-rolled strict JSON reader for the aclida-2 envelope (tech spec
--  sections 3.3, 3.5).  One byte == one character (pure-ASCII input
--  contract, REQ-IRJSON-009).  No exceptions, no I/O: every failure is a
--  path-precise K_Invalid_Dump Result ("$.command.commands[2].options
--  [0].name" style paths, 0-based indexes); tolerated content is collected
--  in the model's warning list.  String scanning delegates escape
--  validation and the escape-to-escape translation to Aclida_Docgen
--  .Roff_Escape (never decoding to characters, section 3.3).

with Ada.Containers;
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Aclida_Docgen.Unicode;

package body Aclida_Docgen.Json_Reader
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;

   package Model renames Aclida_Docgen.Model;
   package Uni renames Aclida_Docgen.Unicode;

   ---------------------------------------------------------------------------
   --  File-level helpers
   ---------------------------------------------------------------------------

   Max_Path_Length : constant Natural := 512;
   Max_Segments    : constant Natural := 128;

   --  Nesting bound of a skipped (unknown) member value: deeper input fails
   --  cleanly instead of exhausting the stack (AoRTE).
   Max_Skip_Depth : constant Natural := 256;

   --  Un-padded decimal image (array indexes inside document paths).
   function Decimal_Image (N : Natural) return String is
      Reversed : String (1 .. 10) := [others => '0'];
      Tmp      : Natural := N;
      Len      : Natural := 0;
      Result   : String (1 .. 10);
   begin
      loop
         Len := Len + 1;
         Reversed (Len) := Character'Val (Character'Pos ('0') + Tmp mod 10);
         Tmp := Tmp / 10;
         exit when Tmp = 0;
      end loop;
      for J in 1 .. Len loop
         Result (J) := Reversed (Len - J + 1);
      end loop;
      return Result (1 .. Len);
   end Decimal_Image;

   --  True when Key_Text belongs to the open x-aclida-* extension
   --  namespace (silently tolerated per section 3.5).
   function Is_X_Member (Key_Text : String) return Boolean is
   begin
      if Key_Text'Length < 9 then
         return False;
      end if;
      return Key_Text (Key_Text'First .. Key_Text'First + 8) = "x-aclida-";
   end Is_X_Member;

   package Key_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Unbounded_String);

   --  Returns True when Key_Img was ALREADY present in Seen_Keys
   --  (duplicate key: last value wins + warning, section 3.5).
   function Register_Key (Seen_Keys : in out Key_Vectors.Vector; Key_Img : String) return Boolean is
      Known : Boolean := False;
   begin
      for Seen_Key of Seen_Keys loop
         if To_String (Seen_Key) = Key_Img then
            Known := True;
         end if;
      end loop;
      if not Known then
         Seen_Keys.Append (To_Unbounded_String (Key_Img));
      end if;
      return Known;
   end Register_Key;

   ---------------------------------------------------------------------------
   --  JSON escape inventory + decode (tech spec section 3.4)
   ---------------------------------------------------------------------------

   function Is_Hex_Digit (C : Character) return Boolean
   is (C in '0' .. '9' or else C in 'a' .. 'f' or else C in 'A' .. 'F');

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

   --  Parses exactly four hex digits after "\u"; returns False when the
   --  spelling is not lowercase and the value is not itself in the surrogate
   --  range (the only uppercase-tolerated form, matching the spec's
   --  "\uD8xx\uDcxx" pair spelling).
   function Parse_Unicode_Hex (Text : String; Value : out Natural) return Boolean is
      Uppercase_Seen : Natural := 0;
   begin
      Value := 0;
      if Text'Length /= 4 then
         return False;
      end if;
      for K in Text'Range loop
         if not Is_Hex_Digit (Text (K)) then
            return False;
         end if;
         if Text (K) in 'A' .. 'F' then
            Uppercase_Seen := Uppercase_Seen + 1;
         end if;
      end loop;
      Value :=
        Hex_Value (Text (Text'First))
        * 16#1000#
        + Hex_Value (Text (Text'First + 1)) * 16#100#
        + Hex_Value (Text (Text'First + 2)) * 16#10#
        + Hex_Value (Text (Text'First + 3));
      if Uppercase_Seen > 0 then
         return Value in 16#D800# .. 16#DFFF#;
      end if;
      return True;
   end Parse_Unicode_Hex;

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MKDN-017)
   function Has_Well_Formed_Escapes (Raw : String) return Boolean is
      I     : Natural := Raw'First;
      Value : Natural;
      J     : Natural;
   begin
      while I <= Raw'Last loop
         if Raw (I) /= '\' then
            I := I + 1;
         else
            if I + 1 > Raw'Last then
               return False;
            end if;
            case Raw (I + 1) is
               when 'b' | 'f' | 't' | 'n' | 'r' | '"' | '/' | '\' =>
                  I := I + 2;

               when 'u'                                           =>
                  if I + 5 > Raw'Last then
                     return False;
                  end if;
                  if not Parse_Unicode_Hex (Raw (I + 2 .. I + 5), Value) then
                     return False;
                  end if;
                  if Value in 16#D800# .. 16#DBFF# then
                     J := I + 6;
                     if J + 5 > Raw'Last or else Raw (J) /= '\' or else Raw (J + 1) /= 'u' then
                        return False;
                     end if;
                     if not Parse_Unicode_Hex (Raw (J + 2 .. J + 5), Value) then
                        return False;
                     end if;
                     if Value not in 16#DC00# .. 16#DFFF# then
                        return False;
                     end if;
                     I := J + 6;
                  elsif Value in 16#DC00# .. 16#DFFF# then
                     return False;
                  else
                     I := I + 6;
                  end if;

               when others                                        =>
                  return False;
            end case;
         end if;
      end loop;
      return True;
   end Has_Well_Formed_Escapes;

   --  Decodes a validated JSON string body (Raw, escapes included) to the
   --  format-neutral UTF-8 model text of tech spec section 3.4: short
   --  escapes become structural bytes (CR normalised to LF), \" \/ \\ become
   --  literals, \uXXXX decodes to UTF-8 (surrogate pairs fold to one astral
   --  scalar).  Raw must satisfy Has_Well_Formed_Escapes.
   function Decode_String (Raw : String) return Unbounded_String is
      Out_Buf : Unbounded_String;
      I       : Natural := Raw'First;

      procedure Put (S : String) is
      begin
         Out_Buf := Out_Buf & S;
      end Put;

      procedure Put (C : Character) is
      begin
         Out_Buf := Out_Buf & C;
      end Put;

      function Hex4 (Base : Natural) return Natural
      is (Hex_Value (Raw (Base))
          * 16#1000#
          + Hex_Value (Raw (Base + 1)) * 16#100#
          + Hex_Value (Raw (Base + 2)) * 16#10#
          + Hex_Value (Raw (Base + 3)));

      --  A CR (or \u000d) followed by an LF escape normalises to ONE LF.
      procedure Consume_LF_After_CR is
      begin
         if I + 1 <= Raw'Last and then Raw (I) = '\' then
            if Raw (I + 1) = 'n' then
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
      end Consume_LF_After_CR;
   begin
      while I <= Raw'Last loop
         if Raw (I) /= '\' then
            Put (Raw (I));
            I := I + 1;
         else
            case Raw (I + 1) is
               when 't'             =>
                  Put (ASCII.HT);
                  I := I + 2;

               when 'b' | 'f' | 'n' =>
                  Put (ASCII.LF);
                  I := I + 2;

               when 'r'             =>
                  Put (ASCII.LF);
                  I := I + 2;
                  Consume_LF_After_CR;

               when '"'             =>
                  Put ('"');
                  I := I + 2;

               when '/'             =>
                  Put ('/');
                  I := I + 2;

               when '\'             =>
                  Put ('\');
                  I := I + 2;

               when 'u'             =>
                  declare
                     V : constant Natural := Hex4 (I + 2);
                  begin
                     if V in 16#D800# .. 16#DBFF# then
                        declare
                           J    : constant Natural := I + 6;
                           Low  : constant Natural := Hex4 (J + 2);
                           Code : constant Natural := 16#10000# + (V - 16#D800#) * 16#400# + (Low - 16#DC00#);
                        begin
                           Put (Uni.Encode (Uni.Code_Point (Code)));
                           I := J + 6;
                        end;
                     elsif V = 16#0009# then
                        Put (ASCII.HT);
                        I := I + 6;
                     elsif V = 16#000A# then
                        Put (ASCII.LF);
                        I := I + 6;
                     elsif V = 16#000D# then
                        Put (ASCII.LF);
                        I := I + 6;
                        Consume_LF_After_CR;
                     elsif V in 16#20# .. 16#7E# then
                        Put (Character'Val (V));
                        I := I + 6;
                     else
                        Put (Uni.Encode (Uni.Code_Point (V)));
                        I := I + 6;
                     end if;
                  end;

               when others          =>
                  --  Unreachable: Has_Well_Formed_Escapes rejects it first.
                  I := I + 2;
            end case;
         end if;
      end loop;
      return Out_Buf;
   end Decode_String;

   ---------------------------------------------------------------------------
   --  Entry point
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-001)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-002)
   --  @relation(REQ-MAN-004)
   function Read (Data : String) return Parser_Results.Result is

      ---------------------------------------------------------------------
      --  Shared parse state (all nested helpers read/write these)
      ---------------------------------------------------------------------

      Scan : Natural := Data'First;        --  next unread byte
      Fail : Boolean := False;             --  sticky failure latch
      Err  : Aclida_Docgen.Errors.Error_Record;

      Path_Bytes    : String (1 .. Max_Path_Length) := [others => ' '];
      Path_Length   : Natural := 1;
      Segment_N     : array (1 .. Max_Segments) of Natural := [others => 0];
      Segment_Depth : Natural := 0;

      Doc      : Model.Document;
      Warnings : Model.String_Vectors.Vector;

      ---------------------------------------------------------------------
      --  Path mechanics
      ---------------------------------------------------------------------

      procedure Push_Segment (Seg : String);
      procedure Push_Segment (Seg : String) is
      begin
         if Fail then
            return;
         end if;
         Segment_Depth := Segment_Depth + 1;
         Segment_N (Segment_Depth) := Seg'Length;
         if Path_Length + Seg'Length <= Max_Path_Length then
            Path_Bytes (Path_Length + 1 .. Path_Length + Seg'Length) := Seg;
            Path_Length := Path_Length + Seg'Length;
         else
            Path_Length := Max_Path_Length;  --  bounds tie (path truncates)
         end if;
      end Push_Segment;

      procedure Pop_Segment is
      begin
         if Segment_Depth = 0 then
            return;
         end if;
         Path_Length := Path_Length - Segment_N (Segment_Depth);
         if Path_Length < 1 then
            Path_Length := 1;
         end if;
         Segment_Depth := Segment_Depth - 1;
      end Pop_Segment;

      procedure Add_Warning (Msg : String) is
      begin
         Model.String_Vectors.Append (Warnings, To_Unbounded_String (Msg));
      end Add_Warning;

      ---------------------------------------------------------------------
      --  Failure mechanism (the only K_Invalid_Dump producer)
      ---------------------------------------------------------------------

      procedure Fail_Now (Msg : String) is
      begin
         if Fail then
            return;
         end if;
         Fail := True;
         declare
            Path_Img : constant String := Path_Bytes (1 .. Path_Length);
         begin
            Err := Aclida_Docgen.Errors.Make_Error (K_Invalid_Dump, Msg, Path_Img);
         end;
         Err.Byte_Position := Scan;
      end Fail_Now;

      ---------------------------------------------------------------------
      --  Lexical helpers
      ---------------------------------------------------------------------

      procedure Skip_Whitespace is
      begin
         while Scan <= Data'Last and then Data (Scan) in ' ' | ASCII.LF | ASCII.HT | ASCII.CR loop
            Scan := Scan + 1;
         end loop;
      end Skip_Whitespace;

      function Peek return Character
      is (if Scan > Data'Last then Character'Val (0) else Data (Scan));

      ---------------------------------------------------------------------
      --  String scanning — the escape-to-escape delegation (section 3.3)
      ---------------------------------------------------------------------

      --  Parses one JSON string starting at Scan (which must sit on the
      --  opening quote).  The RAW escape text is validated with
      --  Has_Well_Formed_Escapes (lone surrogates are a schema violation,
      --  REQ-MAN-001) and translated with Protect_String; the model gets
      --  ROFF-protected ASCII.  On return Scan sits past the closing
      --  quote.
      procedure Parse_String_Value (Value : out Unbounded_String) is
         Close : Natural := 0;
      begin
         Value := Null_Unbounded_String;
         Skip_Whitespace;
         if Peek /= '"' then
            Fail_Now ("expected a JSON string value");
            return;
         end if;
         declare
            I : Natural := Scan + 1;
         begin
            loop
               if I > Data'Last then
                  Fail_Now ("unterminated string");
                  return;
               elsif Data (I) = '"' then
                  Close := I;
                  exit;
               elsif Data (I) = '\' then
                  if I + 1 > Data'Last then
                     Fail_Now ("unterminated escape in string");
                     return;
                  end if;
                  I := I + 2;
               elsif Data (I) < ' ' then
                  Fail_Now ("raw control byte inside a JSON string" & " (pure-ASCII input contract)");
                  return;
               else
                  I := I + 1;
               end if;
            end loop;
         end;
         declare
            Raw : constant String := Data (Scan + 1 .. Close - 1);
         begin
            if not Has_Well_Formed_Escapes (Raw) then
               Fail_Now
                 ("malformed escape sequence in string (unknown letter,"
                  & " non-lowercase or incomplete hex, or unpaired"
                  & " surrogate)");
               return;
            end if;
            Value := Decode_String (Raw);
         end;
         Scan := Close + 1;
      end Parse_String_Value;

      ---------------------------------------------------------------------
      --  Literal helpers
      ---------------------------------------------------------------------

      procedure Parse_Bool_Value (Value : out Boolean) is
      begin
         Value := False;
         Skip_Whitespace;
         if Scan + 3 <= Data'Last and then Data (Scan .. Scan + 3) = "true" then
            Value := True;
            Scan := Scan + 4;
         elsif Scan + 4 <= Data'Last and then Data (Scan .. Scan + 4) = "false" then
            Scan := Scan + 5;
         else
            Fail_Now ("expected a JSON boolean value (true|false)");
         end if;
      end Parse_Bool_Value;

      --  Facet integer consumption (digit fields only).  Fractions and
      --  exponents are consumed structurally; the magnitude accumulates
      --  overflow-safe by cap, so the result is within
      --  -999_999_999 .. 999_999_999.  Signed facets (exit codes,
      --  REQ-IRJSON-004) keep the sign.
      procedure Parse_Integer_Value (Value : out Integer) is
         Negative : Boolean := False;
         Acc      : Natural := 0;
      begin
         Value := 0;
         Skip_Whitespace;
         if Scan <= Data'Last and then Data (Scan) = '-' then
            Negative := True;
            Scan := Scan + 1;
         end if;
         if Scan > Data'Last or else Data (Scan) not in '0' .. '9' then
            Fail_Now ("expected a JSON number value");
            return;
         end if;
         loop
            exit when Scan > Data'Last or else Data (Scan) not in '0' .. '9';
            if Acc < 100_000_000 then
               Acc := Acc * 10 + (Character'Pos (Data (Scan)) - Character'Pos ('0'));
            end if;
            Scan := Scan + 1;
         end loop;
         if Scan <= Data'Last and then Data (Scan) = '.' then
            Scan := Scan + 1;
            while Scan <= Data'Last and then Data (Scan) in '0' .. '9' loop
               Scan := Scan + 1;
            end loop;
         end if;
         if Scan <= Data'Last and then Data (Scan) in 'e' | 'E' then
            Scan := Scan + 1;
            if Scan <= Data'Last and then Data (Scan) in '+' | '-' then
               Scan := Scan + 1;
            end if;
            while Scan <= Data'Last and then Data (Scan) in '0' .. '9' loop
               Scan := Scan + 1;
            end loop;
         end if;
         Value := (if Negative then -Acc else Acc);
      end Parse_Integer_Value;

      --  Unsigned facets (arity bounds): a negative input clamps at 0 (no
      --  such facet is negative).
      procedure Parse_Natural_Value (Value : out Natural) is
         Signed : Integer;
      begin
         Parse_Integer_Value (Signed);
         Value := (if Signed < 0 then 0 else Signed);
      end Parse_Natural_Value;

      ---------------------------------------------------------------------
      --  Structural value skip (tolerated unknown members)
      ---------------------------------------------------------------------

      --  Forward declaration: Skip_Value is recursive and mutually
      --  referenced through Skip_Object_Tree below.
      procedure Skip_Value;

      --  Current nesting of Skip_Value, bounded by Max_Skip_Depth.
      Skip_Depth : Natural := 0;

      procedure Skip_Object_Tree is
      begin
         Skip_Whitespace;
         if Peek /= '{' then
            Fail_Now ("expected a JSON object value");
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Scan := Scan + 1;
            return;
         end if;
         loop
            Skip_Whitespace;
            declare
               Discard_Key : Unbounded_String;
            begin
               Parse_String_Value (Discard_Key);
            end;
            exit when Fail;
            Skip_Whitespace;
            if Peek /= ':' then
               Fail_Now ("expected ':' after object key");
               return;
            end if;
            Scan := Scan + 1;
            Skip_Value;
            exit when Fail;
            Skip_Whitespace;
            if Peek = ',' then
               Scan := Scan + 1;
            elsif Peek = '}' then
               Scan := Scan + 1;
               exit;
            else
               Fail_Now ("expected ',' or '}' inside an object");
               return;
            end if;
         end loop;
      end Skip_Object_Tree;

      --  Structural number skip (digits with fraction/exponent tail).
      procedure Skip_Number is
      begin
         if Scan <= Data'Last and then Data (Scan) = '-' then
            Scan := Scan + 1;
         end if;
         while Scan <= Data'Last and then Data (Scan) in '0' .. '9' loop
            Scan := Scan + 1;
         end loop;
         if Scan <= Data'Last and then Data (Scan) = '.' then
            Scan := Scan + 1;
            while Scan <= Data'Last and then Data (Scan) in '0' .. '9' loop
               Scan := Scan + 1;
            end loop;
         end if;
         if Scan <= Data'Last and then Data (Scan) in 'e' | 'E' then
            Scan := Scan + 1;
            if Scan <= Data'Last and then Data (Scan) in '+' | '-' then
               Scan := Scan + 1;
            end if;
            while Scan <= Data'Last and then Data (Scan) in '0' .. '9' loop
               Scan := Scan + 1;
            end loop;
         end if;
      end Skip_Number;

      --  One value of any kind; nested values go back through Skip_Value.
      procedure Skip_Any_Value is
      begin
         Skip_Whitespace;
         case Peek is
            when '"'              =>
               declare
                  Discard : Unbounded_String;
               begin
                  Parse_String_Value (Discard);
               end;

            when '{'              =>
               Skip_Object_Tree;

            when '['              =>
               Scan := Scan + 1;
               Skip_Whitespace;
               if Peek = ']' then
                  Scan := Scan + 1;
                  return;
               end if;
               loop
                  Skip_Value;
                  exit when Fail;
                  Skip_Whitespace;
                  if Peek = ',' then
                     Scan := Scan + 1;
                  elsif Peek = ']' then
                     Scan := Scan + 1;
                     exit;
                  else
                     Fail_Now ("expected ',' or ']' inside an array");
                     return;
                  end if;
               end loop;

            when '0' .. '9' | '-' =>
               Skip_Number;

            when 't'              =>
               if Scan + 3 <= Data'Last and then Data (Scan .. Scan + 3) = "true" then
                  Scan := Scan + 4;
               else
                  Fail_Now ("malformed JSON literal");
               end if;

            when 'f'              =>
               if Scan + 4 <= Data'Last and then Data (Scan .. Scan + 4) = "false" then
                  Scan := Scan + 5;
               else
                  Fail_Now ("malformed JSON literal");
               end if;

            when 'n'              =>
               if Scan + 3 <= Data'Last and then Data (Scan .. Scan + 3) = "null" then
                  Scan := Scan + 4;
               else
                  Fail_Now ("malformed JSON literal");
               end if;

            when others           =>
               Fail_Now ("expected a JSON value");
         end case;
      end Skip_Any_Value;

      procedure Skip_Value is
      begin
         if Skip_Depth = Max_Skip_Depth then
            Fail_Now ("JSON value nested too deeply");
            return;
         end if;
         Skip_Depth := Skip_Depth + 1;
         Skip_Any_Value;
         Skip_Depth := Skip_Depth - 1;
      end Skip_Value;

      --  The tolerance policy for a member the reader does not consume,
      --  the same in every object (tech spec section 3.5): an x-aclida-*
      --  member is skipped silently (open extension namespace), any other
      --  member is skipped with an "unknown member" warning, never fatal.
      --  The path already ends with the member key (Parse_Member_Head).
      procedure Skip_Unknown_Member (Key_Text : String) is
      begin
         if not Is_X_Member (Key_Text) then
            Add_Warning ("unknown member at " & Path_Bytes (1 .. Path_Length));
         end if;
         Skip_Value;
      end Skip_Unknown_Member;

      ---------------------------------------------------------------------
      --  Object / array scaffolding
      ---------------------------------------------------------------------

      type Member_Status is (Status_Comma, Status_Object_End, Status_Error);

      function Next_Member_State return Member_Status is
      begin
         Skip_Whitespace;
         if Peek = ',' then
            Scan := Scan + 1;
            return Status_Comma;
         elsif Peek = '}' then
            Scan := Scan + 1;
            return Status_Object_End;
         else
            Fail_Now ("expected ',' or '}' inside an object");
            return Status_Error;
         end if;
      end Next_Member_State;

      --  Parses the "key" : pair head and pushes the ".key" path segment
      --  (pairs with Close_Member).  Warns on a duplicate key within the
      --  object (last value wins, section 3.5).  True when the value is
      --  NOT an object either (caller aborts).
      procedure Parse_Member_Head (Seen_Keys : in out Key_Vectors.Vector; Key_Img : out Unbounded_String) is
         Key_Value : Unbounded_String;
      begin
         Key_Img := Null_Unbounded_String;
         Skip_Whitespace;
         Parse_String_Value (Key_Value);
         if Fail then
            return;
         end if;
         Skip_Whitespace;
         if Peek /= ':' then
            Fail_Now ("expected ':' after the member key");
            return;
         end if;
         Scan := Scan + 1;

         if Register_Key (Seen_Keys, To_String (Key_Value)) then
            Add_Warning
              ("duplicate key (last value wins) at " & Path_Bytes (1 .. Path_Length) & "." & To_String (Key_Value));
         end if;
         Key_Img := Key_Value;
         Push_Segment ("." & To_String (Key_Value));
      end Parse_Member_Head;

      procedure Close_Member is
      begin
         Pop_Segment;
      end Close_Member;

      --  Array element tail: ',' -> advance; anything but ']' -> error.
      --  The closing ']' itself is consumed by the element-loop owner.
      procedure Advance_Array_Element is
      begin
         Skip_Whitespace;
         if Peek = ',' then
            Scan := Scan + 1;
            Skip_Whitespace;
         elsif Peek /= ']' then
            Fail_Now ("expected ',' or ']' inside an array");
         end if;
      end Advance_Array_Element;

      ---------------------------------------------------------------------
      --  String arrays (aliases, envNames, authors)
      ---------------------------------------------------------------------

      procedure Parse_String_Array (Into : in out Model.String_Vectors.Vector; Array_Kind : String) is
         Index : Natural := 0;
      begin
         Skip_Whitespace;
         if Peek /= '[' then
            Fail_Now ("expected a JSON array for " & Array_Kind);
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         while Peek /= ']' loop
            Push_Segment ("[" & Decimal_Image (Index) & "]");
            declare
               Value : Unbounded_String;
            begin
               Parse_String_Value (Value);
               if not Fail then
                  Model.String_Vectors.Append (Into, Value);
               end if;
            end;
            Pop_Segment;
            exit when Fail;
            Index := Index + 1;
            Advance_Array_Element;
            exit when Fail;
         end loop;
         if Fail then
            return;
         end if;
         Scan := Scan + 1;    --  ']'
      end Parse_String_Array;

      ---------------------------------------------------------------------
      --  Object / array walkers (aclida-2 value shapes)
      ---------------------------------------------------------------------

      --  One JSON object: each member's key is handed to Member with the
      --  path segment pushed (Member consumes the value: a known member
      --  parses it, any other one goes through Skip_Unknown_Member).
      generic
         with procedure Member (Key_Text : String);
      procedure Parse_Object (What : String);

      procedure Parse_Object (What : String) is
         Seen_Keys : Key_Vectors.Vector;
         Key_Img   : Unbounded_String;
      begin
         Skip_Whitespace;
         if Peek /= '{' then
            Fail_Now ("expected a JSON object for " & What);
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Scan := Scan + 1;
            return;
         end if;
         loop
            Parse_Member_Head (Seen_Keys, Key_Img);
            exit when Fail;
            Member (To_String (Key_Img));
            exit when Fail;
            Close_Member;
            declare
               End_State : constant Member_Status := Next_Member_State;
            begin
               exit when End_State /= Status_Comma;
            end;
         end loop;
      end Parse_Object;

      --  One JSON array: each element is handed to Element (0-based
      --  index) with its "[i]" path segment pushed.
      generic
         with procedure Element (Index : Natural);
      procedure Parse_Array (What : String);

      procedure Parse_Array (What : String) is
         Index : Natural := 0;
      begin
         Skip_Whitespace;
         if Peek /= '[' then
            Fail_Now ("expected a JSON array for " & What);
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         while Peek /= ']' loop
            Push_Segment ("[" & Decimal_Image (Index) & "]");
            Element (Index);
            Pop_Segment;
            exit when Fail;
            Index := Index + 1;
            Advance_Array_Element;
            exit when Fail;
         end loop;
         if not Fail then
            Scan := Scan + 1;    --  ']'

         end if;
      end Parse_Array;

      --  A string or an array of strings (a default, ADR-0033 §4): one
      --  element per value, "" kept.
      procedure Parse_String_Or_Array (Into : in out Model.String_Vectors.Vector; What : String) is
      begin
         Skip_Whitespace;
         if Peek = '[' then
            Parse_String_Array (Into, What);
         elsif Peek = '"' then
            declare
               V : Unbounded_String;
            begin
               Parse_String_Value (V);
               if not Fail then
                  Model.String_Vectors.Append (Into, V);
               end if;
            end;
         else
            Fail_Now ("expected a JSON string or an array of strings for " & What);
         end if;
      end Parse_String_Or_Array;

      --  The first value of a default ("" when none).
      function First_Or_Empty (Values : Model.String_Vectors.Vector) return Unbounded_String
      is (if Values.Is_Empty then Null_Unbounded_String else Values.First_Element);

      --  An arity object (ADR-0033 §8, §10.4): an absent minimum is 1, an
      --  absent maximum is unbounded (Natural'Last).
      procedure Parse_Arity_Value (Minimum : out Natural; Maximum : out Natural) is
         Min_Read : Natural := 1;
         Max_Read : Natural := Natural'Last;

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "minimum" then
               Parse_Natural_Value (Min_Read);
            elsif Key_Text = "maximum" then
               Parse_Natural_Value (Max_Read);
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Parse ("arity");
         Minimum := Min_Read;
         Maximum := Max_Read;
      end Parse_Arity_Value;

      --  A JSON boolean member stored into Target.
      procedure Parse_Bool_Into (Target : in out Boolean) is
         B : Boolean;
      begin
         Parse_Bool_Value (B);
         if not Fail then
            Target := B;
         end if;
      end Parse_Bool_Into;

      --  The members of a typed-value object the reader knows but does not
      --  keep (ADR-0033 §5): skipped silently, like an unread x-aclida-*.
      function Is_Unread_Type_Member (Key_Text : String) return Boolean
      is (Key_Text = "modulus"
          or else Key_Text = "digits"
          or else Key_Text = "delta"
          or else Key_Text = "acceptsRadix"
          or else Key_Text = "length"
          or else Key_Text = "nonEmpty"
          or else Key_Text = "charset"
          or else Key_Text = "forbiddenCharset"
          or else Key_Text = "prefix"
          or else Key_Text = "suffix"
          or else Key_Text = "contains"
          or else Key_Text = "allowedValues"
          or else Key_Text = "forbiddenValues"
          or else Key_Text = "booleanForms"
          or else Key_Text = "validators");

      --  A typed-value object (x-aclida-type, an environment entry's
      --  "type"; ADR-0033 §5): kind, bounds and enumeration values kept.
      --  @relation(REQ-IRJSON-019)
      procedure Parse_Type_Value (Facts : out Model.Type_Facts) is
         Read_Facts : Model.Type_Facts;

         procedure Value_Element (Index : Natural) is
            pragma Unreferenced (Index);
            Node : Model.Type_Value_Node;

            procedure Value_Member (Key_Text : String) is
            begin
               if Key_Text = "value" then
                  Parse_String_Value (Node.Value);
               elsif Key_Text = "image" then
                  Parse_String_Value (Node.Image);
               elsif Key_Text = "aliases" then
                  Parse_String_Array (Node.Aliases, "aliases");
               elsif Key_Text = "description" then
                  Parse_String_Value (Node.Description);
               else
                  Skip_Unknown_Member (Key_Text);
               end if;
            end Value_Member;

            procedure Parse_Value is new Parse_Object (Value_Member);
         begin
            Parse_Value ("an enumeration value");
            if not Fail then
               Read_Facts.Values.Append (Node);
            end if;
         end Value_Element;

         procedure Parse_Values is new Parse_Array (Value_Element);

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "kind" then
               Parse_String_Value (Read_Facts.Kind);
            elsif Key_Text = "minimum" then
               Parse_String_Value (Read_Facts.Minimum);
            elsif Key_Text = "maximum" then
               Parse_String_Value (Read_Facts.Maximum);
            elsif Key_Text = "values" then
               Parse_Values ("values");
            elsif Key_Text = "caseInsensitive" then
               Parse_Bool_Into (Read_Facts.Case_Insensitive);
            elsif Key_Text = "presenceMeans" then
               Parse_Bool_Into (Read_Facts.Presence_Means);
            elsif Is_Unread_Type_Member (Key_Text) then
               Skip_Value;
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Parse ("a typed value");
         Read_Facts.Has_Type := not Fail;
         Facts := Read_Facts;
      end Parse_Type_Value;

      ---------------------------------------------------------------------
      --  Constraints (root x-aclida-constraints, REQ-IRJSON-021) — the facts
      --  only; the English reading is Aclida_Docgen.Constraints.
      ---------------------------------------------------------------------

      --  Nesting bound of a when / then tree (AoRTE: the readers and the
      --  sentence builder recurse over it).
      Max_Tree_Depth : constant Natural := 32;

      --  An argument reference {name, command?} (ADR-0033 §10.5).
      procedure Parse_Ref_Value (Ref : out Model.Constraint_Ref) is
         Read_Ref : Model.Constraint_Ref;

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "name" then
               Parse_String_Value (Read_Ref.Name);
            elsif Key_Text = "command" then
               Parse_String_Value (Read_Ref.Command);
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Parse ("an argument reference");
         Ref := Read_Ref;
      end Parse_Ref_Value;

      --  An array of argument references.
      procedure Parse_Ref_Array (Into : in out Model.Ref_Vectors.Vector; What : String) is
         procedure Ref_Element (Index : Natural) is
            pragma Unreferenced (Index);
            Ref : Model.Constraint_Ref;
         begin
            Parse_Ref_Value (Ref);
            if not Fail then
               Into.Append (Ref);
            end if;
         end Ref_Element;

         procedure Parse is new Parse_Array (Ref_Element);
      begin
         Parse (What);
      end Parse_Ref_Array;

      --  A condition or effect node (ADR-0033 §10.6), recursive through "of".
      procedure Parse_Tree_Value (Result : out Model.Tree_Ptr; Depth : Natural);

      procedure Parse_Tree_Value (Result : out Model.Tree_Ptr; Depth : Natural) is
         Node : constant Model.Tree_Ptr := new Model.Constraint_Tree;

         procedure Of_Element (Index : Natural) is
            pragma Unreferenced (Index);
            Child : Model.Tree_Ptr;
         begin
            Parse_Tree_Value (Child, Depth + 1);
            if not Fail then
               Node.all.Of_Nodes.Append (Child);
            end if;
         end Of_Element;

         procedure Parse_Of is new Parse_Array (Of_Element);

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "op" then
               Parse_String_Value (Node.all.Op);
            elsif Key_Text = "arg" then
               Parse_Ref_Value (Node.all.Arg);
               Node.all.Arg_Present := not Fail;
            elsif Key_Text = "args" then
               Parse_Ref_Array (Node.all.Args, "args");
            elsif Key_Text = "value" then
               Parse_String_Value (Node.all.Value);
            elsif Key_Text = "minimum" then
               Parse_String_Value (Node.all.Minimum);
            elsif Key_Text = "maximum" then
               Parse_String_Value (Node.all.Maximum);
            elsif Key_Text = "values" then
               Parse_String_Array (Node.all.Values, "values");
            elsif Key_Text = "message" then
               Parse_String_Value (Node.all.Message);
            elsif Key_Text = "of" then
               Parse_Of ("of");
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Result := Node;
         if Depth > Max_Tree_Depth then
            Fail_Now ("constraint node nested too deeply");
            return;
         end if;
         Parse ("a constraint node");
      end Parse_Tree_Value;

      --  One x-aclida-constraints entry.  The kind is the entry's identity:
      --  an entry without one is a schema violation (nothing is guessed).
      --  @relation(REQ-MAN-012)
      procedure Parse_Constraint_Value (Constraint : out Model.Constraint_Node) is
         Read_Constraint : Model.Constraint_Node;

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "kind" then
               Parse_String_Value (Read_Constraint.Kind);
            elsif Key_Text = "id" then
               Parse_String_Value (Read_Constraint.Id);
            elsif Key_Text = "message" then
               Parse_String_Value (Read_Constraint.Message);
            elsif Key_Text = "severity" then
               declare
                  V : Unbounded_String;
               begin
                  Parse_String_Value (V);
                  if not Fail then
                     declare
                        Text : constant String := To_String (V);
                     begin
                        if Text = "warning" then
                           Read_Constraint.Severity := Model.Severity_Warning;
                        elsif Text = "fatal" then
                           Read_Constraint.Severity := Model.Severity_Fatal;
                        elsif Text = "error" then
                           Read_Constraint.Severity := Model.Severity_Error;
                        else
                           Read_Constraint.Severity := Model.Severity_Error;
                           Add_Warning ("unknown value """ & Text & """ at " & Path_Bytes (1 .. Path_Length));
                        end if;
                     end;
                  end if;
               end;
            elsif Key_Text = "recursive" then
               --  Absent = not inherited (the base default, ADR-0034)
               Parse_Bool_Into (Read_Constraint.Inheritable);
            elsif Key_Text = "members" then
               Parse_Ref_Array (Read_Constraint.Members, "members");
            elsif Key_Text = "when" then
               Parse_Tree_Value (Read_Constraint.When_Tree, 0);
            elsif Key_Text = "then" then
               Parse_Tree_Value (Read_Constraint.Then_Tree, 0);
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Parse ("a constraint");
         if not Fail and then Length (Read_Constraint.Kind) = 0 then
            Fail_Now ("a constraint must carry its kind");
         end if;
         if not Fail then
            Constraint := Read_Constraint;
         end if;
      end Parse_Constraint_Value;

      ---------------------------------------------------------------------
      --  Shortcut providers (info.x-aclida-shortcuts, ADR-0033 §10.8)
      ---------------------------------------------------------------------

      procedure Parse_Shortcuts_Value is

         procedure Provider_Element (Index : Natural) is
            pragma Unreferenced (Index);
            Provider : Model.Shortcut_Provider_Node;

            procedure Entry_Element (Entry_Index : Natural) is
               pragma Unreferenced (Entry_Index);
               Shortcut : Model.Shortcut_Entry_Node;

               procedure Entry_Member (Key_Text : String) is
               begin
                  if Key_Text = "alias" then
                     Parse_String_Value (Shortcut.Alias);
                  elsif Key_Text = "expansion" then
                     Parse_String_Array (Shortcut.Expansion, "expansion");
                  else
                     Skip_Unknown_Member (Key_Text);
                  end if;
               end Entry_Member;

               procedure Parse_Entry is new Parse_Object (Entry_Member);
            begin
               Parse_Entry ("a shortcut entry");
               if not Fail then
                  Provider.Entries.Append (Shortcut);
               end if;
            end Entry_Element;

            procedure Parse_Entries is new Parse_Array (Entry_Element);

            procedure Provider_Member (Key_Text : String) is
            begin
               if Key_Text = "name" then
                  Parse_String_Value (Provider.Name);
               elsif Key_Text = "entries" then
                  Parse_Entries ("entries");
               else
                  Skip_Unknown_Member (Key_Text);
               end if;
            end Provider_Member;

            procedure Parse_Provider is new Parse_Object (Provider_Member);
         begin
            Parse_Provider ("a shortcut provider");
            if not Fail then
               Doc.Shortcut_Providers.Append (Provider);
            end if;
         end Provider_Element;

         procedure Parse_Providers is new Parse_Array (Provider_Element);

         procedure Shortcuts_Member (Key_Text : String) is
         begin
            if Key_Text = "providers" then
               Parse_Providers ("providers");
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Shortcuts_Member;

         procedure Parse is new Parse_Object (Shortcuts_Member);
      begin
         Parse ("x-aclida-shortcuts");
      end Parse_Shortcuts_Value;

      ---------------------------------------------------------------------
      --  Documentation facts of info (ADR-0035, REQ-IRJSON-022): strict
      --  shapes (a wrong JSON type is a reader error), unknown members
      --  tolerated like everywhere else (section 3.5).
      ---------------------------------------------------------------------

      --  info.license {name, identifier?, url?}: the name is the license's
      --  identity, an object without it is a schema violation.
      --  @relation(REQ-IRJSON-022)
      procedure Parse_License_Value is
         Read_License : Model.License_Facts;

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "name" then
               Parse_String_Value (Read_License.Name);
            elsif Key_Text = "identifier" then
               Parse_String_Value (Read_License.Identifier);
            elsif Key_Text = "url" then
               Parse_String_Value (Read_License.Url);
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Parse ("license");
         if not Fail and then Length (Read_License.Name) = 0 then
            Fail_Now ("a license must carry its name");
         end if;
         if not Fail then
            Read_License.Present := True;
            Doc.License := Read_License;
         end if;
      end Parse_License_Value;

      --  info.contact {name?, url?, email?}: at least one member.
      --  @relation(REQ-IRJSON-022)
      procedure Parse_Contact_Value is
         Read_Contact : Model.Contact_Facts;

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "name" then
               Parse_String_Value (Read_Contact.Name);
            elsif Key_Text = "url" then
               Parse_String_Value (Read_Contact.Url);
            elsif Key_Text = "email" then
               Parse_String_Value (Read_Contact.Email);
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Parse ("contact");
         if not Fail
           and then Length (Read_Contact.Name) = 0
           and then Length (Read_Contact.Url) = 0
           and then Length (Read_Contact.Email) = 0
         then
            Fail_Now ("a contact must carry a name, a url or an email");
         end if;
         if not Fail then
            Read_Contact.Present := True;
            Doc.Contact := Read_Contact;
         end if;
      end Parse_Contact_Value;

      --  info.x-aclida-man {section?, title?, source?, manual?}: the
      --  declared man-page header defaults; a section outside 1..9 is a
      --  schema violation (the man section domain, ADR-0035).
      --  @relation(REQ-IRJSON-022)
      procedure Parse_Man_Value is
         Read_Man : Model.Man_Defaults;

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "section" then
               declare
                  Value : Integer;
               begin
                  Parse_Integer_Value (Value);
                  if not Fail then
                     if Value in 1 .. 9 then
                        Read_Man.Section := Value;
                     else
                        Fail_Now ("x-aclida-man.section must be a man section from 1 to 9");
                     end if;
                  end if;
               end;
            elsif Key_Text = "title" then
               Parse_String_Value (Read_Man.Title);
            elsif Key_Text = "source" then
               Parse_String_Value (Read_Man.Source);
            elsif Key_Text = "manual" then
               Parse_String_Value (Read_Man.Manual);
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Parse ("x-aclida-man");
         if not Fail then
            Doc.Man := Read_Man;
         end if;
      end Parse_Man_Value;

      ---------------------------------------------------------------------
      --  Info object (identity fields + root-only x-aclida-* facets)
      ---------------------------------------------------------------------

      procedure Parse_Info_Value is
         Seen_Keys : Key_Vectors.Vector;
         Key_Img   : Unbounded_String;
      begin
         Skip_Whitespace;
         if Peek /= '{' then
            Fail_Now ("expected a JSON object for info");
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Scan := Scan + 1;
            return;
         end if;
         loop
            Parse_Member_Head (Seen_Keys, Key_Img);
            if Fail then
               return;
            end if;
            declare
               Key_Text : constant String := To_String (Key_Img);
            begin
               if Key_Text = "title" then
                  Parse_String_Value (Doc.Title);
               elsif Key_Text = "summary" then
                  Parse_String_Value (Doc.Summary);
               elsif Key_Text = "version" then
                  Parse_String_Value (Doc.Version);
               elsif Key_Text = "x-aclida-env-prefix" then
                  declare
                     V : Unbounded_String;
                  begin
                     Parse_String_Value (V);
                     if not Fail then
                        Doc.Env_Prefix_Present := True;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-authors" then
                  --  ROOT-only author facet in registration order
                  --  (REQ-IRJSON-011); feeds FUNC-MAN-020.
                  Parse_String_Array (Doc.Authors, "x-aclida-authors");
               elsif Key_Text = "x-aclida-epilogue" then
                  Parse_String_Value (Doc.Epilogue);
               elsif Key_Text = "x-aclida-value-providers" then
                  --  Provider names, precedence order (REQ-MAN-015)
                  Parse_String_Array (Doc.Value_Providers, "x-aclida-value-providers");
               elsif Key_Text = "x-aclida-shortcuts" then
                  Parse_Shortcuts_Value;
               elsif Key_Text = "description" then
                  --  Base OpenCLI (ADR-0035): the root long description
                  Parse_String_Value (Doc.Description);
               elsif Key_Text = "license" then
                  Parse_License_Value;
               elsif Key_Text = "contact" then
                  Parse_Contact_Value;
               elsif Key_Text = "x-aclida-man" then
                  Parse_Man_Value;
               elsif Is_X_Member (Key_Text) then
                  Skip_Value;    --  open extension namespace, silent
               else
                  Add_Warning ("unknown member at " & Path_Bytes (1 .. Path_Length));
                  Skip_Value;    --  tolerated, observable (section 3.5)
               end if;
            end;
            exit when Fail;
            Close_Member;
            declare
               End_State : constant Member_Status := Next_Member_State;
            begin
               exit when End_State = Status_Object_End;
               if End_State = Status_Error then
                  return;
               end if;
            end;
         end loop;
      end Parse_Info_Value;
      ---------------------------------------------------------------------
      --  Option value holder (options[].arguments[].{name,required,arity})
      ---------------------------------------------------------------------

      --  The value surface members of a holder (REQ-IRJSON-018): "required"
      --  (False = optional value), x-aclida-delimiter and its
      --  x-aclida-delimiter-alternatives (each one character, otherwise the
      --  reader fails), x-aclida-word-capture, x-aclida-implicit-value; and
      --  the value itself (ADR-0033 §10.2): "acceptedValues",
      --  "x-aclida-type".
      type Holder_Surface is record
         Optional     : Boolean := False;
         Canonical    : Unbounded_String;
         Alternatives : Unbounded_String;
         Variadic     : Boolean := False;
         Implicit     : Unbounded_String;
         Accepted     : Model.String_Vectors.Vector;
         Value_Type   : Model.Type_Facts;
      end record;

      --  True when S holds exactly one UTF-8 encoded character.
      function Is_One_Character (S : String) return Boolean is
         Index : Positive := S'First;
         Code  : Uni.Code_Point;
         Ok    : Boolean;
      begin
         if S'Length = 0 then
            return False;
         end if;
         Uni.Decode_Next (S, Index, Code, Ok);
         return Ok and then Index = S'Last + 1;
      end Is_One_Character;

      --  @relation(REQ-IRJSON-012) @relation(REQ-IRJSON-018) @relation(REQ-MAN-010)
      procedure Parse_Holder_Value
        (Holder_Max : out Natural; Placeholder_Name : out Unbounded_String; Surface : out Holder_Surface)
      is
         Seen_Keys : Key_Vectors.Vector;
         Key_Img   : Unbounded_String;
      begin
         --  An absent arity object is the base default {1, 1} (ADR-0033
         --  §10.4).
         Holder_Max := 1;
         Placeholder_Name := Null_Unbounded_String;
         Surface := (others => <>);
         Skip_Whitespace;
         if Peek /= '{' then
            Fail_Now ("expected a JSON object for the value holder");
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Scan := Scan + 1;
            return;
         end if;
         loop
            Parse_Member_Head (Seen_Keys, Key_Img);
            if Fail then
               return;
            end if;
            declare
               Key_Text : constant String := To_String (Key_Img);
            begin
               if Key_Text = "arity" then
                  --  The maximum is per occurrence; absent = unbounded
                  --  (ADR-0033 §8).
                  declare
                     Minimum_Value : Natural;
                  begin
                     Parse_Arity_Value (Minimum_Value, Holder_Max);
                  end;
               elsif Key_Text = "acceptedValues" then
                  Parse_String_Array (Surface.Accepted, "acceptedValues");
               elsif Key_Text = "x-aclida-type" then
                  Parse_Type_Value (Surface.Value_Type);
               elsif Key_Text = "name" then
                  --  2026-09-24 amendment (REQ-IRJSON-012): the holder's
                  --  "name" IS the display placeholder (e.g. TIMEOUT); the
                  --  model carries it so the renderer shows the same <NAME>
                  --  spelling the help pipeline derives.  "required"
                  --  (value-requiredness) stays unconsumed.
                  Parse_String_Value (Placeholder_Name);
               elsif Key_Text = "required" then
                  --  Value-requiredness: "required": false is an optional
                  --  value (REQ-IRJSON-018); never the option's Required.
                  declare
                     B : Boolean;
                  begin
                     Parse_Bool_Value (B);
                     if not Fail then
                        Surface.Optional := not B;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-delimiter" then
                  Parse_String_Value (Surface.Canonical);
               elsif Key_Text = "x-aclida-delimiter-alternatives" then
                  declare
                     Alternatives : Model.String_Vectors.Vector;
                  begin
                     Parse_String_Array (Alternatives, "x-aclida-delimiter-alternatives");
                     if not Fail then
                        for K in 1 .. Natural (Model.String_Vectors.Length (Alternatives)) loop
                           declare
                              Alt : constant String := To_String (Model.String_Vectors.Element (Alternatives, K));
                           begin
                              if not Is_One_Character (Alt) then
                                 Push_Segment ("[" & Decimal_Image (K - 1) & "]");
                                 Fail_Now ("a delimiter alternative must be exactly one character");
                                 return;
                              end if;
                              Append (Surface.Alternatives, Alt);
                           end;
                        end loop;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-word-capture" then
                  declare
                     V : Unbounded_String;
                  begin
                     Parse_String_Value (V);
                     if not Fail then
                        --  "variadic" is the only emitted value (the default
                        --  One_Word is omitted); any other value is tolerated
                        --  as One_Word with a warning, like
                        --  x-aclida-occurrences (section 3.5).
                        Surface.Variadic := To_String (V) = "variadic";
                        if not Surface.Variadic then
                           Add_Warning ("unknown value """ & To_String (V) & """ at " & Path_Bytes (1 .. Path_Length));
                        end if;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-implicit-value" then
                  Parse_String_Value (Surface.Implicit);
               else
                  Skip_Unknown_Member (Key_Text);
               end if;
            end;
            exit when Fail;
            Close_Member;
            declare
               End_State : constant Member_Status := Next_Member_State;
            begin
               exit when End_State = Status_Object_End;
               if End_State = Status_Error then
                  return;
               end if;
            end;
         end loop;
      end Parse_Holder_Value;

      ---------------------------------------------------------------------
      --  Category object ({name, description}): option and command
      --  x-aclida-category (REQ-IRJSON-005)
      ---------------------------------------------------------------------

      procedure Parse_Category_Value (Name : in out Unbounded_String; Description : in out Unbounded_String) is
         Cat_Keys : Key_Vectors.Vector;
         Cat_Key  : Unbounded_String;
      begin
         Skip_Whitespace;
         if Peek /= '{' then
            Fail_Now ("expected a JSON object for a category");
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Scan := Scan + 1;
            return;
         end if;
         loop
            Parse_Member_Head (Cat_Keys, Cat_Key);
            exit when Fail;
            declare
               Son_Text : constant String := To_String (Cat_Key);
            begin
               if Son_Text = "name" then
                  Parse_String_Value (Name);
               elsif Son_Text = "description" then
                  --  2026-09-25 addendum: the description renders under the
                  --  group head.
                  Parse_String_Value (Description);
               else
                  Skip_Unknown_Member (Son_Text);
               end if;
            end;
            exit when Fail;
            Close_Member;
            declare
               End_State : constant Member_Status := Next_Member_State;
            begin
               exit when End_State /= Status_Comma;
            end;
         end loop;
      end Parse_Category_Value;

      -----------------------------------------------------------------
      --  Standalone environment entity (x-aclida-environments[];
      --  REQ-IRJSON-013; entry shape of ADR-0033 §6, camelCase keys).
      -----------------------------------------------------------------
      procedure Parse_Environment_Value (Env : in out Model.Environment_Node) is
         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "name" then
               Parse_String_Value (Env.Name);
            elsif Key_Text = "description" then
               Parse_String_Value (Env.Description);
            elsif Key_Text = "default" then
               Parse_String_Or_Array (Env.Default_Values, "default");
               Env.Default := First_Or_Empty (Env.Default_Values);
            elsif Key_Text = "defaultHint" then
               --  @relation(REQ-IRJSON-018) @relation(REQ-MAN-010)
               Parse_String_Value (Env.Default_Hint);
            elsif Key_Text = "allowed" then
               Parse_String_Value (Env.Allowed);
            elsif Key_Text = "type" then
               Parse_Type_Value (Env.Value_Type);
            elsif Key_Text = "sensitive" then
               Parse_Bool_Into (Env.Sensitive);
            elsif Key_Text = "allowEmpty" then
               Parse_Bool_Into (Env.Allow_Empty);
            elsif Key_Text = "required" then
               Parse_Bool_Into (Env.Required);
            elsif Key_Text = "hidden" then
               Parse_Bool_Into (Env.Hidden);
            elsif Key_Text = "category" then
               Parse_Category_Value (Env.Category_Name, Env.Category_Description);
            elsif Key_Text = "recursive" then
               --  @relation(REQ-IRJSON-017) @relation(FUNC-ENV-014)
               Parse_Bool_Into (Env.Inheritable);
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         --  Absent "recursive" = not inherited (the base default)
         Env.Inheritable := False;
         Parse ("an environment entry");
      end Parse_Environment_Value;

      ---------------------------------------------------------------------
      --  Option object (REQ-IRJSON-003 facets + x-aclida-* options set)
      ---------------------------------------------------------------------

      procedure Parse_Option_Value (Option : in out Model.Option_Node) is
         Seen_Keys   : Key_Vectors.Vector;
         Key_Img     : Unbounded_String;
         Holder_Seen : Natural := 0;
      begin
         --  Absent "recursive" = not inherited (the base default, ADR-0033
         --  §4)
         Option.Inheritable := False;
         Skip_Whitespace;
         if Peek /= '{' then
            Fail_Now ("expected a JSON object for an option");
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Scan := Scan + 1;
            return;
         end if;
         loop
            Parse_Member_Head (Seen_Keys, Key_Img);
            if Fail then
               return;
            end if;
            declare
               Key_Text : constant String := To_String (Key_Img);
            begin
               if Key_Text = "name" then
                  Parse_String_Value (Option.Name);
               elsif Key_Text = "description" then
                  Parse_String_Value (Option.Description);
               elsif Key_Text = "aliases" then
                  Parse_String_Array (Option.Aliases, "aliases");
               elsif Key_Text = "required" then
                  declare
                     B : Boolean;
                  begin
                     Parse_Bool_Value (B);
                     if not Fail then
                        Option.Required := B;
                     end if;
                  end;
               elsif Key_Text = "hidden" then
                  declare
                     B : Boolean;
                  begin
                     Parse_Bool_Value (B);
                     if not Fail then
                        Option.Hidden := B;
                     end if;
                  end;
               elsif Key_Text = "arguments" then
                  --  Value holder array: the FIRST holder defines the
                  --  option's value-placeholder arity (section 4.6 r19).
                  Skip_Whitespace;
                  if Peek /= '[' then
                     Fail_Now ("expected a JSON array for option arguments");
                     return;
                  end if;
                  Scan := Scan + 1;
                  Skip_Whitespace;
                  while Peek /= ']' and then not Fail loop
                     declare
                        Holder_Index : Natural := 0;
                     begin
                        loop
                           Push_Segment ("[" & Decimal_Image (Holder_Index) & "]");
                           declare
                              Holder_Maximum : Natural := 0;
                              Holder_Name    : Unbounded_String;
                              Surface        : Holder_Surface;
                           begin
                              Parse_Holder_Value (Holder_Maximum, Holder_Name, Surface);
                              if not Fail and then Holder_Seen = 0 then
                                 Option.Has_Value := True;
                                 Option.Value_Max := Holder_Maximum;
                                 --  The first holder's name is the display
                                 --  placeholder (REQ-IRJSON-012)
                                 Option.Placeholder := Holder_Name;
                                 --  Value surface: the first holder only
                                 --  (REQ-IRJSON-018)
                                 Option.Value_Optional := Surface.Optional;
                                 Option.Delimiters := Surface.Canonical & Surface.Alternatives;
                                 Option.Word_Capture_Variadic := Surface.Variadic;
                                 Option.Implicit_Value := Surface.Implicit;
                                 --  The value itself (ADR-0033 §10.2)
                                 Option.Accepted_Values := Surface.Accepted;
                                 Option.Value_Type := Surface.Value_Type;
                                 Holder_Seen := 1;
                              end if;
                           end;
                           Pop_Segment;
                           exit when Fail;
                           Holder_Index := Holder_Index + 1;
                           Advance_Array_Element;
                           exit when Fail or else Peek = ']';
                        end loop;
                     end;
                  end loop;
                  if Fail then
                     return;
                  end if;
                  Scan := Scan + 1;    --  ']'
               elsif Key_Text = "group" then
                  Skip_Value;              --  known-unused (help-side id)
               elsif Key_Text = "x-aclida-category" then
                  Parse_Category_Value (Option.Category_Name, Option.Category_Description);
               elsif Key_Text = "x-aclida-env" then
                  declare
                     V : Unbounded_String;
                  begin
                     Parse_String_Value (V);
                     if not Fail then
                        Option.Has_Env := True;
                        Option.Env_Name := V;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-env-allow-empty" then
                  declare
                     B : Boolean;
                  begin
                     Parse_Bool_Value (B);
                     if not Fail then
                        Option.Env_Allow_Empty := B;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-sensitive" then
                  declare
                     B : Boolean;
                  begin
                     Parse_Bool_Value (B);
                     if not Fail then
                        Option.Sensitive := B;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-allowed" then
                  declare
                     Allowed_Value : Unbounded_String;
                  begin
                     Parse_String_Value (Allowed_Value);
                     if not Fail then
                        Option.Has_Allowed := True;
                        Option.Allowed_Text := Allowed_Value;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-completion-hint" then
                  Parse_String_Value (Option.Completion_Hint);
               elsif Key_Text = "x-aclida-completion-provider" then
                  Parse_Bool_Into (Option.Completion_Provider);
               elsif Key_Text = "x-aclida-builtin" then
                  Parse_Bool_Into (Option.Builtin);
               elsif Key_Text = "x-aclida-occurrences" then
                  --  2026-09-28 (ADR-0029, REQ-IRJSON-014): emitted only
                  --  when not Single.  An unknown value is tolerated
                  --  content (tech spec section 3.5): read as Single and
                  --  surfaced as a --verbose warning.
                  declare
                     Policy_Value : Unbounded_String;
                  begin
                     Parse_String_Value (Policy_Value);
                     if not Fail then
                        if To_String (Policy_Value) = "repeatable" then
                           Option.Occurrences := Model.Policy_Repeatable;
                        elsif To_String (Policy_Value) = "last-wins" then
                           Option.Occurrences := Model.Policy_Last_Wins;
                        else
                           Option.Occurrences := Model.Policy_Single;
                           Add_Warning
                             ("unknown value """ & To_String (Policy_Value) & """ at " & Path_Bytes (1 .. Path_Length));
                        end if;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-no-negation" then
                  declare
                     Flag_Value : Boolean;
                  begin
                     Parse_Bool_Value (Flag_Value);
                     if not Fail then
                        Option.No_Negation := Flag_Value;
                     end if;
                  end;
               elsif Key_Text = "recursive" then
                  --  Base OpenCLI inheritance (REQ-IRJSON-017, ADR-0033 §4)
                  Parse_Bool_Into (Option.Inheritable);
               elsif Key_Text = "x-aclida-default" then
                  --  A string or an array of strings (ADR-0033 §4); every value is
                  --  kept (the renderers join them, FUNC-HELP-007), the first one
                  --  also in Default_Value.
                  Parse_String_Or_Array (Option.Default_Values, "x-aclida-default");
                  Option.Default_Value := First_Or_Empty (Option.Default_Values);
               elsif Key_Text = "x-aclida-default-hint" then
                  --  Display-only default text (REQ-IRJSON-018)
                  Parse_String_Value (Option.Default_Hint);
               elsif Key_Text = "x-aclida-deprecated" then
                  declare
                     B : Boolean;
                  begin
                     Parse_Bool_Value (B);
                     if not Fail then
                        Option.Deprecated := B;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-deprecation-message" then
                  declare
                     V : Unbounded_String;
                  begin
                     Parse_String_Value (V);
                     if not Fail then
                        Option.Deprecation_Message := V;
                     end if;
                  end;
               elsif Is_X_Member (Key_Text) then
                  Skip_Value;    --  extension namespace, silent
               else
                  Add_Warning ("unknown member at " & Path_Bytes (1 .. Path_Length));
                  Skip_Value;
               end if;
            end;
            exit when Fail;
            Close_Member;
            declare
               End_State : constant Member_Status := Next_Member_State;
            begin
               exit when End_State = Status_Object_End;
               if End_State = Status_Error then
                  return;
               end if;
            end;
         end loop;
      end Parse_Option_Value;

      ---------------------------------------------------------------------
      --  Positional argument object
      ---------------------------------------------------------------------

      procedure Parse_Argument_Value (Argument : in out Model.Argument_Node) is
         Arity_Seen : Boolean := False;

         procedure Member (Key_Text : String) is
         begin
            if Key_Text = "name" then
               Parse_String_Value (Argument.Name);
            elsif Key_Text = "description" then
               Parse_String_Value (Argument.Description);
            elsif Key_Text = "required" then
               Parse_Bool_Into (Argument.Required);
            elsif Key_Text = "hidden" then
               Parse_Bool_Into (Argument.Hidden);
            elsif Key_Text = "arity" then
               --  Total count; absent maximum = unbounded (ADR-0033 §8)
               Parse_Arity_Value (Argument.Arity_Min, Argument.Arity_Max);
               Arity_Seen := True;
            elsif Key_Text = "acceptedValues" then
               Parse_String_Array (Argument.Accepted_Values, "acceptedValues");
            elsif Key_Text = "x-aclida-type" then
               --  The positional's kind (FUNC-MKDN-009, ADR-0033 §6)
               Parse_Type_Value (Argument.Value_Type);
               if not Fail then
                  Argument.Has_Kind := Length (Argument.Value_Type.Kind) > 0;
                  Argument.Kind := Argument.Value_Type.Kind;
               end if;
            elsif Key_Text = "x-aclida-env" then
               --  The positional's effective env fallback (REQ-IRJSON-012),
               --  rendered verbatim (REQ-MAN-007, REQ-MAN-009)
               Parse_String_Value (Argument.Env_Name);
               Argument.Has_Env := not Fail;
            elsif Key_Text = "x-aclida-default" then
               Parse_String_Or_Array (Argument.Default_Values, "x-aclida-default");
            elsif Key_Text = "x-aclida-default-hint" then
               Parse_String_Value (Argument.Default_Hint);
            elsif Key_Text = "x-aclida-allowed" then
               Parse_String_Value (Argument.Allowed_Text);
            elsif Key_Text = "x-aclida-completion-hint" then
               Parse_String_Value (Argument.Completion_Hint);
            elsif Key_Text = "x-aclida-completion-provider" then
               Parse_Bool_Into (Argument.Completion_Provider);
            elsif Key_Text = "x-aclida-sensitive" then
               Parse_Bool_Into (Argument.Sensitive);
            elsif Key_Text = "x-aclida-deprecated" then
               Parse_Bool_Into (Argument.Deprecated);
            elsif Key_Text = "x-aclida-deprecation-message" then
               Parse_String_Value (Argument.Deprecation_Message);
            elsif Key_Text = "x-aclida-category" then
               Parse_Category_Value (Argument.Category_Name, Argument.Category_Description);
            else
               Skip_Unknown_Member (Key_Text);
            end if;
         end Member;

         procedure Parse is new Parse_Object (Member);
      begin
         Parse ("a positional argument");
         --  An absent arity object is the base default {1, 1} (ADR-0033
         --  §10.4).
         if not Arity_Seen then
            Argument.Arity_Min := 1;
            Argument.Arity_Max := 1;
         end if;
      end Parse_Argument_Value;

      ---------------------------------------------------------------------
      --  Exit-code entry object ({code, description})
      ---------------------------------------------------------------------

      --  @relation(FUNC-MAN-025)
      procedure Parse_Exit_Code_Value (Entry_Node : out Model.Exit_Code_Node) is
         Seen_Keys  : Key_Vectors.Vector;
         Key_Img    : Unbounded_String;
         Entry_Read : Model.Exit_Code_Node := (Code => 0, others => <>);
         Code_Seen  : Boolean := False;
      begin
         Skip_Whitespace;
         if Peek /= '{' then
            Fail_Now ("expected a JSON object for an exit code entry");
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Fail_Now ("exit code entry must carry its code");
            return;
         end if;
         loop
            Parse_Member_Head (Seen_Keys, Key_Img);
            if Fail then
               return;
            end if;
            declare
               Key_Text : constant String := To_String (Key_Img);
            begin
               if Key_Text = "code" then
                  --  Signed: an application may declare a negative exit
                  --  status (REQ-IRJSON-004)
                  Parse_Integer_Value (Entry_Read.Code);
                  Code_Seen := True;
               elsif Key_Text = "description" then
                  Parse_String_Value (Entry_Read.Description);
               else
                  Skip_Unknown_Member (Key_Text);
               end if;
            end;
            exit when Fail;
            Close_Member;
            declare
               End_State : constant Member_Status := Next_Member_State;
            begin
               exit when End_State = Status_Object_End;
               if End_State = Status_Error then
                  return;
               end if;
            end;
         end loop;
         --  The code is the entry's identity: an entry without one is a
         --  schema violation, as the empty object above (never a silent 0
         --  documented as a fact, REQ-MAN-008).
         if not Fail and then not Code_Seen then
            Fail_Now ("exit code entry must carry its code");
         end if;
         if not Fail then
            Entry_Node := Entry_Read;
         end if;
      end Parse_Exit_Code_Value;

      ---------------------------------------------------------------------
      --  Example entry: {command, description} object (superset annex) or
      --  a plain command string (OpenCLI 0.1)
      ---------------------------------------------------------------------

      --  @relation(REQ-IRJSON-016)
      procedure Parse_Example_Value (Entry_Node : out Model.Example_Node) is
         Seen_Keys  : Key_Vectors.Vector;
         Key_Img    : Unbounded_String;
         Entry_Read : Model.Example_Node;
      begin
         Entry_Node := Entry_Read;
         Skip_Whitespace;
         if Peek = '"' then
            Parse_String_Value (Entry_Node.Command);
            return;
         elsif Peek /= '{' then
            Fail_Now ("expected a JSON object or string for an example entry");
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Fail_Now ("example entry must carry its command");
            return;
         end if;
         loop
            Parse_Member_Head (Seen_Keys, Key_Img);
            if Fail then
               return;
            end if;
            declare
               Key_Text : constant String := To_String (Key_Img);
            begin
               if Key_Text = "command" then
                  Parse_String_Value (Entry_Read.Command);
               elsif Key_Text = "description" then
                  Parse_String_Value (Entry_Read.Description);
               else
                  Skip_Unknown_Member (Key_Text);
               end if;
            end;
            exit when Fail;
            Close_Member;
            declare
               End_State : constant Member_Status := Next_Member_State;
            begin
               exit when End_State = Status_Object_End;
               if End_State = Status_Error then
                  return;
               end if;
            end;
         end loop;
         if not Fail then
            Entry_Node := Entry_Read;
         end if;
      end Parse_Example_Value;

      ---------------------------------------------------------------------
      --  Documentation facts of a command (ADR-0035, REQ-IRJSON-022)
      ---------------------------------------------------------------------

      --  x-aclida-files [{path, description?}]: the path is required.
      --  @relation(REQ-IRJSON-022)
      procedure Parse_Files_Value (Node : Model.Command_Ptr) is
         procedure File_Element (Index : Natural) is
            pragma Unreferenced (Index);
            Read_File : Model.File_Node;

            procedure Member (Key_Text : String) is
            begin
               if Key_Text = "path" then
                  Parse_String_Value (Read_File.Path);
               elsif Key_Text = "description" then
                  Parse_String_Value (Read_File.Description);
               else
                  Skip_Unknown_Member (Key_Text);
               end if;
            end Member;

            procedure Parse is new Parse_Object (Member);
         begin
            Parse ("a file entry");
            if not Fail and then Length (Read_File.Path) = 0 then
               Fail_Now ("a file entry must carry its path");
            end if;
            if not Fail then
               Node.all.Files.Append (Read_File);
            end if;
         end File_Element;

         procedure Parse_Files is new Parse_Array (File_Element);
      begin
         Parse_Files ("x-aclida-files");
      end Parse_Files_Value;

      --  x-aclida-custom-sections [{title, content}]: both required.
      --  @relation(REQ-IRJSON-022)
      procedure Parse_Custom_Sections_Value (Node : Model.Command_Ptr) is
         procedure Section_Element (Index : Natural) is
            pragma Unreferenced (Index);
            Read_Section : Model.Custom_Section_Node;

            procedure Member (Key_Text : String) is
            begin
               if Key_Text = "title" then
                  Parse_String_Value (Read_Section.Title);
               elsif Key_Text = "content" then
                  Parse_String_Value (Read_Section.Content);
               else
                  Skip_Unknown_Member (Key_Text);
               end if;
            end Member;

            procedure Parse is new Parse_Object (Member);
         begin
            Parse ("a custom section");
            if not Fail and then (Length (Read_Section.Title) = 0 or else Length (Read_Section.Content) = 0) then
               Fail_Now ("a custom section must carry its title and its content");
            end if;
            if not Fail then
               Node.all.Custom_Sections.Append (Read_Section);
            end if;
         end Section_Element;

         procedure Parse_Sections is new Parse_Array (Section_Element);
      begin
         Parse_Sections ("x-aclida-custom-sections");
      end Parse_Custom_Sections_Value;

      ---------------------------------------------------------------------
      --  Command node (recursive)
      ---------------------------------------------------------------------

      procedure Parse_Command_Value (Node : Model.Command_Ptr) is
         Seen_Keys : Key_Vectors.Vector;
         Key_Img   : Unbounded_String;
      begin
         Skip_Whitespace;
         if Peek /= '{' then
            Fail_Now ("expected a JSON object for a command");
            return;
         end if;
         Scan := Scan + 1;
         Skip_Whitespace;
         if Peek = '}' then
            Scan := Scan + 1;
            return;
         end if;
         loop
            Parse_Member_Head (Seen_Keys, Key_Img);
            if Fail then
               return;
            end if;
            declare
               Key_Text : constant String := To_String (Key_Img);
            begin
               if Key_Text = "name" then
                  Parse_String_Value (Node.all.Name);
               elsif Key_Text = "description" then
                  Parse_String_Value (Node.all.Description);
               elsif Key_Text = "x-aclida-long-description" then
                  Parse_String_Value (Node.all.Long_Description);
               elsif Key_Text = "x-aclida-deprecation-message" then
                  Parse_String_Value (Node.all.Deprecation_Message);
               elsif Key_Text = "aliases" then
                  Parse_String_Array (Node.all.Aliases, "aliases");
               elsif Key_Text = "hidden" then
                  declare
                     B : Boolean;
                  begin
                     Parse_Bool_Value (B);
                     if not Fail then
                        Node.all.Hidden := B;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-deprecated" then
                  Parse_Bool_Into (Node.all.Deprecated);
               elsif Key_Text = "x-aclida-builtin" then
                  Parse_Bool_Into (Node.all.Builtin);
               elsif Key_Text = "x-aclida-parsing-mode" then
                  --  direct | hybrid | topic (normal is never emitted); an
                  --  unknown value is read as normal with a warning
                  --  (tolerated content, section 3.5).
                  declare
                     V : Unbounded_String;
                  begin
                     Parse_String_Value (V);
                     if not Fail then
                        if To_String (V) = "direct" then
                           Node.all.Mode_Is_Direct := True;
                        elsif To_String (V) = "hybrid" then
                           Node.all.Mode_Is_Hybrid := True;
                        elsif To_String (V) = "topic" then
                           Node.all.Mode_Is_Topic := True;
                        elsif To_String (V) /= "normal" then
                           Add_Warning ("unknown value """ & To_String (V) & """ at " & Path_Bytes (1 .. Path_Length));
                        end if;
                     end if;
                  end;
               elsif Key_Text = "metadata" then
                  --  Base OpenCLI metadata (root, ADR-0033 §3)
                  declare
                     procedure Metadata_Element (Index : Natural) is
                        pragma Unreferenced (Index);
                        Pair : Model.Metadata_Node;

                        procedure Pair_Member (Pair_Key : String) is
                        begin
                           if Pair_Key = "name" then
                              Parse_String_Value (Pair.Name);
                           elsif Pair_Key = "value" then
                              Parse_String_Value (Pair.Value);
                           else
                              Skip_Unknown_Member (Pair_Key);
                           end if;
                        end Pair_Member;

                        procedure Parse_Pair is new Parse_Object (Pair_Member);
                     begin
                        Parse_Pair ("a metadata entry");
                        if not Fail then
                           Node.all.Metadata.Append (Pair);
                        end if;
                     end Metadata_Element;

                     procedure Parse_Metadata is new Parse_Array (Metadata_Element);
                  begin
                     Parse_Metadata ("metadata");
                  end;
               elsif Key_Text = "options" then
                  Skip_Whitespace;
                  if Peek /= '[' then
                     Fail_Now ("expected a JSON array for options");
                     return;
                  end if;
                  Scan := Scan + 1;
                  Skip_Whitespace;
                  while Peek /= ']' and then not Fail loop
                     declare
                        Option_Index : Natural := 0;
                     begin
                        loop
                           Push_Segment ("[" & Decimal_Image (Option_Index) & "]");
                           declare
                              New_Option : Model.Option_Node;
                           begin
                              Parse_Option_Value (New_Option);
                              if not Fail then
                                 Model.Option_Vectors.Append (Node.all.Options, New_Option);
                              end if;
                           end;
                           Pop_Segment;
                           exit when Fail;
                           Option_Index := Option_Index + 1;
                           Advance_Array_Element;
                           exit when Fail or else Peek = ']';
                        end loop;
                     end;
                  end loop;
                  if Fail then
                     return;
                  end if;
                  Scan := Scan + 1;    --  ']'
               elsif Key_Text = "arguments" then
                  Skip_Whitespace;
                  if Peek /= '[' then
                     Fail_Now ("expected a JSON array for arguments");
                     return;
                  end if;
                  Scan := Scan + 1;
                  Skip_Whitespace;
                  while Peek /= ']' and then not Fail loop
                     declare
                        Arg_Index : Natural := 0;
                     begin
                        loop
                           Push_Segment ("[" & Decimal_Image (Arg_Index) & "]");
                           declare
                              New_Argument : Model.Argument_Node;
                           begin
                              Parse_Argument_Value (New_Argument);
                              if not Fail then
                                 Model.Argument_Vectors.Append (Node.all.Arguments, New_Argument);
                              end if;
                           end;
                           Pop_Segment;
                           exit when Fail;
                           Arg_Index := Arg_Index + 1;
                           Advance_Array_Element;
                           exit when Fail or else Peek = ']';
                        end loop;
                     end;
                  end loop;
                  if Fail then
                     return;
                  end if;
                  Scan := Scan + 1;    --  ']'
               elsif Key_Text = "commands" then
                  --  Arbitrary-depth recursion (registration order kept).
                  Skip_Whitespace;
                  if Peek /= '[' then
                     Fail_Now ("expected a JSON array for commands");
                     return;
                  end if;
                  Scan := Scan + 1;
                  Skip_Whitespace;
                  while Peek /= ']' and then not Fail loop
                     declare
                        Sub_Index : Natural := 0;
                     begin
                        loop
                           Push_Segment ("[" & Decimal_Image (Sub_Index) & "]");
                           declare
                              New_Cmd : constant Model.Command_Ptr := new Model.Command_Node'(others => <>);
                           begin
                              Parse_Command_Value (New_Cmd);
                              if not Fail then
                                 Model.Command_Ptr_Vectors.Append (Node.all.Subcommands, New_Cmd);
                              end if;
                           end;
                           Pop_Segment;
                           exit when Fail;
                           Sub_Index := Sub_Index + 1;
                           Advance_Array_Element;
                           exit when Fail or else Peek = ']';
                        end loop;
                     end;
                  end loop;
                  if Fail then
                     return;
                  end if;
                  Scan := Scan + 1;    --  ']'
               elsif Key_Text = "exitCodes" then
                  Skip_Whitespace;
                  if Peek /= '[' then
                     Fail_Now ("expected a JSON array for exitCodes");
                     return;
                  end if;
                  Scan := Scan + 1;
                  Skip_Whitespace;
                  while Peek /= ']' and then not Fail loop
                     declare
                        Code_Index : Natural := 0;
                     begin
                        loop
                           Push_Segment ("[" & Decimal_Image (Code_Index) & "]");
                           declare
                              New_Entry : Model.Exit_Code_Node;
                           begin
                              Parse_Exit_Code_Value (New_Entry);
                              if not Fail then
                                 Model.Exit_Code_Vectors.Append (Node.all.Exit_Codes, New_Entry);
                              end if;
                           end;
                           Pop_Segment;
                           exit when Fail;
                           Code_Index := Code_Index + 1;
                           Advance_Array_Element;
                           exit when Fail or else Peek = ']';
                        end loop;
                     end;
                  end loop;
                  if Fail then
                     return;
                  end if;
                  Scan := Scan + 1;    --  ']'
               elsif Key_Text = "x-aclida-examples" or else Key_Text = "examples" then
                  --  Usage examples, declaration order (REQ-IRJSON-016).
                  Skip_Whitespace;
                  if Peek /= '[' then
                     Fail_Now ("expected a JSON array for " & Key_Text);
                     return;
                  end if;
                  Scan := Scan + 1;
                  Skip_Whitespace;
                  while Peek /= ']' and then not Fail loop
                     declare
                        Example_Index : Natural := 0;
                     begin
                        loop
                           Push_Segment ("[" & Decimal_Image (Example_Index) & "]");
                           declare
                              New_Entry : Model.Example_Node;
                           begin
                              Parse_Example_Value (New_Entry);
                              if not Fail then
                                 Model.Example_Vectors.Append (Node.all.Examples, New_Entry);
                              end if;
                           end;
                           Pop_Segment;
                           exit when Fail;
                           Example_Index := Example_Index + 1;
                           Advance_Array_Element;
                           exit when Fail or else Peek = ']';
                        end loop;
                     end;
                  end loop;
                  if Fail then
                     return;
                  end if;
                  Scan := Scan + 1;    --  ']'
               elsif Key_Text = "x-aclida-constraints" then
                  --  The constraints declared on this command, registration
                  --  order (REQ-IRJSON-021, REQ-MAN-012, ADR-0034)
                  declare
                     procedure Constraint_Element (Index : Natural) is
                        pragma Unreferenced (Index);
                        New_Constraint : Model.Constraint_Node;
                     begin
                        Parse_Constraint_Value (New_Constraint);
                        if not Fail then
                           Model.Constraint_Vectors.Append (Node.all.Constraints, New_Constraint);
                        end if;
                     end Constraint_Element;

                     procedure Parse_Constraints is new Parse_Array (Constraint_Element);
                  begin
                     Parse_Constraints ("x-aclida-constraints");
                  end;
                  if Fail then
                     return;
                  end if;
               elsif Key_Text = "x-aclida-environments" then
                  --  2026-09-24 amendment (REQ-IRJSON-013): standalone
                  --  environment entities declared on THIS command
                  --  (FUNC-ENV-014: any node may carry some), registration
                  --  order.
                  declare
                     procedure Environment_Element (Index : Natural) is
                        pragma Unreferenced (Index);
                        New_Env : Model.Environment_Node;
                     begin
                        Parse_Environment_Value (New_Env);
                        if not Fail then
                           Model.Environment_Vectors.Append (Node.all.Environments, New_Env);
                        end if;
                     end Environment_Element;

                     procedure Parse_Environments is new Parse_Array (Environment_Element);
                  begin
                     Parse_Environments ("x-aclida-environments");
                  end;
                  if Fail then
                     return;
                  end if;
               elsif Key_Text = "x-aclida-category" then
                  --  The command's own category (REQ-IRJSON-005), for the
                  --  Markdown Commands grouping (FUNC-MKDN-010)
                  Parse_Category_Value (Node.all.Category_Name, Node.all.Category_Description);
               elsif Key_Text = "x-aclida-see-also" then
                  --  ADR-0035: kept verbatim; one the page-reference
                  --  parser rejects is rendered as a bare name (warning).
                  declare
                     First_New : constant Positive := Natural (Node.all.See_Also.Length) + 1;
                  begin
                     Parse_String_Array (Node.all.See_Also, "x-aclida-see-also");
                     if not Fail then
                        for Index in First_New .. Natural (Node.all.See_Also.Length) loop
                           declare
                              Spec    : constant String := To_String (Node.all.See_Also.Element (Index));
                              Name    : Unbounded_String;
                              Section : Model.Declared_Man_Section;
                           begin
                              if not Model.Parse_Page_Reference (Spec, Name, Section) then
                                 Add_Warning
                                   ("SEE ALSO reference """
                                    & Spec
                                    & """ is not NAME or NAME(S) with S from 1 to 9 (rendered as a bare name) at "
                                    & Path_Bytes (1 .. Path_Length)
                                    & "["
                                    & Decimal_Image (Index - First_New)
                                    & "]");
                              end if;
                           end;
                        end loop;
                     end if;
                  end;
               elsif Key_Text = "x-aclida-files" then
                  Parse_Files_Value (Node);
               elsif Key_Text = "x-aclida-standards" then
                  Parse_String_Array (Node.all.Standards, "x-aclida-standards");
               elsif Key_Text = "x-aclida-bugs" then
                  Parse_String_Value (Node.all.Bugs);
               elsif Key_Text = "x-aclida-history" then
                  Parse_String_Value (Node.all.History);
               elsif Key_Text = "x-aclida-custom-sections" then
                  Parse_Custom_Sections_Value (Node);
               elsif Key_Text = "x-aclida-builtin-role" then
                  --  ADR-0035: read, not rendered; an unknown role is kept
                  --  with a warning (tolerated content, section 3.5).
                  Parse_String_Value (Node.all.Builtin_Role);
                  if not Fail and then not Model.Is_Known_Builtin_Role (To_String (Node.all.Builtin_Role)) then
                     Add_Warning
                       ("unknown value """
                        & To_String (Node.all.Builtin_Role)
                        & """ at "
                        & Path_Bytes (1 .. Path_Length));
                  end if;
               elsif Is_X_Member (Key_Text) then
                  Skip_Value;    --  tolerated silently ...
                  Node.all.Unknown_X_Count := Node.all.Unknown_X_Count + 1;
               else
                  Add_Warning ("unknown member at " & Path_Bytes (1 .. Path_Length));
                  Skip_Value;    --  ... and observable (section 3.5)
               end if;
            end;
            exit when Fail;
            Close_Member;
            declare
               End_State : constant Member_Status := Next_Member_State;
            begin
               exit when End_State = Status_Object_End;
               if End_State = Status_Error then
                  return;
               end if;
            end;
         end loop;
      end Parse_Command_Value;

      ---------------------------------------------------------------------
      --  Derivations after a successful read (ADR-0033 §3, §10.12)
      ---------------------------------------------------------------------

      --  On Node: lists the built-in recursive options of its ancestors
      --  (Inherited; --help, emitted once on the root) among its own
      --  options when it declares no option of the same name — the
      --  renderers' treatment of the per-command help, unchanged — and
      --  derives its env-name list from its own options' and positionals'
      --  x-aclida-env (the dump carries no roll-up).  Then the children,
      --  with Node's own built-in recursive options added to Inherited.
      --  The recursion follows the tree the parser built.
      procedure Derive (Node : Model.Command_Ptr; Inherited : Model.Option_Vectors.Vector) is
         Passed_Down : Model.Option_Vectors.Vector := Inherited;

         function Listed (Options : Model.Option_Vectors.Vector; Name : Unbounded_String) return Boolean
         is (for some O of Options => O.Name = Name);

         procedure Add_Env_Name (Name : Unbounded_String) is
         begin
            if not (for some N of Node.all.Env_Names => N = Name) then
               Node.all.Env_Names.Append (Name);
            end if;
         end Add_Env_Name;
      begin
         for O of Node.all.Options loop
            if O.Builtin and then O.Inheritable and then not Listed (Passed_Down, O.Name) then
               Passed_Down.Append (O);
            end if;
         end loop;
         for O of Inherited loop
            if not Listed (Node.all.Options, O.Name) then
               Node.all.Options.Append (O);
            end if;
         end loop;

         Node.all.Env_Names.Clear;
         for O of Node.all.Options loop
            if O.Has_Env then
               Add_Env_Name (O.Env_Name);
            end if;
         end loop;
         for A of Node.all.Arguments loop
            if A.Has_Env then
               Add_Env_Name (A.Env_Name);
            end if;
         end loop;

         for Child of Node.all.Subcommands loop
            Derive (Child, Passed_Down);
         end loop;
      end Derive;

      ---------------------------------------------------------------------
      --  Read: envelope gate + the command tree
      ---------------------------------------------------------------------

   begin
      Path_Bytes (1) := '$';
      Skip_Whitespace;
      if Peek /= '{' then
         Fail_Now ("the dump document must be a JSON object (aclida-2 envelope)");
      end if;
      if Fail then
         return Parser_Results.Failure (Err);
      end if;
      Scan := Scan + 1;    --  consume '{'

      declare
         Envelope_Keys : Key_Vectors.Vector;
         Key_Img       : Unbounded_String;
         Seen_Opencli  : Boolean := False;
         Seen_Schema   : Boolean := False;
         Seen_Info     : Boolean := False;
         Seen_Command  : Boolean := False;

         --  Quote-wraps Text for marker diagnostics.
         function Quoted (Text : String) return String
         is ('"' & Text & '"');

         --  One envelope marker decode + strict value gate.
         procedure Decode_Marker (Expected : String; Marker_Name : String);
         procedure Decode_Marker (Expected : String; Marker_Name : String) is
            V : Unbounded_String;
         begin
            Parse_String_Value (V);
            if Fail then
               return;
            end if;
            if Marker_Name = "schema" and then To_String (V) = "aclida-1" then
               --  The retired dialect (ADR-0033): no compatibility layer.
               Fail_Now
                 ("unsupported schema marker value ""aclida-1"" (expected "
                  & Quoted (Expected)
                  & "): the aclida-1 dialect is retired (ADR-0033); regenerate"
                  & " the dump with the __dump-registry of a current producer");
               return;
            elsif To_String (V) /= Expected then
               Fail_Now
                 ("unsupported "
                  & Marker_Name
                  & " marker value "
                  & Quoted (To_String (V))
                  & " (expected "
                  & Quoted (Expected)
                  & ")");
               return;
            end if;
            if Marker_Name = "opencli" then
               Doc.Opencli_Version := V;
            else
               Doc.Schema_Version := V;
            end if;
         end Decode_Marker;

      begin
         Skip_Whitespace;
         if Peek = '}' then
            Scan := Scan + 1;    --  empty document object

         else
            loop
               Parse_Member_Head (Envelope_Keys, Key_Img);
               if Fail then
                  return Parser_Results.Failure (Err);
               end if;
               declare
                  Key_Text : constant String := To_String (Key_Img);
               begin
                  if Key_Text = "opencli" then
                     Decode_Marker (Expected_Opencli_Version, "opencli");
                     Seen_Opencli := True;
                  elsif Key_Text = "schema" then
                     Decode_Marker (Expected_Schema_Version, "schema");
                     Seen_Schema := True;
                  elsif Key_Text = "info" then
                     Parse_Info_Value;
                     Seen_Info := True;
                  elsif Key_Text = "command" then
                     Doc.Root := new Model.Command_Node'(others => <>);
                     Parse_Command_Value (Doc.Root);
                     Seen_Command := True;
                  elsif Key_Text = "conventions" then
                     --  OpenCLI base parsing conventions (fixed in Aclida,
                     --  REQ-IRJSON-002): known, not rendered
                     Skip_Value;
                  elsif Is_X_Member (Key_Text) then
                     Skip_Value;   --  tolerated silently at envelope level
                  else
                     Add_Warning ("unknown member at " & Path_Bytes (1 .. Path_Length));
                     Skip_Value;
                  end if;
               end;
               if Fail then
                  return Parser_Results.Failure (Err);
               end if;
               Close_Member;
               declare
                  End_State : constant Member_Status := Next_Member_State;
               begin
                  exit when End_State = Status_Object_End;
                  if End_State = Status_Error then
                     return Parser_Results.Failure (Err);
                  end if;
               end;
            end loop;
         end if;

         if not (Seen_Opencli and then Seen_Schema and then Seen_Info and then Seen_Command) then
            Fail_Now ("envelope must carry exactly the opencli, schema, info and" & " command members");
         end if;
      end;

      if Fail then
         return Parser_Results.Failure (Err);
      end if;

      --  Only whitespace may follow the top-level object.
      Skip_Whitespace;
      if Scan <= Data'Last then
         Fail_Now ("trailing content after the top-level JSON object");
      end if;

      if Fail then
         return Parser_Results.Failure (Err);
      end if;

      Derive (Doc.Root, Model.Option_Vectors.Empty_Vector);
      Doc.Unknown_Member_Warnings := Warnings;
      return Parser_Results.Success (Doc);
   end Read;

end Aclida_Docgen.Json_Reader;
