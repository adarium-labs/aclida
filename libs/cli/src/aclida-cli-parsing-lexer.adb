-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Lexer - Command-Line Lexical Analyzer (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Latin_1;
with Ada.Strings.Unbounded;

package body Aclida.CLI.Parsing.Lexer with SPARK_Mode is

   use Ada.Characters.Latin_1;
   use Ada.Strings.Unbounded;

   ---------------------------------------------------------------------------
   --  Internal Helper Functions
   ---------------------------------------------------------------------------

   --  Find position of character in string, returns 0 if not found
   function Find_Char (S : String; C : Character) return Natural
   with
     Post => Find_Char'Result = 0
             or else (Find_Char'Result >= S'First
                      and then Find_Char'Result <= S'Last
                      and then S (Find_Char'Result) = C)
   is
   begin
      for I in S'Range loop
         if S (I) = C then
            return I;
         end if;
         pragma Loop_Invariant (for all J in S'First .. I => S (J) /= C);
      end loop;
      return 0;
   end Find_Char;

   --  Check if a character looks like a short option flag (for heuristic).
   --  More restrictive than Is_Valid_Short_Option_Char - this is used to
   --  distinguish combined flags (-abc) from attached values (-ofile.txt).
   --  Accepts: letters, underscore, and common POSIX special option chars.
   --  Rejects: digits (indicate values) and filename chars (., /, \, etc.)
   function Is_Flag_Like_Char (C : Character) return Boolean
   is (C in 'a' .. 'z' or else C in 'A' .. 'Z' or else C = '_'
       or else C = '?' or else C = '@' or else C = '+'
       or else C = '#' or else C = '!');

   --  Check if all characters in a string look like combined option flags.
   --  Uses restrictive character set for heuristic purposes - allows letters
   --  and common POSIX special option chars, but excludes digits and chars
   --  that typically appear in filenames/values (., /, etc.).
   function All_Short_Option_Chars (S : String) return Boolean is
   begin
      for I in S'Range loop
         if not Is_Flag_Like_Char (S (I)) then
            return False;
         end if;
      end loop;
      return True;
   end All_Short_Option_Chars;

   ---------------------------------------------------------------------------
   --  Looks_Like_Negative_Number Implementation
   ---------------------------------------------------------------------------

   --  Check if a string looks like a negative number (e.g., -2.5, -123.456).
   --  Pattern: - followed by digits, then '.', then more digits.
   --  This helps distinguish negative decimals from short options like -2.
   function Looks_Like_Negative_Number (S : String) return Boolean is
      Pos : Positive;
      Found_Dot : Boolean := False;
      Has_Digits_Before_Dot : Boolean := False;
      Has_Digits_After_Dot : Boolean := False;
   begin
      --  Must start with '-' and have at least 4 chars for -X.Y
      if S'Length < 4 or else S (S'First) /= '-' then
         return False;
      end if;

      --  Second char must be a digit
      if S (S'First + 1) not in '0' .. '9' then
         return False;
      end if;

      --  Scan for pattern: digits, dot, digits
      Pos := S'First + 1;
      while Pos <= S'Last loop
         if S (Pos) in '0' .. '9' then
            if Found_Dot then
               Has_Digits_After_Dot := True;
            else
               Has_Digits_Before_Dot := True;
            end if;
         elsif S (Pos) = '.' and then not Found_Dot then
            Found_Dot := True;
         else
            --  Invalid character for a number
            return False;
         end if;
         Pos := Pos + 1;
      end loop;

      --  Must have digits before and after the dot
      return Found_Dot and then Has_Digits_Before_Dot and then Has_Digits_After_Dot;
   end Looks_Like_Negative_Number;

   ---------------------------------------------------------------------------
   --  Skip_Whitespace Implementation
   ---------------------------------------------------------------------------

   function Skip_Whitespace (Input : String; Start : Positive) return Natural
   is
      Pos : Natural := Start;
   begin
      while Pos <= Input'Last and then Is_Whitespace (Input (Pos)) loop
         Pos := Pos + 1;
         pragma Loop_Invariant (Pos >= Start and then Pos <= Input'Last + 1);
      end loop;

      if Pos > Input'Last then
         return 0;  --  No more content
      else
         return Pos;
      end if;
   end Skip_Whitespace;

   ---------------------------------------------------------------------------
   --  Extract_Word Implementation
   ---------------------------------------------------------------------------

   procedure Extract_Word
     (Input     : String;
      Start_Pos : Positive;
      End_Pos   : out Natural;
      Word      : out Ops.Unbounded_String)
   is
      Pos       : Natural := Start_Pos;
      Result    : Ops.Unbounded_String := Ops.Null_Unbounded_String;
      In_Quote  : Boolean := False;
      Quote_Ch  : Character := ' ';
      Escaped   : Boolean := False;
      C         : Character;
   begin
      End_Pos := 0;
      Word := Ops.Null_Unbounded_String;

      if Start_Pos > Input'Last then
         return;
      end if;

      --  Check for quote at start
      if Input (Pos) = '"' or else Input (Pos) = ''' then
         In_Quote := True;
         Quote_Ch := Input (Pos);
         Pos := Pos + 1;
      end if;

      while Pos <= Input'Last loop
         C := Input (Pos);

         if Escaped then
            --  Handle escaped character
            case C is
               when 'n' => Result := Result & LF;
               when 't' => Result := Result & HT;
               when 'r' => Result := Result & CR;
               when others => Result := Result & C;
            end case;
            Escaped := False;
         elsif C = '\' and then (not In_Quote or else Quote_Ch = '"') then
            --  Escape next character (only in unquoted or double-quoted)
            Escaped := True;
         elsif In_Quote then
            if C = Quote_Ch then
               --  End of quoted string
               Pos := Pos + 1;
               exit;
            else
               Result := Result & C;
            end if;
         elsif Is_Whitespace (C) then
            --  End of unquoted word
            exit;
         else
            Result := Result & C;
         end if;

         Pos := Pos + 1;

         pragma Loop_Invariant (Pos >= Start_Pos + 1);
         pragma Loop_Invariant (Pos <= Input'Last + 1);
      end loop;

      End_Pos := Pos - 1;
      if End_Pos < Start_Pos then
         End_Pos := Start_Pos;
      end if;
      Word := Result;
   end Extract_Word;

   ---------------------------------------------------------------------------
   --  Process_Quoted_String Implementation
   ---------------------------------------------------------------------------

   procedure Process_Quoted_String
     (Input          : String;
      Start_Pos      : Positive;
      Quote_Char     : Character;
      End_Pos        : out Positive;
      Result_Value   : out Ops.Unbounded_String)
   is
      Pos     : Positive := Start_Pos;
      Result  : Ops.Unbounded_String := Ops.Null_Unbounded_String;
      Escaped : Boolean := False;
      C       : Character;
   begin
      End_Pos := Start_Pos;
      Result_Value := Ops.Null_Unbounded_String;

      while Pos <= Input'Last loop
         C := Input (Pos);

         if Escaped then
            case C is
               when 'n' => Result := Result & LF;
               when 't' => Result := Result & HT;
               when 'r' => Result := Result & CR;
               when others => Result := Result & C;
            end case;
            Escaped := False;
         elsif C = '\' and then Quote_Char = '"' then
            Escaped := True;
         elsif C = Quote_Char then
            --  End of quoted string
            End_Pos := Pos;
            Result_Value := Result;
            return;
         else
            Result := Result & C;
         end if;

         Pos := Pos + 1;

         pragma Loop_Invariant (Pos >= Start_Pos + 1);
         pragma Loop_Invariant (Pos <= Input'Last + 1);
      end loop;

      --  Unclosed quote - return what we have
      End_Pos := Input'Last;
      Result_Value := Result;
   end Process_Quoted_String;

   ---------------------------------------------------------------------------
   --  Process_Long_Option Implementation
   ---------------------------------------------------------------------------

   procedure Process_Long_Option
     (Arg            : String;
      Context        : in Out Lexer_Context;
      Result_Tokens  : in Out Tok.Token_Vector)
   is
      pragma Unreferenced (Context);
      --  Skip the "--" prefix
      Name_Start : constant Positive := Arg'First + 2;
      Eq_Pos     : Natural;
      Opt_Name   : Ops.Unbounded_String;
      Opt_Value  : Ops.Unbounded_String;
   begin
      --  Find '=' separator if present
      Eq_Pos := Find_Char (Arg (Name_Start .. Arg'Last), '=');

      if Eq_Pos = 0 then
         --  No value, just the option name
         Opt_Name := Ops.To_Unbounded_String (Arg (Name_Start .. Arg'Last));
         Tok.Append (Result_Tokens, Tok.Make_Long_Option
           (Ops.To_String (Opt_Name)));
      else
         --  Split on '='
         Opt_Name := Ops.To_Unbounded_String
           (Arg (Name_Start .. Eq_Pos - 1));
         if Eq_Pos < Arg'Last then
            Opt_Value := Ops.To_Unbounded_String
              (Arg (Eq_Pos + 1 .. Arg'Last));
         else
            Opt_Value := Ops.Null_Unbounded_String;
         end if;

         Tok.Append (Result_Tokens, Tok.Make_Long_Option
           (Ops.To_String (Opt_Name)));
         Tok.Append (Result_Tokens, Tok.Make_Option_Value
           (Ops.To_String (Opt_Value)));
      end if;
   end Process_Long_Option;

   ---------------------------------------------------------------------------
   --  Process_Short_Options Implementation
   ---------------------------------------------------------------------------

   procedure Process_Short_Options
     (Arg            : String;
      Context        : in Out Lexer_Context;
      Result_Tokens  : in Out Tok.Token_Vector)
   is
      pragma Unreferenced (Context);
      --  Start after the '-'
      Opt_Start : constant Positive := Arg'First + 1;
      First_Opt : constant Character := Arg (Opt_Start);
   begin
      --  First character must be a valid POSIX short option character
      if not Is_Valid_Short_Option_Char (First_Opt) then
         --  Invalid option character, treat entire arg as value
         Tok.Append (Result_Tokens, Tok.Make_Option_Value (Arg));
         return;
      end if;

      --  Emit the first option
      Tok.Append (Result_Tokens, Tok.Make_Short_Option (First_Opt));

      --  Check if there are more characters
      if Opt_Start >= Arg'Last then
         return;  --  Just a single option like "-v" or "-?"
      end if;

      --  Get the remainder after the first option
      declare
         Remainder : constant String := Arg (Opt_Start + 1 .. Arg'Last);
      begin
         --  Check for = separator
         if Remainder (Remainder'First) = '=' then
            --  Value after =
            if Remainder'Length > 1 then
               Tok.Append (Result_Tokens,
                 Tok.Make_Option_Value
                   (Remainder (Remainder'First + 1 .. Remainder'Last)));
            else
               Tok.Append (Result_Tokens, Tok.Make_Option_Value (""));
            end if;
            return;
         end if;

         --  If ALL remaining chars are valid short option chars (excluding
         --  digits), treat as combined options. Otherwise, treat remainder
         --  as an attached value for the first option.
         if All_Short_Option_Chars (Remainder) then
            --  Combined options like -vfo or -?@+
            for I in Remainder'Range loop
               Tok.Append (Result_Tokens, Tok.Make_Short_Option (Remainder (I)));
            end loop;
         else
            --  Attached value like -ofile.txt or -o123
            Tok.Append (Result_Tokens, Tok.Make_Option_Value (Remainder));
         end if;
      end;
   end Process_Short_Options;

   ---------------------------------------------------------------------------
   --  Process_Short_Options_With_Defs Implementation (POSIX Guideline 5)
   ---------------------------------------------------------------------------

   procedure Process_Short_Options_With_Defs
     (Arg            : String;
      Context        : in Out Lexer_Context;
      Result_Tokens  : in Out Tok.Token_Vector;
      Option_Defs    : Lexer_Option_Def_Array)
   is
      pragma Unreferenced (Context);

      --  Check if a character is a known option that requires a value
      function Requires_Value (C : Character) return Boolean is
      begin
         for I in Option_Defs'Range loop
            if Option_Defs (I).Short_Name = C then
               return Option_Defs (I).Requires_Value;
            end if;
         end loop;
         --  Unknown option - default to not requiring value (treat as flag)
         return False;
      end Requires_Value;

      --  Check if a character is a known short option
      function Is_Known_Option (C : Character) return Boolean is
      begin
         for I in Option_Defs'Range loop
            if Option_Defs (I).Short_Name = C then
               return True;
            end if;
         end loop;
         return False;
      end Is_Known_Option;

      --  Start after the '-'
      Opt_Start : constant Positive := Arg'First + 1;
      Pos       : Positive := Opt_Start;
      Opt_Char  : Character;
   begin
      --  If no option definitions provided, fall back to heuristic behavior
      if Option_Defs'Length = 0 then
         Process_Short_Options (Arg, Context, Result_Tokens);
         return;
      end if;

      --  Process each character in the short option cluster
      while Pos <= Arg'Last loop
         Opt_Char := Arg (Pos);

         --  Check for = separator (explicit value) before option validation
         if Opt_Char = '=' then
            --  Rest after = is the value
            if Pos < Arg'Last then
               Tok.Append (Result_Tokens,
                 Tok.Make_Option_Value (Arg (Pos + 1 .. Arg'Last)));
            else
               Tok.Append (Result_Tokens, Tok.Make_Option_Value (""));
            end if;
            return;
         end if;

         --  Character must be a valid POSIX short option character
         if not Is_Valid_Short_Option_Char (Opt_Char) then
            --  Invalid option character - rest is a value
            if Pos > Opt_Start then
               --  Some options were processed, rest is attached value
               Tok.Append (Result_Tokens,
                 Tok.Make_Option_Value (Arg (Pos .. Arg'Last)));
            else
               --  No valid option char at start, treat entire arg as value
               Tok.Append (Result_Tokens, Tok.Make_Option_Value (Arg));
            end if;
            return;
         end if;

         --  Emit this option
         Tok.Append (Result_Tokens, Tok.Make_Short_Option (Opt_Char));

         --  Check if this option requires a value
         if Requires_Value (Opt_Char) then
            --  Everything after this option is its value
            if Pos < Arg'Last then
               Tok.Append (Result_Tokens,
                 Tok.Make_Option_Value (Arg (Pos + 1 .. Arg'Last)));
            end if;
            --  Done processing this argument
            return;
         end if;

         --  Option is a flag (no value), continue to next character
         Pos := Pos + 1;
      end loop;

      --  All characters processed as flags - nothing more to do
   end Process_Short_Options_With_Defs;

   ---------------------------------------------------------------------------
   --  Split_Value Implementation
   ---------------------------------------------------------------------------

   procedure Split_Value
     (Value     : String;
      Delimiter : Value_Delimiter;
      Result    : in out Tok.Token_Vector)
   is
      Start_Pos : Positive := Value'First;
      Delim_Pos : Natural;
   begin
      loop
         --  Find next delimiter
         Delim_Pos := Find_Char (Value (Start_Pos .. Value'Last), Delimiter);

         if Delim_Pos = 0 then
            --  No more delimiters, add remaining as final token
            if Start_Pos <= Value'Last then
               Tok.Append (Result, Tok.Make_Option_Value
                 (Value (Start_Pos .. Value'Last)));
            end if;
            exit;
         else
            --  Add token before delimiter
            if Delim_Pos > Start_Pos then
               Tok.Append (Result, Tok.Make_Option_Value
                 (Value (Start_Pos .. Delim_Pos - 1)));
            else
               --  Empty value between delimiters
               Tok.Append (Result, Tok.Make_Option_Value (""));
            end if;
            Start_Pos := Delim_Pos + 1;
         end if;

         exit when Start_Pos > Value'Last;

         pragma Loop_Invariant (Start_Pos >= Value'First);
         pragma Loop_Invariant (Start_Pos <= Value'Last + 1);
      end loop;
   end Split_Value;

   ---------------------------------------------------------------------------
   --  Process_Argument Implementation
   ---------------------------------------------------------------------------

   procedure Process_Argument
     (Arg            : String;
      Context        : in Out Lexer_Context;
      Result_Tokens  : in Out Tok.Token_Vector;
      Success        : out Boolean;
      Error_Msg      : out Ops.Unbounded_String)
   is
   begin
      Success := True;
      Error_Msg := Ops.Null_Unbounded_String;

      --  After delimiter, everything is a positional argument
      if Context.State = State_After_Delimiter then
         Tok.Append (Result_Tokens, Tok.Make_Argument (Arg));
         return;
      end if;

      --  Check for special tokens
      if Is_Delimiter_String (Arg) then
         --  "--" delimiter
         Tok.Append (Result_Tokens, Tok.Make_Delimiter);
         Context.State := State_After_Delimiter;

      elsif Is_Variadic_Sep_String (Arg) then
         --  "++" variadic separator (terminates variadic argument values)
         Tok.Append (Result_Tokens, Tok.Make_Variadic_Sep);

      elsif Is_Stdio_String (Arg) then
         --  Single "-" for stdin/stdout
         Tok.Append (Result_Tokens, Tok.Make_Stdio);

      elsif Is_Long_Option_String (Arg) then
         --  Long option: --name or --name=value
         Process_Long_Option (Arg, Context, Result_Tokens);

      elsif Looks_Like_Negative_Number (Arg) then
         --  Negative decimal like -2.5 - treat as argument, not short option
         Tok.Append (Result_Tokens, Tok.Make_Argument (Arg));

      elsif Is_Short_Option_String (Arg) then
         --  Short option(s): -v or -vf or -ovalue
         Process_Short_Options (Arg, Context, Result_Tokens);

      else
         --  Positional argument
         Tok.Append (Result_Tokens, Tok.Make_Argument (Arg));
      end if;
   end Process_Argument;

   ---------------------------------------------------------------------------
   --  Tokenize Implementation
   ---------------------------------------------------------------------------

   function Tokenize (Input : String) return Tokenize_Result
   is
      Result   : Tokenize_Result;
      Context  : Lexer_Context := Initial_Context;
      Pos      : Natural;
      End_Pos  : Natural;
      Word     : Ops.Unbounded_String;
      Success  : Boolean;
      Err_Msg  : Ops.Unbounded_String;
   begin
      Result.Status := Status_Success;
      Result.Tokens := Tok.Create (Tok.Max_Tokens);
      Result.Error_Message := Ops.Null_Unbounded_String;
      Result.Error_Position := 0;

      if Input'Length = 0 then
         --  Empty input, just add end marker
         Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);
         return Result;
      end if;

      --  Process input string
      Pos := Skip_Whitespace (Input, Input'First);

      while Pos /= 0 and then Pos <= Input'Last loop
         --  Extract next word (handling quotes)
         Extract_Word (Input, Pos, End_Pos, Word);

         if Ops.Length (Word) > 0 then
            --  Process the extracted word as an argument
            Process_Argument
              (Arg           => Ops.To_String (Word),
               Context       => Context,
               Result_Tokens => Result.Tokens,
               Success       => Success,
               Error_Msg     => Err_Msg);

            if not Success then
               Result.Status := Status_Error;
               Result.Error_Message := Err_Msg;
               Result.Error_Position := Pos;
               return Result;
            end if;
         end if;

         --  Move to next word
         if End_Pos >= Input'Last then
            exit;
         end if;
         Pos := Skip_Whitespace (Input, End_Pos + 1);

         pragma Loop_Invariant (Pos = 0 or else Pos > End_Pos);
      end loop;

      --  Add end marker
      Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);

      return Result;
   end Tokenize;

   ---------------------------------------------------------------------------
   --  Tokenize_Args Implementation
   ---------------------------------------------------------------------------

   function Tokenize_Args
     (Args : Aclida.Containers.String_Vectors.Vector) return Tokenize_Result
   is
      use Aclida.Containers.String_Vectors;
      Result   : Tokenize_Result;
      Context  : Lexer_Context := Initial_Context;
      Success  : Boolean;
      Err_Msg  : Ops.Unbounded_String;
   begin
      Result.Status := Status_Success;
      Result.Tokens := Tok.Create (Tok.Max_Tokens);
      Result.Error_Message := Ops.Null_Unbounded_String;
      Result.Error_Position := 0;

      --  Process each argument
      --  SPARK Proof Deferred: Loop invariant removed due to SPARK limitation
      --  with non-scalar objects in declare blocks, works but not yet proven
      for I in First_Index (Args) .. Last_Index (Args) loop
         declare
            Arg_Str : constant String := Get_String (Args, I);
         begin
            if Arg_Str'Length > 0 then
               Process_Argument
                 (Arg           => Arg_Str,
                  Context       => Context,
                  Result_Tokens => Result.Tokens,
                  Success       => Success,
                  Error_Msg     => Err_Msg);

               if not Success then
                  Result.Status := Status_Error;
                  Result.Error_Message := Err_Msg;
                  Result.Error_Position := I;
                  return Result;
               end if;
            end if;
         end;
      end loop;

      --  Add end marker
      Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);

      return Result;
   end Tokenize_Args;

   ---------------------------------------------------------------------------
   --  Tokenize_Args_With_Options Implementation (POSIX Guideline 5)
   ---------------------------------------------------------------------------

   function Tokenize_Args_With_Options
     (Args        : Aclida.Containers.String_Vectors.Vector;
      Option_Defs : Lexer_Option_Def_Array) return Tokenize_Result
   is
      use Aclida.Containers.String_Vectors;
      Result  : Tokenize_Result;
      Context : Lexer_Context := Initial_Context;
   begin
      Result.Status := Status_Success;
      Result.Tokens := Tok.Create (Tok.Max_Tokens);
      Result.Error_Message := Ops.Null_Unbounded_String;
      Result.Error_Position := 0;

      --  If no option definitions, fall back to regular tokenization
      if Option_Defs'Length = 0 then
         return Tokenize_Args (Args);
      end if;

      --  Process each argument with option-aware tokenization
      for I in First_Index (Args) .. Last_Index (Args) loop
         declare
            Arg_Str : constant String := Get_String (Args, I);
         begin
            if Arg_Str'Length > 0 then
               --  After delimiter, everything is positional
               if Context.State = State_After_Delimiter then
                  Tok.Append (Result.Tokens, Tok.Make_Argument (Arg_Str));

               elsif Is_Delimiter_String (Arg_Str) then
                  Tok.Append (Result.Tokens, Tok.Make_Delimiter);
                  Context.State := State_After_Delimiter;

               elsif Is_Variadic_Sep_String (Arg_Str) then
                  Tok.Append (Result.Tokens, Tok.Make_Variadic_Sep);

               elsif Is_Stdio_String (Arg_Str) then
                  Tok.Append (Result.Tokens, Tok.Make_Stdio);

               elsif Is_Long_Option_String (Arg_Str) then
                  Process_Long_Option (Arg_Str, Context, Result.Tokens);

               elsif Looks_Like_Negative_Number (Arg_Str) then
                  --  Negative decimal like -2.5 - treat as argument
                  Tok.Append (Result.Tokens, Tok.Make_Argument (Arg_Str));

               elsif Is_Short_Option_String (Arg_Str) then
                  --  Use option-aware short option processing
                  Process_Short_Options_With_Defs
                    (Arg_Str, Context, Result.Tokens, Option_Defs);

               else
                  --  Positional argument
                  Tok.Append (Result.Tokens, Tok.Make_Argument (Arg_Str));
               end if;
            end if;
         end;
      end loop;

      --  Add end marker
      Tok.Append (Result.Tokens, Tok.Make_End_Of_Input);

      return Result;
   end Tokenize_Args_With_Options;

end Aclida.CLI.Parsing.Lexer;
