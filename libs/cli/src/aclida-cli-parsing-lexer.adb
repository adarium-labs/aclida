-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Lexer - Command-Line Lexical Analyzer (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Text_Seam;
with Aclida.UTF_8;

package body Aclida.CLI.Parsing.Lexer
  with SPARK_Mode
is

   --  The UTF-8 text of a String_Type value: Text_Seam.Message_Text_Of, which is
   --  total and returns a well-formed text unchanged (ADR-0045, A-U5b-23).
   function Utf8_Of (Item : String_Type) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Text_Seam.Message_Text_Of (Item));

   function Make_Argument (Value : String_Type) return Tok.Token
   is (Tok.Make_Argument (Utf8_Of (Value)));

   function Make_Option_Value (Value : String_Type) return Tok.Token
   is (Tok.Make_Option_Value (Utf8_Of (Value)));

   function Make_Long_Option (Name : String_Type) return Tok.Token
   is (Tok.Make_Long_Option (Utf8_Of (Name)));

   --  Character_Type counterparts of common ASCII control characters, used
   --  whenever we build a String_Type via the "&" operator (which is only
   --  defined for String_Type & Character_Type, not String_Type & Character).
   --  Constructed from Universal_Integer code points (HT=9, LF=10, CR=13)
   --  so the initializers are portable across every anystrings backend.
   HT_CT : constant Character_Type := Character_Type'Val (9);
   LF_CT : constant Character_Type := Character_Type'Val (10);
   CR_CT : constant Character_Type := Character_Type'Val (13);

   ---------------------------------------------------------------------------
   --  Error_Of Implementation
   ---------------------------------------------------------------------------

   function Error_Of (Result : Tokenize_Result) return Parse_Diagnostic
   is (Result.Error);

   ---------------------------------------------------------------------------
   --  Internal Helper Functions
   ---------------------------------------------------------------------------

   --  Find position of character in string, returns 0 if not found (1-indexed).
   --  No loop invariant: -gnata evaluates it at run time, and its scan over
   --  Element is cubic on the vss backend (each Element converts the whole
   --  string), so a 4096-character option name took minutes (llr_8_parse.55).
   function Find_Char (S : String_Type; C : Character_Type) return Natural with Post => Find_Char'Result <= Length (S)
   is
      S_Len : constant Natural := Length (S);
   begin
      for I in 1 .. S_Len loop
         if Element (S, I) = C then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Char;

   --  True when every character of S can stand as a short option of a
   --  cluster (the declaration-free rule, T3): the same predicate the
   --  declaration-aware tokenizer applies per character, so the two
   --  pipelines agree on -n5 (Short n, Short 5).
   function All_Short_Option_Chars (S : String_Type) return Boolean is
      S_Len : constant Natural := Length (S);
   begin
      for I in 1 .. S_Len loop
         if not Is_Valid_Short_Option_Char (Element (S, I)) then
            return False;
         end if;
      end loop;
      return True;
   end All_Short_Option_Chars;

   ---------------------------------------------------------------------------
   --  Token Capacity (llr_8_parse.50)
   ---------------------------------------------------------------------------

   --  The end sentinel reserves one of the Max_Tokens slots, so at most
   --  Max_Tokens - 1 real tokens are ever appended.  Checking against the
   --  reserved bound keeps every Tok.Append inside the bounded vector's
   --  Capacity contract, whatever the command line.
   Max_Real_Tokens : constant := Tok.Max_Tokens - 1;

   --  Decimal image of Value with no leading space (Integer'Image inserts
   --  one; the diagnostic must read "limit 1000 tokens").
   function Decimal_Image (Value : Natural) return String_Type is
      Raw   : constant String := Natural'Image (Value);
      First : Positive := Raw'First;
   begin
      while First <= Raw'Last and then Raw (First) = ' ' loop
         First := First + 1;
      end loop;
      return To_String_Type (Raw (First .. Raw'Last));
   end Decimal_Image;

   --  The diagnostic of a lexer capacity overflow; it names the limit.
   function Capacity_Error_Message return String_Type
   is (To_String_Type (String'("too many command-line arguments (limit "))
       & Decimal_Image (Tok.Max_Tokens)
       & To_String_Type (String'(" tokens)")));

   --  The one error shape the lexer builds: a capacity overflow names its
   --  kind and message; there is no token to point at.
   function Capacity_Diagnostic (Position : Natural) return Parse_Diagnostic
   is ((Kind     => Error_Too_Many_Arguments,
        Message  => Capacity_Error_Message,
        Token    => Empty_String,
        Is_Long  => False,
        Loc      => No_Loc,
        Position => Position));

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

   function Looks_Like_Negative_Number (S : String_Type) return Boolean is
      S_Len                 : constant Natural := Length (S);
      Pos                   : Positive;
      Found_Dot             : Boolean := False;
      Has_Digits_Before_Dot : Boolean := False;
      Has_Digits_After_Dot  : Boolean := False;
   begin
      if S_Len < 4 or else Element (S, 1) /= '-' then
         return False;
      end if;

      if Element (S, 2) not in '0' .. '9' then
         return False;
      end if;

      Pos := 2;
      while Pos <= S_Len loop
         if Element (S, Pos) in '0' .. '9' then
            if Found_Dot then
               Has_Digits_After_Dot := True;
            else
               Has_Digits_Before_Dot := True;
            end if;
         elsif Element (S, Pos) = '.' and then not Found_Dot then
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

   function Skip_Whitespace (Input : String_Type; Start : Positive) return Natural is
      Input_Len : constant Natural := Length (Input);
      Pos       : Natural := Start;
   begin
      while Pos <= Input_Len and then Is_Whitespace (Element (Input, Pos)) loop
         Pos := Pos + 1;
         pragma Loop_Invariant (Pos >= Start and then Pos <= Input_Len + 1);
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
     (Input : String_Type; Start_Pos : Positive; End_Pos : out Natural; Word : out String_Type; Had_Word : out Boolean)
   is
      Input_Len : constant Natural := Length (Input);
      Pos       : Natural := Start_Pos;
      Result    : String_Type := Empty_String;
      In_Quote  : Boolean := False;
      Quote_Ch  : Character_Type := ' ';
      Escaped   : Boolean := False;
      C         : Character_Type;
   begin
      End_Pos := 0;
      Word := Empty_String;
      Had_Word := False;

      if Start_Pos > Input_Len then
         return;
      end if;

      --  A word is present whenever the caller starts at a non-whitespace
      --  position, even when its decoded text is empty (an explicitly
      --  quoted empty word, B7/llr_8_parse.48).
      if Is_Whitespace (Element (Input, Pos)) then
         return;
      end if;
      Had_Word := True;

      while Pos <= Input_Len loop
         C := Element (Input, Pos);

         if Escaped then
            case C is
               when 'n'    =>
                  Result := Result & LF_CT;

               when 't'    =>
                  Result := Result & HT_CT;

               when 'r'    =>
                  Result := Result & CR_CT;

               when others =>
                  Result := Result & C;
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
               Result := Result & C;
            end if;
         elsif C = '"' or else C = ''' then
            In_Quote := True;
            Quote_Ch := C;
         elsif Is_Whitespace (C) then
            exit;
         else
            Result := Result & C;
         end if;

         Pos := Pos + 1;

         pragma Loop_Invariant (Pos >= Start_Pos + 1);
         pragma Loop_Invariant (Pos <= Input_Len + 1);
      end loop;

      End_Pos := Pos - 1;
      if End_Pos < Start_Pos then
         End_Pos := Start_Pos;
      end if;
      Word := Result;
   end Extract_Word;

   ---------------------------------------------------------------------------
   --  Process_Long_Option Implementation
   ---------------------------------------------------------------------------

   procedure Process_Long_Option
     (Arg : String_Type; Context : in out Lexer_Context; Result_Tokens : in out Max_Token_Vector; Success : out Boolean)
   is
      pragma Unreferenced (Context);
      Name_Start : constant Positive := 3;
      Arg_Len    : constant Natural := Length (Arg);
      Eq_Pos     : Natural;
      Opt_Name   : String_Type;
      Opt_Value  : String_Type;
      Appended   : Boolean;
   begin
      --  Find '=' in the option name part (positions 3..Arg_Len)
      Eq_Pos := Find_Char (Slice (Arg, Name_Start, Arg_Len), '=');

      if Eq_Pos = 0 then
         --  No value, just the option name
         Opt_Name := Slice (Arg, Name_Start, Arg_Len);
         Append_Token (Result_Tokens, Make_Long_Option (Opt_Name), Appended);
         Success := Appended;
      else
         --  Eq_Pos is relative to the slice starting at Name_Start
         --  Absolute position in Arg: Name_Start + Eq_Pos - 1
         declare
            Abs_Eq : constant Positive := Name_Start + Eq_Pos - 1;
         begin
            Opt_Name := Slice (Arg, Name_Start, Abs_Eq - 1);
            if Abs_Eq < Arg_Len then
               Opt_Value := Slice (Arg, Abs_Eq + 1, Arg_Len);
            else
               Opt_Value := Empty_String;
            end if;
            Append_Token (Result_Tokens, Make_Long_Option (Opt_Name), Appended);
            if not Appended then
               Success := False;
               return;
            end if;
            Append_Token (Result_Tokens, Make_Option_Value (Opt_Value), Appended);
            Success := Appended;
         end;
      end if;
   end Process_Long_Option;

   ---------------------------------------------------------------------------
   --  Process_Short_Options Implementation
   --  @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018) @relation(FUNC-PARSE-019)
   ---------------------------------------------------------------------------

   procedure Process_Short_Options
     (Arg : String_Type; Context : in out Lexer_Context; Result_Tokens : in out Max_Token_Vector; Success : out Boolean)
   is
      pragma Unreferenced (Context);
      Arg_Len      : constant Natural := Length (Arg);
      First_Opt    : constant Character_Type := Element (Arg, 2);
      Appended     : Boolean;
      --  The entry length: the loop below never shrinks the vector, which
      --  is what the postcondition of Process_Short_Options states.
      Start_Length : constant Tok.Token_Count := Tok.Length (Result_Tokens);
   begin
      Success := True;

      if not Is_Valid_Short_Option_Char (First_Opt) then
         Append_Token (Result_Tokens, Make_Option_Value (Arg), Appended);
         Success := Appended;
         return;
      end if;

      Append_Token (Result_Tokens, Tok.Make_Short_Option (First_Opt), Appended);
      if not Appended then
         Success := False;
         return;
      end if;

      if 2 >= Arg_Len then
         return;
      end if;

      declare
         Remainder : constant String_Type := Slice (Arg, 3, Arg_Len);
         Rem_Len   : constant Natural := Length (Remainder);
      begin
         if Element (Remainder, 1) = '=' then
            if Rem_Len > 1 then
               Append_Token (Result_Tokens, Make_Option_Value (Slice (Remainder, 2, Rem_Len)), Appended);
            else
               Append_Token (Result_Tokens, Make_Option_Value (Empty_String), Appended);
            end if;
            Success := Appended;
            return;
         end if;

         if All_Short_Option_Chars (Remainder) then
            for I in 1 .. Rem_Len loop
               Append_Token (Result_Tokens, Tok.Make_Short_Option (Element (Remainder, I)), Appended);
               if not Appended then
                  Success := False;
                  return;
               end if;
               pragma Loop_Invariant (Tok.Length (Result_Tokens) >= Start_Length);
            end loop;
         else
            Append_Token (Result_Tokens, Make_Option_Value (Remainder), Appended);
            Success := Appended;
         end if;
      end;
   end Process_Short_Options;

   ---------------------------------------------------------------------------
   --  Process_Short_Options_With_Defs Implementation
   --  @relation(FUNC-PARSE-017) @relation(FUNC-PARSE-018) @relation(FUNC-PARSE-019)
   ---------------------------------------------------------------------------

   procedure Process_Short_Options_With_Defs
     (Arg           : String_Type;
      Context       : in out Lexer_Context;
      Result_Tokens : in out Max_Token_Vector;
      Option_Defs   : Lexer_Option_Def_Array;
      Success       : out Boolean)
   is
      function Requires_Value (C : Character_Type) return Boolean is
      begin
         for I in Option_Defs'Range loop
            if Option_Defs (I).Short_Name = C then
               return Option_Defs (I).Requires_Value;
            end if;
         end loop;
         return False;
      end Requires_Value;

      --  '=' is a permitted short-option character (llr_8_parse.22): at the
      --  first cluster position it is an option character when declared,
      --  never a value separator (B6).
      function Is_Known_Option (C : Character_Type) return Boolean is
      begin
         for I in Option_Defs'Range loop
            if Option_Defs (I).Short_Name = C then
               return True;
            end if;
         end loop;
         return False;
      end Is_Known_Option;

      Arg_Len  : constant Natural := Length (Arg);
      Pos      : Positive := 2;
      Opt_Char : Character_Type;
      Appended : Boolean;
   begin
      Success := True;

      if Option_Defs'Length = 0 then
         Process_Short_Options (Arg, Context, Result_Tokens, Success);
         return;
      end if;

      while Pos <= Arg_Len loop
         Opt_Char := Element (Arg, Pos);

         if Opt_Char = '=' and then not (Pos = 2 and then Is_Known_Option ('=')) then
            if Pos < Arg_Len then
               Append_Token (Result_Tokens, Make_Option_Value (Slice (Arg, Pos + 1, Arg_Len)), Appended);
            else
               Append_Token (Result_Tokens, Make_Option_Value (Empty_String), Appended);
            end if;
            Success := Appended;
            return;
         end if;

         if not Is_Valid_Short_Option_Char (Opt_Char) then
            if Pos > 2 then
               Append_Token (Result_Tokens, Make_Option_Value (Slice (Arg, Pos, Arg_Len)), Appended);
            else
               Append_Token (Result_Tokens, Make_Option_Value (Arg), Appended);
            end if;
            Success := Appended;
            return;
         end if;

         Append_Token (Result_Tokens, Tok.Make_Short_Option (Opt_Char), Appended);
         if not Appended then
            Success := False;
            return;
         end if;

         --  A value-taking short option (required or optional value) takes
         --  the rest of its cluster, without one leading '=': -ovalue and
         --  -o=value both give "value", -o= gives "" (FUNC-PARSE-029/030).
         --  The parser decides what a missing attached value means.
         if Requires_Value (Opt_Char) then
            if Pos + 1 <= Arg_Len and then Element (Arg, Pos + 1) = '=' then
               if Pos + 1 < Arg_Len then
                  Append_Token (Result_Tokens, Make_Option_Value (Slice (Arg, Pos + 2, Arg_Len)), Appended);
               else
                  Append_Token (Result_Tokens, Make_Option_Value (Empty_String), Appended);
               end if;
            elsif Pos < Arg_Len then
               Append_Token (Result_Tokens, Make_Option_Value (Slice (Arg, Pos + 1, Arg_Len)), Appended);
            else
               Appended := True;
            end if;
            Success := Appended;
            return;
         end if;

         Pos := Pos + 1;
      end loop;
   end Process_Short_Options_With_Defs;

   ---------------------------------------------------------------------------
   --  Process_Argument Implementation
   ---------------------------------------------------------------------------

   procedure Process_Argument
     (Arg : String_Type; Context : in out Lexer_Context; Result_Tokens : in out Max_Token_Vector; Success : out Boolean)
   is
      Appended : Boolean;
   begin
      --  An explicitly quoted empty word is a present argument holding ""
      --  (B7/llr_8_parse.48).
      if Length (Arg) = 0 then
         Append_Token (Result_Tokens, Make_Argument (Empty_String), Appended);
         Success := Appended;
      elsif Context.State = State_After_Delimiter then
         Append_Token (Result_Tokens, Make_Argument (Arg), Appended);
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
         Append_Token (Result_Tokens, Make_Argument (Arg), Appended);
         Success := Appended;
      elsif Is_Short_Option_String (Arg) then
         Process_Short_Options (Arg, Context, Result_Tokens, Success);
      else
         Append_Token (Result_Tokens, Make_Argument (Arg), Appended);
         Success := Appended;
      end if;
   end Process_Argument;

   ---------------------------------------------------------------------------
   --  Tokenize Implementation
   ---------------------------------------------------------------------------

   function Tokenize (Input : String_Type) return Tokenize_Result is
      Result   : Tokenize_Result;
      Context  : Lexer_Context := Initial_Context;
      Pos      : Natural;
      End_Pos  : Natural;
      Word     : String_Type;
      Had_Word : Boolean;
      Success  : Boolean;
   begin
      Result.Tokens := Tok.Create (Tok.Max_Tokens);

      if Is_Empty (Input) then
         Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);
         return Result;
      end if;

      Pos := Skip_Whitespace (Input, 1);

      while Pos /= 0 and then Pos <= Length (Input) loop
         Extract_Word (Input, Pos, End_Pos, Word, Had_Word);

         if Had_Word then
            Process_Argument (Arg => Word, Context => Context, Result_Tokens => Result.Tokens, Success => Success);

            if not Success then
               Result := (Status => Status_Error, Tokens => Result.Tokens, Error => Capacity_Diagnostic (Pos));
               return Result;
            end if;
         end if;

         if End_Pos >= Length (Input) then
            exit;
         end if;
         Pos := Skip_Whitespace (Input, End_Pos + 1);

         pragma Loop_Invariant (Pos = 0 or else Pos > End_Pos);
      end loop;

      Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);
      return Result;
   end Tokenize;

   ---------------------------------------------------------------------------
   --  Tokenize_Args Implementation
   ---------------------------------------------------------------------------

   --  Keep every element as String_Type: a UTF-8 byte round-trip through
   --  To_String_Type re-reads the bytes as Latin-1 on the wide backends and
   --  double-encodes every non-ASCII argument.  With no definition, short
   --  clusters split into flags (Process_Short_Options), as Process_Argument
   --  does; the leveled tokenizer records the token locations.
   function Tokenize_Args (Args : Aclida.Containers.String_Vectors.Vector) return Tokenize_Result is
      --  Every element at level 0 (no command path): one level per element
      Levels  : constant Level_Array (1 .. Natural (Aclida.Containers.String_Vectors.Length (Args))) := [others => 0];
      --  No definitions: the empty array, with every component given explicitly
      No_Defs : constant Leveled_Option_Def_Array (1 .. 0) :=
        [others => (Def => (Character_Type'Val (0), False), Level => 0, Inherited => True)];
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
   --  attached value.  Short option characters are ASCII, so their byte
   --  and code-point positions coincide.
   procedure Assign_Locations
     (Tokens : in out Tok.Token_Vector; From : Positive; Arg : String_Type; Index : Positive; Level : Natural)
   with SPARK_Mode => Off
   is
      Last   : constant Natural := Natural (Tok.Last_Index (Tokens));
      CP_Len : constant Natural := Code_Point_Length (Arg);
      use type Tok.Token_Kind;
      Pos    : Positive := 2;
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
                  Value_Len   : constant Natural := Code_Point_Length (To_String_Type (Tok.Get_Value (T)));
                  Value_First : constant Natural := (if Value_Len = 0 then CP_Len else CP_Len - Value_Len + 1);
               begin
                  T.Loc :=
                    (if T.Kind = Tok.Option_Value and then Value_Len < CP_Len
                     then (Arg => Index, First => Value_First, Last => CP_Len)
                     else (Arg => Index, First => 0, Last => 0));
               end;
            elsif T.Kind = Tok.Long_Option then
               T.Loc := (Arg => Index, First => 1, Last => 2 + Code_Point_Length (To_String_Type (Tok.Get_Value (T))));
            elsif T.Kind = Tok.Option_Value and then Tok.Element (Tokens, From).Kind = Tok.Long_Option then
               declare
                  Eq : constant Positive :=
                    3 + Code_Point_Length (To_String_Type (Tok.Get_Value (Tok.Element (Tokens, From))));
               begin
                  T.Loc :=
                    (if Eq < CP_Len
                     then (Arg => Index, First => Eq + 1, Last => CP_Len)
                     else (Arg => Index, First => Eq, Last => Eq));
               end;
            elsif T.Kind = Tok.Short_Option then
               T.Loc := (Arg => Index, First => Pos, Last => Pos);
               Pos := Pos + 1;
            else
               if Pos <= Length (Arg) and then Element (Arg, Pos) = '=' then
                  Pos := Pos + 1;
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
            --  No UTF-8 byte round-trip (see Tokenize_Args).
            Arg   : constant String_Type := To_String_Type (Get_String (Args, I));
            Level : constant Natural := Levels (I);
            From  : constant Positive := Natural (Tok.Last_Index (Result.Tokens)) + 1;
         begin
            if Context.State = State_After_Delimiter then
               --  After --, all args (including empty strings) are positional
               Append_Token (Result.Tokens, Make_Argument (Arg), Appended);
               if not Appended then
                  Fail_Overflow (I);
                  return Result;
               end if;
            elsif Length (Arg) > 0 then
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
                  Append_Token (Result.Tokens, Make_Argument (Arg), Appended);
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
                  Append_Token (Result.Tokens, Make_Argument (Arg), Appended);
                  if not Appended then
                     Fail_Overflow (I);
                     return Result;
                  end if;
               end if;
            else
               --  An empty element is a value wherever a value is expected
               --  (FUNC-PARSE-030): '-m ""', '--name ""', a positional "".
               Append_Token (Result.Tokens, Make_Argument (Empty_String), Appended);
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
