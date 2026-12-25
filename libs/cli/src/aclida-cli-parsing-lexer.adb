-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Lexer - Command-Line Lexical Analyzer (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Diagnostic_Token_Cuts;
with Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8_Lemmas;
with String_Types; use String_Types;

package body Aclida.CLI.Parsing.Lexer
  with SPARK_Mode
is
   use Aclida.CLI.Short_Names;

   --  The sequence that follows a well-formed sequence of S starts one.  The
   --  lemma is static ghost: proved, never run.
   procedure Lemma_Next_Start (S : Aclida.UTF_8.UTF_8_String; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    =>
       Offset < S'Length
       and then Aclida.UTF_8.Sequence_Width_At (S, Offset) > 0
       and then Aclida.UTF_8.Sequence_Width_At (S, Offset) < S'Length - Offset,
     Post   => Aclida.UTF_8.Sequence_Width_At (S, Offset + Aclida.UTF_8.Sequence_Width_At (S, Offset)) > 0
   is
   begin
      Aclida.UTF_8_Lemmas.Lemma_Next_Sequence (S, Offset);
   end Lemma_Next_Start;

   --  Number of code points of a UTF-8 text: one per sequence, each sequence
   --  of Aclida.UTF_8.Sequence_Width_At octets (well-formed by the subtype).
   function Code_Point_Count (S : Aclida.UTF_8.UTF_8_String) return Natural is
      Count  : Natural := 0;
      Offset : Natural := 0;
   begin
      while Offset < S'Length loop
         pragma Loop_Invariant (Count <= Offset);
         pragma Loop_Invariant (Aclida.UTF_8.Sequence_Width_At (S, Offset) > 0);
         pragma Loop_Variant (Increases => Offset);
         if Offset + Aclida.UTF_8.Sequence_Width_At (S, Offset) < S'Length then
            Lemma_Next_Start (S, Offset);
         end if;
         Offset := Offset + Aclida.UTF_8.Sequence_Width_At (S, Offset);
         Count := Count + 1;
      end loop;
      return Count;
   end Code_Point_Count;

   --  Character_Type counterparts of common ASCII control characters, used
   --  whenever Extract_Word builds a word octet by octet.  Constructed from
   --  Universal_Integer code points (HT=9, LF=10, CR=13).
   HT_CT : constant Character_Type := Character_Type'Val (9);
   LF_CT : constant Character_Type := Character_Type'Val (10);
   CR_CT : constant Character_Type := Character_Type'Val (13);

   --  Whitespace recognised by the lexer: SP / HT / LF / CR.  Deliberately
   --  narrower than String_Types whitespace (which also accepts VT/FF and
   --  Unicode space separators) so token boundaries stay stable.
   function Is_Whitespace (C : Character) return Boolean
   is (C = ' ' or else C = HT_CT or else C = LF_CT or else C = CR_CT);

   ---------------------------------------------------------------------------
   --  Error_Of Implementation
   ---------------------------------------------------------------------------

   function Error_Of (Result : Tokenize_Result) return Parse_Diagnostic
   is (Result.Error);

   ---------------------------------------------------------------------------
   --  Internal Helper Functions
   ---------------------------------------------------------------------------

   --  The octet at position I of S (1-based, whatever the bounds of S).  The
   --  lexer reads its text octet by octet: every character it tests is ASCII,
   --  and an ASCII octet never belongs to a multi-octet sequence.
   function Byte (S : Aclida.UTF_8.UTF_8_String; I : Positive) return Character
   is (S (S'First + (I - 1)))
   with Pre => I <= S'Length;

   --  The octets From .. To of S, 1-based and inclusive; empty when To < From.
   --  The cut is made between two boundaries of S, so it is well-formed text.
   function Part (S : Aclida.UTF_8.UTF_8_String; From : Positive; To : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Pre  =>
       To <= S'Length
       and then (To < From
                 or else (Boundary_Cuts.Is_Boundary (S, From - 1) and then Boundary_Cuts.Is_Boundary (S, To))),
     Post =>
       Part'Result'Length = (if To < From then 0 else To - From + 1)
       and then (if To >= From then Part'Result = S (S'First + (From - 1) .. S'First + (To - 1)))
   is
   begin
      if To < From then
         return "";
      end if;
      return Boundary_Cuts.Cut (S, From - 1, To);
   end Part;

   --  Find position of character in string, returns 0 if not found (1-indexed).
   --  No loop invariant: -gnata evaluates it at run time, and the scan is a
   --  plain octet loop (llr_8_parse.55).
   function Find_Char (S : Aclida.UTF_8.UTF_8_String; C : Character_Type) return Natural
   with Post => Find_Char'Result <= S'Length and then (if Find_Char'Result > 0 then Byte (S, Find_Char'Result) = C)
   is
      S_Len : constant Natural := S'Length;
   begin
      for I in 1 .. S_Len loop
         if Byte (S, I) = C then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Char;

   --  The code point of the sequence at the octet offset Offset (0-based) of S.
   function Code_Point_At (S : Aclida.UTF_8.UTF_8_String; Offset : Natural) return Wide_Wide_Character
   is (Wide_Wide_Character'Val (Aclida.UTF_8.Case_Mapping.Decode (S, S'First + Offset).Code_Point))
   with Pre => Offset < S'Length and then Aclida.UTF_8.Sequence_Width_At (S, Offset) > 0;

   --  True when every code point of S can stand as a short option of a
   --  cluster (the declaration-free rule, T3): the same predicate the
   --  declaration-aware tokenizer applies per code point, so the two
   --  pipelines agree on -n5 (Short n, Short 5).  One quantifier over the
   --  octet offsets, no loop and no recursion: it is evaluated once, in
   --  linear time, and a caller that holds it knows the code point at every
   --  offset that starts a sequence.
   function All_Short_Names (S : Aclida.UTF_8.UTF_8_String) return Boolean
   is (for all K in 0 .. S'Length - 1 =>
         (if Aclida.UTF_8.Sequence_Width_At (S, K) > 0 then Is_Valid_Short_Name (Code_Point_At (S, K))))
   with Global => null;

   ---------------------------------------------------------------------------
   --  Token Capacity (llr_8_parse.50)
   ---------------------------------------------------------------------------

   --  The end sentinel reserves one of the Max_Tokens slots, so at most
   --  Max_Tokens - 1 real tokens are ever appended.  Checking against the
   --  reserved bound keeps every Tok.Append inside the bounded vector's
   --  Capacity contract, whatever the command line.
   Max_Real_Tokens : constant := Tok.Max_Tokens - 1;

   --  The diagnostic of a lexer capacity overflow; it names the limit.
   function Capacity_Error_Message return Aclida.UTF_8.UTF_8_String
   is (Diagnostic_Token_Cuts.Capacity_Text ("tokens", Tok.Max_Tokens));

   --  The one error shape the lexer builds: a capacity overflow names its
   --  kind and message; there is no token to point at.
   function Capacity_Diagnostic (Position : Natural) return Parse_Diagnostic
   is (Make_Parse_Diagnostic
         (Kind => Error_Too_Many_Arguments, Message => Capacity_Error_Message, Position => Position));

   --  Append Item when a real-token slot is free; Appended is False once
   --  the capacity is reached, leaving the vector untouched.  The vector
   --  subtype fixes its capacity at Max_Tokens, so Length < Max_Real_Tokens
   --  already gives the precondition of Tok.Append (Length < Capacity).
   procedure Append_Token (Tokens : in out Max_Token_Vector; Item : Tok.Token; Appended : out Boolean)
   with
     Post =>
       (if Appended
        then Tok.Length (Tokens) = Tok.Length (Tokens'Old) + 1
        else Tok.Length (Tokens) = Tok.Length (Tokens'Old))
   is
   begin
      if Natural (Tok.Length (Tokens)) < Max_Real_Tokens then
         Tok.Append (Tokens, Item);
         Appended := True;
      else
         Appended := False;
      end if;
   end Append_Token;

   ---------------------------------------------------------------------------
   --  Looks_Like_Negative_Number Implementation
   ---------------------------------------------------------------------------

   function Looks_Like_Negative_Number (S : Aclida.UTF_8.UTF_8_String) return Boolean is
      S_Len                 : constant Natural := S'Length;
      Pos                   : Positive;
      Found_Dot             : Boolean := False;
      Has_Digits_Before_Dot : Boolean := False;
      Has_Digits_After_Dot  : Boolean := False;
   begin
      if S_Len < 4 or else Byte (S, 1) /= '-' then
         return False;
      end if;

      if Byte (S, 2) not in '0' .. '9' then
         return False;
      end if;

      Pos := 2;
      while Pos <= S_Len loop
         if Byte (S, Pos) in '0' .. '9' then
            if Found_Dot then
               Has_Digits_After_Dot := True;
            else
               Has_Digits_Before_Dot := True;
            end if;
         elsif Byte (S, Pos) = '.' and then not Found_Dot then
            Found_Dot := True;
         else
            return False;
         end if;
         Pos := Pos + 1;
      end loop;

      return Found_Dot and then Has_Digits_Before_Dot and then Has_Digits_After_Dot;
   end Looks_Like_Negative_Number;

   ---------------------------------------------------------------------------
   --  Skip_Whitespace Implementation
   ---------------------------------------------------------------------------

   function Skip_Whitespace (Input : Aclida.UTF_8.UTF_8_String; Start : Positive) return Natural is
      Input_Len : constant Natural := Input'Length;
      Pos       : Natural := Start;
   begin
      while Pos <= Input_Len and then Is_Whitespace (Byte (Input, Pos)) loop
         --  Whitespace is ASCII: the offset after it is a boundary.
         Boundary_Cuts.Lemma_Boundary_After_ASCII (Input, Pos - 1);
         Pos := Pos + 1;
         pragma Loop_Invariant (Pos >= Start and then Pos <= Input_Len + 1);
         pragma Loop_Invariant (Boundary_Cuts.Is_Boundary (Input, Pos - 1));
      end loop;

      if Pos > Input_Len then
         return 0;
      else
         return Pos;
      end if;
   end Skip_Whitespace;

   ---------------------------------------------------------------------------
   --  Extract_Word Implementation
   ---------------------------------------------------------------------------

   procedure Extract_Word
     (Input     : Aclida.UTF_8.UTF_8_String;
      Start_Pos : Positive;
      End_Pos   : out Natural;
      Word      : out Aclida.UTF_8_Storage.Stored_String;
      Had_Word  : out Boolean)
   is
      Input_Len  : constant Natural := Input'Length;
      Pos        : Natural := Start_Pos;
      --  The decoded word: one octet per input octet at most, so Input_Len
      --  octets hold it.  It is built by appending whole sequences of Input,
      --  or ASCII octets: it is well-formed whenever Input is.  It is stored
      --  once complete.
      Buffer     : String (1 .. Input_Len) := [others => ' '];
      Result_Len : Natural := 0;

      --  Text appended: the word never holds more octets than Input.
      procedure Add_Text (Text : Aclida.UTF_8.UTF_8_String)
      with
        Pre  =>
          Text'Length <= Input_Len - Result_Len
          and then Result_Len <= Input_Len
          and then Aclida.UTF_8.Is_Well_Formed (Buffer (1 .. Result_Len)),
        Post =>
          Result_Len = Result_Len'Old + Text'Length and then Aclida.UTF_8.Is_Well_Formed (Buffer (1 .. Result_Len))
      is
         Before : constant String := Buffer (1 .. Result_Len)
         with Ghost;
      begin
         Boundary_Cuts.Lemma_Same_Content (Before, Buffer (1 .. Result_Len));
         for K in 1 .. Text'Length loop
            Buffer (Result_Len + K) := Text (Text'First + (K - 1));
            pragma Loop_Invariant (for all J in 1 .. Result_Len => Buffer (J) = Before (J));
            pragma Loop_Invariant (for all J in 1 .. K => Buffer (Result_Len + J) = Text (Text'First + (J - 1)));
         end loop;
         Boundary_Cuts.Lemma_Append (Before, Text, Buffer (1 .. Result_Len + Text'Length));
         Result_Len := Result_Len + Text'Length;
      end Add_Text;

      --  One ASCII octet appended.
      procedure Add_Octet (Octet : Character_Type)
      with
        Pre  =>
          Character'Pos (Octet) < 128
          and then Result_Len < Input_Len
          and then Aclida.UTF_8.Is_Well_Formed (Buffer (1 .. Result_Len)),
        Post => Result_Len = Result_Len'Old + 1 and then Aclida.UTF_8.Is_Well_Formed (Buffer (1 .. Result_Len))
      is
         Text : constant String (1 .. 1) := [Octet];
      begin
         Boundary_Cuts.Lemma_ASCII_Octet (Text);
         Add_Text (Text);
      end Add_Octet;

      In_Quote : Boolean := False;
      Quote_Ch : Character_Type := ' ';
      Escaped  : Boolean := False;
      C        : Character_Type;
   begin
      End_Pos := 0;
      Word := Aclida.UTF_8_Storage.To_Stored ("");
      Had_Word := False;

      if Start_Pos > Input_Len then
         return;
      end if;

      --  A word is present whenever the caller starts at a non-whitespace
      --  position, even when its decoded text is empty (an explicitly
      --  quoted empty word, B7/llr_8_parse.48).
      if Is_Whitespace (Byte (Input, Pos)) then
         Boundary_Cuts.Lemma_Boundary_At_Start (Input);
         return;
      end if;
      Had_Word := True;

      while Pos <= Input_Len loop
         C := Byte (Input, Pos);

         if Character'Pos (C) >= 128 then
            --  A sequence starts here, and nothing in it is special (not an
            --  escape, a quote or whitespace): it is copied whole.
            declare
               Width : constant Positive := Aclida.UTF_8.Sequence_Width_At (Input, Pos - 1);
            begin
               if Pos - 1 + Width < Input_Len then
                  Lemma_Next_Start (Input, Pos - 1);
               end if;
               Add_Text (Boundary_Cuts.Cut (Input, Pos - 1, Pos - 1 + Width));
               Escaped := False;
               Pos := Pos + Width;
            end;
         else
            if Escaped then
               case C is
                  when 'n'    =>
                     Add_Octet (LF_CT);

                  when 't'    =>
                     Add_Octet (HT_CT);

                  when 'r'    =>
                     Add_Octet (CR_CT);

                  when others =>
                     Add_Octet (C);
               end case;
               Escaped := False;
            elsif C = '\' and then (not In_Quote or else Quote_Ch = '"') then
               Escaped := True;
            elsif In_Quote then
               if C = Quote_Ch then
                  --  A closing quote ends the quoted fragment, not the word:
                  --  the word continues until unquoted whitespace or end of
                  --  input (T4).
                  In_Quote := False;
               else
                  Add_Octet (C);
               end if;
            elsif C = '"' or else C = ''' then
               In_Quote := True;
               Quote_Ch := C;
            elsif Is_Whitespace (C) then
               exit;
            else
               Add_Octet (C);
            end if;

            --  An ASCII octet: the offset after it is a boundary.
            Boundary_Cuts.Lemma_Boundary_After_ASCII (Input, Pos - 1);
            Pos := Pos + 1;
         end if;

         pragma Loop_Invariant (Pos >= Start_Pos + 1);
         pragma Loop_Invariant (Boundary_Cuts.Is_Boundary (Input, Pos - 1));
         pragma Loop_Invariant (Aclida.UTF_8.Is_Well_Formed (Buffer (1 .. Result_Len)));
         pragma Loop_Invariant (Pos <= Input_Len + 1);
         pragma Loop_Invariant (Result_Len <= Pos - Start_Pos);
      end loop;

      End_Pos := Pos - 1;
      if End_Pos < Start_Pos then
         End_Pos := Start_Pos;
      end if;
      Word := Aclida.UTF_8_Storage.To_Stored (Buffer (1 .. Result_Len));
   end Extract_Word;

   ---------------------------------------------------------------------------
   --  Process_Long_Option Implementation
   ---------------------------------------------------------------------------

   procedure Process_Long_Option
     (Arg           : Aclida.UTF_8.UTF_8_String;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Success       : out Boolean)
   is
      pragma Unreferenced (Context);
      Name_Start : constant Positive := 3;
      Arg_Len    : constant Natural := Arg'Length;
      Eq_Pos     : Natural;
      Appended   : Boolean;
   begin
      --  The name starts after the second '-', an ASCII octet.
      Boundary_Cuts.Lemma_Boundary_After_ASCII (Arg, 1);

      --  Find '=' in the option name part (positions 3..Arg_Len)
      Eq_Pos := Find_Char (Part (Arg, Name_Start, Arg_Len), '=');

      if Eq_Pos = 0 then
         --  No value, just the option name
         Append_Token (Result_Tokens, Tok.Make_Long_Option (Part (Arg, Name_Start, Arg_Len)), Appended);
         Success := Appended;
      else
         --  Eq_Pos is relative to the slice starting at Name_Start
         --  Absolute position in Arg: Name_Start + Eq_Pos - 1
         declare
            Abs_Eq : constant Positive := Name_Start + Eq_Pos - 1;
         begin
            --  The '=' is an ASCII octet: the value starts right after it.
            Boundary_Cuts.Lemma_Boundary_After_ASCII (Arg, Abs_Eq - 1);
            Append_Token (Result_Tokens, Tok.Make_Long_Option (Part (Arg, Name_Start, Abs_Eq - 1)), Appended);
            if not Appended then
               Success := False;
               return;
            end if;
            Append_Token (Result_Tokens, Tok.Make_Option_Value (Part (Arg, Abs_Eq + 1, Arg_Len)), Appended);
            Success := Appended;
         end;
      end if;
   end Process_Long_Option;

   ---------------------------------------------------------------------------
   --  Process_Short_Options Implementation
   --  @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018) @relation(FUNC-PARSE-019)
   ---------------------------------------------------------------------------

   procedure Process_Short_Options
     (Arg           : Aclida.UTF_8.UTF_8_String;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Success       : out Boolean)
   is
      pragma Unreferenced (Context);
      Arg_Len      : constant Natural := Arg'Length;
      Appended     : Boolean;
      --  The entry length: the loop below never shrinks the vector, which
      --  is what the postcondition of Process_Short_Options states.
      Start_Length : constant Tok.Token_Count := Tok.Length (Result_Tokens);
   begin
      Success := True;

      --  The prefix is ASCII: the first name starts right after it.
      Boundary_Cuts.Lemma_Boundary_After_ASCII (Arg, 0);

      declare
         First_Width : constant Positive := Aclida.UTF_8.Sequence_Width_At (Arg, 1);
         First_Name  : constant Wide_Wide_Character := Code_Point_At (Arg, 1);
      begin
         if not Is_Valid_Short_Name (First_Name) then
            Append_Token (Result_Tokens, Tok.Make_Option_Value (Arg), Appended);
            Success := Appended;
            return;
         end if;

         Append_Token (Result_Tokens, Tok.Make_Short_Option (First_Name), Appended);
         if not Appended then
            Success := False;
            return;
         end if;

         if 1 + First_Width >= Arg_Len then
            return;
         end if;

         --  The rest of the element starts right after the first name.
         Lemma_Next_Start (Arg, 1);

         declare
            Remainder : constant Aclida.UTF_8.UTF_8_String := Part (Arg, 2 + First_Width, Arg_Len);
            Rem_Len   : constant Natural := Remainder'Length;
         begin
            if Byte (Remainder, 1) = '=' then
               Boundary_Cuts.Lemma_Boundary_After_ASCII (Remainder, 0);
               if Rem_Len > 1 then
                  Append_Token (Result_Tokens, Tok.Make_Option_Value (Part (Remainder, 2, Rem_Len)), Appended);
               else
                  Append_Token (Result_Tokens, Tok.Make_Option_Value (""), Appended);
               end if;
               Success := Appended;
               return;
            end if;

            if All_Short_Names (Remainder) then
               declare
                  Offset : Natural := 0;
               begin
                  while Offset < Rem_Len loop
                     pragma Loop_Invariant (Tok.Length (Result_Tokens) >= Start_Length);
                     pragma Loop_Invariant (Aclida.UTF_8.Sequence_Width_At (Remainder, Offset) > 0);
                     pragma Loop_Variant (Increases => Offset);
                     Append_Token (Result_Tokens, Tok.Make_Short_Option (Code_Point_At (Remainder, Offset)), Appended);
                     if not Appended then
                        Success := False;
                        return;
                     end if;
                     if Offset + Aclida.UTF_8.Sequence_Width_At (Remainder, Offset) < Rem_Len then
                        Lemma_Next_Start (Remainder, Offset);
                     end if;
                     Offset := Offset + Aclida.UTF_8.Sequence_Width_At (Remainder, Offset);
                  end loop;
               end;
            else
               Append_Token (Result_Tokens, Tok.Make_Option_Value (Remainder), Appended);
               Success := Appended;
            end if;
         end;
      end;
   end Process_Short_Options;

   ---------------------------------------------------------------------------
   --  Process_Short_Options_With_Defs Implementation
   --  @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018) @relation(FUNC-PARSE-019)
   ---------------------------------------------------------------------------

   procedure Process_Short_Options_With_Defs
     (Arg           : Aclida.UTF_8.UTF_8_String;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Option_Defs   : Lexer_Option_Def_Array;
      Success       : out Boolean)
   is
      function Requires_Value (C : Wide_Wide_Character) return Boolean is
      begin
         for I in Option_Defs'Range loop
            if Option_Defs (I).Short_Name = C then
               return Option_Defs (I).Requires_Value;
            end if;
         end loop;
         return False;
      end Requires_Value;

      Arg_Len  : constant Natural := Arg'Length;
      --  The octet offset of the name being read: at most Arg_Len, so no addition below can overflow.
      Offset   : Natural := 1;
      Appended : Boolean;
   begin
      Success := True;

      if Option_Defs'Length = 0 then
         Process_Short_Options (Arg, Context, Result_Tokens, Success);
         return;
      end if;

      --  The prefix is ASCII: the first name starts right after it.
      Boundary_Cuts.Lemma_Boundary_After_ASCII (Arg, 0);

      while Offset < Arg_Len loop
         --  A sequence starts at Offset.
         pragma Loop_Invariant (Offset >= 1 and then Offset <= Arg_Len);
         pragma Loop_Invariant (Boundary_Cuts.Is_Boundary (Arg, Offset));
         pragma Loop_Variant (Increases => Offset);
         declare
            Pos      : constant Positive := Offset + 1;
            Width    : constant Positive := Aclida.UTF_8.Sequence_Width_At (Arg, Pos - 1);
            Opt_Name : constant Wide_Wide_Character := Code_Point_At (Arg, Pos - 1);
            --  The octet offset that follows the name at Pos
            Next_Off : constant Natural := (Pos - 1) + Width;
         begin
            if Byte (Arg, Pos) = '=' then
               if Pos < Arg_Len then
                  Boundary_Cuts.Lemma_Boundary_After_ASCII (Arg, Pos - 1);
                  Append_Token (Result_Tokens, Tok.Make_Option_Value (Part (Arg, Pos + 1, Arg_Len)), Appended);
               else
                  Append_Token (Result_Tokens, Tok.Make_Option_Value (""), Appended);
               end if;
               Success := Appended;
               return;
            end if;

            if not Is_Valid_Short_Name (Opt_Name) then
               if Pos > 2 then
                  Append_Token (Result_Tokens, Tok.Make_Option_Value (Part (Arg, Pos, Arg_Len)), Appended);
               else
                  Append_Token (Result_Tokens, Tok.Make_Option_Value (Arg), Appended);
               end if;
               Success := Appended;
               return;
            end if;

            Append_Token (Result_Tokens, Tok.Make_Short_Option (Opt_Name), Appended);
            if not Appended then
               Success := False;
               return;
            end if;

            --  What follows the name starts a sequence, or ends the element.
            if Next_Off < Arg_Len then
               Lemma_Next_Start (Arg, Pos - 1);
            end if;

            --  A value-taking short option (required or optional value) takes
            --  the rest of its cluster, without one leading '=': -ovalue and
            --  -o=value both give "value", -o= gives "" (FUNC-PARSE-029/030).
            --  The parser decides what a missing attached value means.
            if Requires_Value (Opt_Name) then
               if Next_Off < Arg_Len and then Byte (Arg, Next_Off + 1) = '=' then
                  if Next_Off + 1 < Arg_Len then
                     Boundary_Cuts.Lemma_Boundary_After_ASCII (Arg, Next_Off);
                     Append_Token (Result_Tokens, Tok.Make_Option_Value (Part (Arg, Next_Off + 2, Arg_Len)), Appended);
                  else
                     Append_Token (Result_Tokens, Tok.Make_Option_Value (""), Appended);
                  end if;
               elsif Next_Off < Arg_Len then
                  Append_Token (Result_Tokens, Tok.Make_Option_Value (Part (Arg, Next_Off + 1, Arg_Len)), Appended);
               else
                  Appended := True;
               end if;
               Success := Appended;
               return;
            end if;

            Offset := Next_Off;
         end;
      end loop;
   end Process_Short_Options_With_Defs;

   ---------------------------------------------------------------------------
   --  Process_Argument Implementation
   ---------------------------------------------------------------------------

   procedure Process_Argument
     (Arg           : Aclida.UTF_8.UTF_8_String;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Success       : out Boolean)
   is
      Appended : Boolean;
   begin
      --  An explicitly quoted empty word is a present argument holding ""
      --  (B7/llr_8_parse.48).
      if Arg'Length = 0 then
         Append_Token (Result_Tokens, Tok.Make_Argument (""), Appended);
         Success := Appended;
      elsif Context.State = State_After_Delimiter then
         Append_Token (Result_Tokens, Tok.Make_Argument (Arg), Appended);
         Success := Appended;
      elsif Is_Delimiter_String (Arg) then
         Append_Token (Result_Tokens, Tok.Make_Delimiter, Appended);
         Success := Appended;
         if Success then
            Context.State := State_After_Delimiter;
         end if;
      elsif Is_Variadic_Sep_String (Arg) then
         --  @relation(FUNC-PARSE-020)
         Append_Token (Result_Tokens, Tok.Make_Variadic_Sep, Appended);
         Success := Appended;
      elsif Is_Stdio_String (Arg) then
         Append_Token (Result_Tokens, Tok.Make_Stdio, Appended);
         Success := Appended;
      elsif Is_Long_Option_String (Arg) then
         Process_Long_Option (Arg, Context, Result_Tokens, Success);
      elsif Looks_Like_Negative_Number (Arg) then
         Append_Token (Result_Tokens, Tok.Make_Argument (Arg), Appended);
         Success := Appended;
      elsif Is_Short_Option_String (Arg) then
         Process_Short_Options (Arg, Context, Result_Tokens, Success);
      else
         Append_Token (Result_Tokens, Tok.Make_Argument (Arg), Appended);
         Success := Appended;
      end if;
   end Process_Argument;

   ---------------------------------------------------------------------------
   --  Tokenize Implementation
   ---------------------------------------------------------------------------

   function Tokenize (Input : Aclida.UTF_8.UTF_8_String) return Tokenize_Result is
      Result   : Tokenize_Result;
      Context  : Lexer_Context := Initial_Context;
      Pos      : Natural;
      End_Pos  : Natural;
      Word     : Aclida.UTF_8_Storage.Stored_String;
      Had_Word : Boolean;
      Success  : Boolean;
   begin
      Result.Tokens := Tok.Create (Tok.Max_Tokens);

      if Input'Length = 0 then
         Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);
         return Result;
      end if;

      Boundary_Cuts.Lemma_Boundary_At_Start (Input);
      Pos := Skip_Whitespace (Input, 1);

      while Pos /= 0 and then Pos <= Input'Length loop
         Extract_Word (Input, Pos, End_Pos, Word, Had_Word);

         if Had_Word then
            Process_Argument
              (Arg           => Aclida.UTF_8_Storage.Value (Word),
               Context       => Context,
               Result_Tokens => Result.Tokens,
               Success       => Success);

            if not Success then
               Result := (Status => Status_Error, Tokens => Result.Tokens, Error => Capacity_Diagnostic (Pos));
               return Result;
            end if;
         end if;

         if End_Pos >= Input'Length then
            exit;
         end if;
         Pos := Skip_Whitespace (Input, End_Pos + 1);

         pragma Loop_Invariant (Pos = 0 or else Pos > End_Pos);
         pragma
           Loop_Invariant (Pos = 0 or else (Pos <= Input'Length and then Boundary_Cuts.Is_Boundary (Input, Pos - 1)));
      end loop;

      Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);
      return Result;
   end Tokenize;

   ---------------------------------------------------------------------------
   --  Tokenize_Args Implementation
   ---------------------------------------------------------------------------

   --  Each element is read as UTF-8 text from the vector, with no conversion.
   --  With no definition, short clusters split into flags
   --  (Process_Short_Options), as Process_Argument does; the leveled
   --  tokenizer records the token locations.
   function Tokenize_Args (Args : Aclida.Containers.String_Vectors.Vector) return Tokenize_Result is
      --  Every element at level 0 (no command path): one level per element
      Levels  : constant Level_Array (1 .. Natural (Aclida.Containers.String_Vectors.Length (Args))) := [others => 0];
      --  No definitions: the empty array, with every component given explicitly
      No_Defs : constant Leveled_Option_Def_Array (1 .. 0) :=
        [others => (Def => (No_Short, False), Level => 0, Inherited => True)];
   begin
      pragma Assert (Levels'Length = Natural (Aclida.Containers.String_Vectors.Length (Args)));
      return Tokenize_Args_Leveled (Args, No_Defs, Levels);
   end Tokenize_Args;

   ---------------------------------------------------------------------------
   --  Tokenize_Args_With_Options Implementation
   ---------------------------------------------------------------------------

   function Tokenize_Args_With_Options
     (Args : Aclida.Containers.String_Vectors.Vector; Option_Defs : Lexer_Option_Def_Array) return Tokenize_Result
   is
      Leveled : Leveled_Option_Def_Array (Option_Defs'Range);
      --  Every element at level 0 (no command path): one level per element
      Levels  : constant Level_Array (1 .. Natural (Aclida.Containers.String_Vectors.Length (Args))) := [others => 0];
   begin
      for I in Option_Defs'Range loop
         Leveled (I) := (Def => Option_Defs (I), Level => 0, Inherited => True);
      end loop;
      pragma Assert (Levels'Length = Natural (Aclida.Containers.String_Vectors.Length (Args)));
      return Tokenize_Args_Leveled (Args, Leveled, Levels);
   end Tokenize_Args_With_Options;

   ---------------------------------------------------------------------------
   --  Token Locations and Levels (ADR-0030, FUNC-PARSE-027)
   ---------------------------------------------------------------------------

   --  Record, on the tokens From .. Last that the element Arg (argv index
   --  Index) produced, their level and their code-point range: the whole
   --  element for a single token; "--name" / "value" for "--name=value";
   --  one character per short option of a cluster and the rest for its
   --  attached value.  Two coordinates walk Arg: Pos is the code point
   --  (what Source_Loc records, ADR-0030) and Byte_Pos the octet index of
   --  that same code point (what the '=' test reads).  Code point 1 is the
   --  prefix, so both start after it.  A short option name is one code point,
   --  so a short option advances Pos by one and Byte_Pos by the width of its
   --  code point.
   procedure Assign_Locations
     (Tokens : in out Tok.Token_Vector;
      From   : Positive;
      Arg    : Aclida.UTF_8.UTF_8_String;
      Index  : Positive;
      Level  : Natural)
   with SPARK_Mode => Off
   is
      Last     : constant Natural := Natural (Tok.Last_Index (Tokens));
      CP_Len   : constant Natural := Code_Point_Count (Arg);
      use type Tok.Token_Kind;
      Pos      : Positive := 2;
      Byte_Pos : Positive := (if Arg'Length = 0 then 1 else 1 + Aclida.UTF_8.Sequence_Width_At (Arg, 0));
   begin
      for K in From .. Last loop
         declare
            T : Tok.Token := Tok.Element (Tokens, K);
         begin
            T.Level := Level;
            if Last = From then
               --  A lone value token after a consumed prefix ("-=" of "-=" & 80) covers the value's
               --  suffix of the element, not the element (the empty value sits on the last character).
               declare
                  Value_Len   : constant Natural := Code_Point_Count (Tok.Get_Value (T));
                  Value_First : constant Natural := (if Value_Len = 0 then CP_Len else CP_Len - Value_Len + 1);
               begin
                  T.Loc :=
                    (if T.Kind = Tok.Option_Value and then Value_Len < CP_Len
                     then (Arg => Index, First => Value_First, Last => CP_Len)
                     else (Arg => Index, First => 0, Last => 0));
               end;
            elsif T.Kind = Tok.Long_Option then
               T.Loc := (Arg => Index, First => 1, Last => 2 + Code_Point_Count (Tok.Get_Value (T)));
            elsif T.Kind = Tok.Option_Value and then Tok.Element (Tokens, From).Kind = Tok.Long_Option then
               declare
                  Eq : constant Positive := 3 + Code_Point_Count (Tok.Get_Value (Tok.Element (Tokens, From)));
               begin
                  T.Loc :=
                    (if Eq < CP_Len
                     then (Arg => Index, First => Eq + 1, Last => CP_Len)
                     else (Arg => Index, First => Eq, Last => Eq));
               end;
            elsif T.Kind = Tok.Short_Option then
               T.Loc := (Arg => Index, First => Pos, Last => Pos);
               Pos := Pos + 1;
               --  The name is ASCII, but its width is read, not assumed.
               Byte_Pos := Byte_Pos + Aclida.UTF_8.Sequence_Width_At (Arg, Byte_Pos - 1);
            else
               --  The '=' is read at its octet index; the value's location stays in code points.
               if Byte_Pos <= Arg'Length and then Byte (Arg, Byte_Pos) = '=' then
                  Pos := Pos + 1;
                  Byte_Pos := Byte_Pos + 1;
               end if;
               T.Loc :=
                 (if Pos <= CP_Len
                  then (Arg => Index, First => Pos, Last => CP_Len)
                  else (Arg => Index, First => CP_Len, Last => CP_Len));
            end if;
            Tok.Token_Vectors.Replace_Element (Tokens, K, T);
         end;
      end loop;
   end Assign_Locations;

   --  The definitions visible at Level, one per short name: the one of the
   --  greatest level, the first one on a tie.  A short name with no visible
   --  definition keeps its first definition (its shape; the binding step
   --  reports the out-of-scope occurrence).
   function Visible_Defs (Defs : Leveled_Option_Def_Array; Level : Natural) return Lexer_Option_Def_Array
   with SPARK_Mode => Off
   is
      function Visible (D : Leveled_Option_Def) return Boolean
      is (D.Level = Level or else (D.Level < Level and then D.Inherited));

      Result : Lexer_Option_Def_Array (1 .. Defs'Length);
      Count  : Natural := 0;
   begin
      for I in Defs'Range loop
         if Visible (Defs (I))
           and then not (for some J in Defs'Range =>
                           J /= I
                           and then Visible (Defs (J))
                           and then Defs (J).Def.Short_Name = Defs (I).Def.Short_Name
                           and then (Defs (J).Level > Defs (I).Level
                                     or else (Defs (J).Level = Defs (I).Level and then J < I)))
         then
            Count := Count + 1;
            Result (Count) := Defs (I).Def;
         end if;
      end loop;
      for I in Defs'Range loop
         if not (for some K in 1 .. Count => Result (K).Short_Name = Defs (I).Def.Short_Name) then
            Count := Count + 1;
            Result (Count) := Defs (I).Def;
         end if;
      end loop;
      return Result (1 .. Count);
   end Visible_Defs;

   function Tokenize_Args_Leveled
     (Args : Aclida.Containers.String_Vectors.Vector; Option_Defs : Leveled_Option_Def_Array; Levels : Level_Array)
      return Tokenize_Result
   with SPARK_Mode => Off
   is
      use Aclida.Containers.String_Vectors;
      Result   : Tokenize_Result;
      Context  : Lexer_Context := Initial_Context;
      Appended : Boolean;

      procedure Fail_Overflow (Position : Natural) is
      begin
         Result := (Status => Status_Error, Tokens => Result.Tokens, Error => Capacity_Diagnostic (Position));
      end Fail_Overflow;
   begin
      Result.Tokens := Tok.Create (Tok.Max_Tokens);

      for I in First_Index (Args) .. Last_Index (Args) loop
         declare
            Arg   : constant Aclida.UTF_8.UTF_8_String := Get_String (Args, I);
            Level : constant Natural := Levels (I);
            From  : constant Positive := Natural (Tok.Last_Index (Result.Tokens)) + 1;
         begin
            if Context.State = State_After_Delimiter then
               --  After --, all args (including empty strings) are positional
               Append_Token (Result.Tokens, Tok.Make_Argument (Arg), Appended);
               if not Appended then
                  Fail_Overflow (I);
                  return Result;
               end if;
            elsif Arg'Length > 0 then
               if Is_Delimiter_String (Arg) then
                  Append_Token (Result.Tokens, Tok.Make_Delimiter, Appended);
                  if not Appended then
                     Fail_Overflow (I);
                     return Result;
                  end if;
                  Context.State := State_After_Delimiter;
               elsif Is_Variadic_Sep_String (Arg) then
                  Append_Token (Result.Tokens, Tok.Make_Variadic_Sep, Appended);
                  if not Appended then
                     Fail_Overflow (I);
                     return Result;
                  end if;
               elsif Is_Stdio_String (Arg) then
                  Append_Token (Result.Tokens, Tok.Make_Stdio, Appended);
                  if not Appended then
                     Fail_Overflow (I);
                     return Result;
                  end if;
               elsif Is_Long_Option_String (Arg) then
                  Process_Long_Option (Arg, Context, Result.Tokens, Appended);
                  if not Appended then
                     Fail_Overflow (I);
                     return Result;
                  end if;
               elsif Looks_Like_Negative_Number (Arg) then
                  Append_Token (Result.Tokens, Tok.Make_Argument (Arg), Appended);
                  if not Appended then
                     Fail_Overflow (I);
                     return Result;
                  end if;
               elsif Is_Short_Option_String (Arg) then
                  Process_Short_Options_With_Defs
                    (Arg           => Arg,
                     Context       => Context,
                     Result_Tokens => Result.Tokens,
                     Option_Defs   => Visible_Defs (Option_Defs, Level),
                     Success       => Appended);
                  if not Appended then
                     Fail_Overflow (I);
                     return Result;
                  end if;
               else
                  Append_Token (Result.Tokens, Tok.Make_Argument (Arg), Appended);
                  if not Appended then
                     Fail_Overflow (I);
                     return Result;
                  end if;
               end if;
            else
               --  An empty element is a value wherever a value is expected
               --  (FUNC-PARSE-030): '-m ""', '--name ""', a positional "".
               Append_Token (Result.Tokens, Tok.Make_Argument (""), Appended);
               if not Appended then
                  Fail_Overflow (I);
                  return Result;
               end if;
            end if;
            Assign_Locations (Result.Tokens, From, Arg, I, Level);
         end;
      end loop;

      --  The sentinel slot is reserved by Append_Token, so this append is
      --  inside the bounded vector's capacity (llr_8_parse.50).
      Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);
      return Result;
   end Tokenize_Args_Leveled;

end Aclida.CLI.Parsing.Lexer;
