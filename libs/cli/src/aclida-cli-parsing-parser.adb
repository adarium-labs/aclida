-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Parser - Command-Line Parser (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-PARSE-021)
--    @relation(FUNC-PARSE-022)
--    @relation(FUNC-PARSE-024)
--    @relation(FUNC-PARSE-027)

with Aclida.CLI.Arity;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Parsing.Lexer;

package body Aclida.CLI.Parsing.Parser
  with SPARK_Mode
is

   use type Tok.Token_Kind;

   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Ari renames Aclida.CLI.Arity;

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   ---------------------------------------------------------------------------
   --  Error_Of Implementation
   ---------------------------------------------------------------------------

   function Error_Of (Result : Parse_Result) return Parse_Diagnostic
   is (Result.Error);

   --  I18N-LOCALIZATION (§4.6.M): D4-routed parser diagnostics (ctxt
   --  "error", ADR-0027).  SPARK_Mode Off islands per ADR-0003 — the seam
   --  consultation is an indirect call through process-wide state.
   --  The option as the user typed it: "--name" for a long token, "-n" for
   --  a short one (Token_Value carries the name without its dashes).
   function Dashed (Token_Value : String_Type; Is_Long : Boolean) return String_Type
   is ((if Is_Long then To_String_Type ("--") else To_String_Type ("-")) & Token_Value);

   function Missing_Value_Message (Option_Name : String_Type) return String_Type with SPARK_Mode => Off is
   begin
      --  The parameter is the option name with its dashes, as typed.
      return
        I18n_Calls.Tr_Template
          (Msgid   => "the option '{0}' has no value",
           Ctxt    => "error",
           Params  => [1 => Option_Name],
           Default => To_String_Type ("the option '") & Option_Name & To_String_Type ("' has no value"));
   end Missing_Value_Message;

   --  B8 / llr_8_parse.51: a flag declared without a value given an attached
   --  value.  The parameter is the option spelling with its dashes.
   function Unexpected_Value_Message (Option_Name : String_Type) return String_Type with SPARK_Mode => Off is
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "option '{0}' does not take a value",
           Ctxt    => "error",
           Params  => [1 => Option_Name],
           Default => To_String_Type ("option '") & Option_Name & To_String_Type ("' does not take a value"));
   end Unexpected_Value_Message;

   function Unknown_Option_Message (Token_Value : String_Type) return String_Type with SPARK_Mode => Off is
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "the option '{0}' is not defined",
           Ctxt    => "error",
           Params  => [1 => Token_Value],
           Default => To_String_Type ("the option '") & Token_Value & To_String_Type ("' is not defined"));
   end Unknown_Option_Message;

   --  Decimal image without a leading space; the capacity diagnostics must
   --  read "limit 1000 tokens", never "limit  1000" (llr_8_parse.50).
   function Decimal_Image (Value : Natural) return String_Type is
      Raw   : constant String := Natural'Image (Value);
      First : Positive := Raw'First;
   begin
      while First <= Raw'Last and then Raw (First) = ' ' loop
         First := First + 1;
      end loop;
      return To_String_Type (Raw (First .. Raw'Last));
   end Decimal_Image;

   --  The diagnostic of an exhausted parse-tree capacity; it names the limit.
   function Too_Many_Arguments_Message return String_Type
   is (To_String_Type (String'("too many command-line arguments (limit "))
       & Decimal_Image (AST.Max_Nodes)
       & To_String_Type (String'(" nodes)")));

   --  The diagnostic of an exhausted collector capacity; it names the limit.
   function Too_Many_Unknown_Message return String_Type
   is (To_String_Type (String'("too many unknown parameters (limit "))
       & Decimal_Image (AST.MAX_UNKNOWN_PARAMETERS)
       & To_String_Type (String'(")")));

   ---------------------------------------------------------------------------
   --  Option Definition Implementation
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Option
     (Short          : Character_Type;
      Long           : String_Type;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Option_Def is
   begin
      return
        (Short_Name     => Short,
         Long_Name      => Long,
         Requires_Value => Requires_Value,
         Description    => Description,
         Is_Variadic    => Is_Variadic,
         Max_Values     => Max_Values,
         Optional_Value => Optional_Value,
         Delimiters     => Delimiters,
         others         => <>);
   end Def_Option;

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Long_Option
     (Long           : String_Type;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Option_Def is
   begin
      return
        (Short_Name     => No_Short_Option,
         Long_Name      => Long,
         Requires_Value => Requires_Value,
         Description    => Description,
         Is_Variadic    => Is_Variadic,
         Max_Values     => Max_Values,
         Optional_Value => Optional_Value,
         Delimiters     => Delimiters,
         others         => <>);
   end Def_Long_Option;

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Short_Option
     (Short          : Character_Type;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Option_Def is
   begin
      return
        (Short_Name     => Short,
         Long_Name      => Empty_String,
         Requires_Value => Requires_Value,
         Description    => Description,
         Is_Variadic    => Is_Variadic,
         Max_Values     => Max_Values,
         Optional_Value => Optional_Value,
         Delimiters     => Delimiters,
         others         => <>);
   end Def_Short_Option;

   --  @relation(FUNC-PARSE-024)
   function Def_Flag
     (Short : Character_Type; Long : String_Type; Description : String_Type := Empty_String) return Option_Def is
   begin
      return
        (Short_Name     => Short,
         Long_Name      => Long,
         Requires_Value => False,
         Is_Variadic    => False,
         Description    => Description,
         Max_Values     => 1,
         others         => <>);
   end Def_Flag;

   --  @relation(FUNC-PARSE-027)
   function With_Level (Def : Option_Def; Level : Natural; Inherited : Boolean) return Option_Def is
      Result : Option_Def := Def;
   begin
      Result.Level := Level;
      Result.Inherited := Inherited;
      return Result;
   end With_Level;

   --  @relation(FUNC-PARSE-024)
   function Options_Equal (Left, Right : Option_Def) return Boolean is
   begin
      return
        Left.Short_Name = Right.Short_Name
        and then Left.Long_Name = Right.Long_Name
        and then Left.Requires_Value = Right.Requires_Value
        and then Left.Is_Variadic = Right.Is_Variadic
        and then Left.Max_Values = Right.Max_Values
        and then Left.Optional_Value = Right.Optional_Value
        and then Left.Delimiters = Right.Delimiters;
   end Options_Equal;

   ---------------------------------------------------------------------------
   --  Internal Helper Functions
   ---------------------------------------------------------------------------

   function Next_Is_Value (Tokens : Tok.Token_Vector; Index : Tok.Token_Index) return Boolean is
      Next_Idx : constant Tok.Token_Index := Index + 1;
   begin
      if Next_Idx > Tok.Last_Index (Tokens) then
         return False;
      end if;

      declare
         Next_Token : constant Tok.Token := Tok.Element (Tokens, Next_Idx);
      begin
         return Next_Token.Kind = Tok.Option_Value;
      end;
   end Next_Is_Value;

   function Peek_Next (Tokens : Tok.Token_Vector; Index : Tok.Token_Index) return Tok.Token is
      Next_Idx : constant Tok.Token_Index := Index + 1;
   begin
      if Next_Idx > Tok.Last_Index (Tokens) then
         return Tok.Make_End_Of_Input;
      end if;
      return Tok.Element (Tokens, Next_Idx);
   end Peek_Next;

   function Matches_Option (Token : Tok.Token; Opt : Option_Def) return Boolean is
      Token_Value : constant String_Type := Token.Value;
   begin
      case Token.Kind is
         when Tok.Short_Option =>
            return Length (Token_Value) = 1 and then Element (Token_Value, 1) = Opt.Short_Name;

         when Tok.Long_Option  =>
            return
              not Is_Empty (Opt.Long_Name)
              and then (Token_Value = Opt.Long_Name
                        or else (not Opt.Requires_Value and then Token_Value = To_String_Type ("no-") & Opt.Long_Name));

         when others           =>
            return False;
      end case;
   end Matches_Option;

   ---------------------------------------------------------------------------
   --  Process_Token Implementation
   ---------------------------------------------------------------------------

   procedure Process_Token
     (Token   : Tok.Token;
      Context : in out Parser_Context;
      Tree    : in out AST.Parse_Tree;
      Tokens  : Tok.Token_Vector;
      Success : out Boolean;
      Error   : out Parse_Diagnostic)
   is
      Token_Value : constant String_Type := Token.Value;

      --  The capacity is checked in the node-producing branches only: a full
      --  tree is a defined parse error before any Add_*, never a failing
      --  precondition, while End_Of_Input and every token that appends
      --  nothing never fail the check (llr_8_parse.50; RRA-F2).
      function Fits return Boolean
      is (Natural (AST.Length (Tree.Nodes)) < AST.Max_Nodes);

      procedure Reject_Overflow is
      begin
         Success := False;
         Error :=
           (Kind     => Error_Too_Many_Arguments,
            Message  => Too_Many_Arguments_Message,
            Token    => Empty_String,
            Is_Long  => False,
            Loc      => No_Loc,
            Position => Natural (Context.Current_Index));
      end Reject_Overflow;
   begin
      Success := True;

      --  After delimiter, everything is positional
      if Context.State = State_After_Delimiter then
         case Token.Kind is
            when Tok.Argument | Tok.Short_Option | Tok.Long_Option | Tok.Option_Value =>
               if not Fits then
                  Reject_Overflow;
                  return;
               end if;
               AST.Add_Argument (Tree, Token_Value, Token.Loc);

            when Tok.Stdio                                                            =>
               if not Fits then
                  Reject_Overflow;
                  return;
               end if;
               AST.Add_Argument (Tree, To_String_Type ("-"), Token.Loc);

            when Tok.End_Of_Input                                                     =>
               Context.State := State_Done;

            when others                                                               =>
               null;  --  Ignore delimiters after delimiter
         end case;
         return;
      end if;

      --  Normal parsing mode
      case Token.Kind is
         when Tok.Short_Option =>
            --  Check if next token is a value
            if Next_Is_Value (Tokens, Context.Current_Index) then
               --  Option with value
               if not Fits then
                  Reject_Overflow;
                  return;
               end if;
               declare
                  Value_Token : constant Tok.Token := Peek_Next (Tokens, Context.Current_Index);
                  Opt         : constant AST.Parsed_Option :=
                    AST.Make_Option
                      (Token_Value,
                       Value_Token.Value,
                       Is_Long   => False,
                       Name_Loc  => Token.Loc,
                       Value_Loc => Value_Token.Loc);
               begin
                  AST.Add_Option (Tree, Opt);
                  --  Skip the value token (will be advanced in main loop)
                  Context.Current_Index := Context.Current_Index + 1;
               end;
            else
               --  Flag (no value)
               if not Fits then
                  Reject_Overflow;
                  return;
               end if;
               AST.Add_Flag (Tree, AST.Make_Flag (Token_Value, Is_Long => False, Present => True, Loc => Token.Loc));
            end if;

         when Tok.Long_Option  =>
            --  Check if next token is a value
            if Next_Is_Value (Tokens, Context.Current_Index) then
               --  Option with value
               if not Fits then
                  Reject_Overflow;
                  return;
               end if;
               declare
                  Value_Token : constant Tok.Token := Peek_Next (Tokens, Context.Current_Index);
                  Opt         : constant AST.Parsed_Option :=
                    AST.Make_Option
                      (Token_Value,
                       Value_Token.Value,
                       Is_Long   => True,
                       Name_Loc  => Token.Loc,
                       Value_Loc => Value_Token.Loc);
               begin
                  AST.Add_Option (Tree, Opt);
                  Context.Current_Index := Context.Current_Index + 1;
               end;
            else
               --  Flag (no value)
               if not Fits then
                  Reject_Overflow;
                  return;
               end if;
               AST.Add_Flag (Tree, AST.Make_Flag (Token_Value, Is_Long => True, Present => True, Loc => Token.Loc));
            end if;

         when Tok.Option_Value =>
            --  Standalone value (shouldn't happen in normal flow, treat as arg)
            if not Fits then
               Reject_Overflow;
               return;
            end if;
            AST.Add_Argument (Tree, Token_Value, Token.Loc);

         when Tok.Argument     =>
            if not Fits then
               Reject_Overflow;
               return;
            end if;
            AST.Add_Argument (Tree, Token_Value, Token.Loc);

         when Tok.Delimiter    =>
            --  Mark_Delimiter appends only the first time: a repeated marker
            --  appends nothing and must not fail the capacity check.
            if not Tree.Has_Delimiter then
               if not Fits then
                  Reject_Overflow;
                  return;
               end if;
               AST.Mark_Delimiter (Tree);
            end if;
            Context.State := State_After_Delimiter;

         when Tok.Stdio        =>
            --  Mark_Stdio appends only the first time.
            if not Tree.Has_Stdio then
               if not Fits then
                  Reject_Overflow;
                  return;
               end if;
               AST.Mark_Stdio (Tree);
            end if;

         when Tok.Flag         =>
            --  Explicit flag token
            if not Fits then
               Reject_Overflow;
               return;
            end if;
            AST.Add_Flag (Tree, AST.Make_Flag (Token_Value, Is_Long => True, Present => True, Loc => Token.Loc));

         when Tok.End_Of_Input =>
            Context.State := State_Done;

         when Tok.Variadic_Sep =>
            --  The "++" separator marks end of variadic argument values
            --  Record it in AST for higher-level variadic handling
            if not Fits then
               Reject_Overflow;
               return;
            end if;
            AST.Mark_Variadic_Sep (Tree);
      end case;
   end Process_Token;

   ---------------------------------------------------------------------------
   --  Parse Implementation
   ---------------------------------------------------------------------------

   function Parse (Tokens : Tok.Token_Vector) return Parse_Result is
      Result  : Parse_Result;
      Context : Parser_Context := Initial_Context;
      Success : Boolean;
      Error   : Parse_Diagnostic;
   begin
      Result.Tree := AST.Empty_Tree;

      --  Process all tokens
      --  SPARK Proof Deferred: Loop invariant removed due to SPARK limitation
      --  with non-scalar objects in declare blocks, works but not yet proven
      while Context.Current_Index <= Tok.Last_Index (Tokens) and then Context.State /= State_Done loop
         declare
            Current_Token : constant Tok.Token := Tok.Element (Tokens, Context.Current_Index);
         begin
            Process_Token
              (Token   => Current_Token,
               Context => Context,
               Tree    => Result.Tree,
               Tokens  => Tokens,
               Success => Success,
               Error   => Error);

            if not Success then
               Result := (Status => Parse_Error, Tree => Result.Tree, Error => Error);
               return Result;
            end if;
         end;

         Context.Current_Index := Context.Current_Index + 1;
      end loop;

      return Result;
   end Parse;

   ---------------------------------------------------------------------------
   --  Parse_String Implementation
   ---------------------------------------------------------------------------

   function Parse_String (Input : String_Type) return Parse_Result is
      Lex_Result : constant Lex.Tokenize_Result := Lex.Tokenize (Input);
   begin
      if not Lex.Is_Success (Lex_Result) then
         return (Status => Parse_Error, Tree => AST.Empty_Tree, Error => Lex.Error_Of (Lex_Result));
      end if;

      return Parse (Lex_Result.Tokens);
   end Parse_String;

   ---------------------------------------------------------------------------
   --  Parse_With_Options Implementation
   ---------------------------------------------------------------------------

   function Parse_With_Options
     (Tokens : Tok.Token_Vector; Options : Option_Vector; Mode : Unknown_Parameter_Mode := Mode_Strict)
      return Parse_Result
   is
      Result  : Parse_Result;
      Context : Parser_Context := Initial_Context;
      Success : Boolean;
      Error   : Parse_Diagnostic;

      --  Index of the definition the token binds to: among the matching
      --  definitions visible at the token's level, the one of the greatest
      --  level, the first one on a tie (FUNC-PARSE-027, amended).  When no
      --  matching definition is visible, the first matching one gives the
      --  token shape (an out-of-scope occurrence consumes its values; the
      --  binding step reports it).  0 = the spelling is declared nowhere.
      --  @relation(FUNC-PARSE-027)
      function Find_Def (Token : Tok.Token) return Natural is
         Best        : Natural := 0;
         Best_Exact  : Boolean := False;
         Shape       : Natural := 0;
         Shape_Exact : Boolean := False;

         --  An exact long-name match, as opposed to the "no-" negation
         --  synthesis (T6/llr_8_parse.12).
         function Is_Exact_Long (Def : Option_Def) return Boolean
         is (Token.Kind = Tok.Long_Option and then not Is_Empty (Def.Long_Name) and then Token.Value = Def.Long_Name);
      begin
         for I in Option_Vectors.First_Index (Options) .. Option_Vectors.Last_Index (Options) loop
            declare
               Def   : constant Option_Def := Option_Vectors.Element (Options, I);
               Exact : constant Boolean := Is_Exact_Long (Def);
            begin
               if Matches_Option (Token, Def) then
                  if Shape = 0 or else (Exact and then not Shape_Exact) then
                     Shape := I;
                     Shape_Exact := Exact;
                  end if;
                  if Is_Visible (Def, Token.Level) then
                     if Best = 0 then
                        Best := I;
                        Best_Exact := Exact;
                     elsif Def.Level > Option_Vectors.Element (Options, Best).Level then
                        Best := I;
                        Best_Exact := Exact;
                     elsif Def.Level = Option_Vectors.Element (Options, Best).Level
                       and then Exact
                       and then not Best_Exact
                     then
                        Best := I;
                        Best_Exact := Exact;
                     end if;
                  end if;
               end if;
            end;
         end loop;
         return (if Best > 0 then Best else Shape);
      end Find_Def;

      --  Check if token matches any defined option
      function Is_Known_Option (Token : Tok.Token) return Boolean
      is (Find_Def (Token) > 0);

      --  Get option definition for token
      function Get_Option_Def (Token : Tok.Token) return Option_Def is
         Index : constant Natural := Find_Def (Token);
      begin
         if Index > 0 then
            return Option_Vectors.Element (Options, Index);
         end if;
         --  Return a dummy definition (shouldn't reach here with proper use)
         return Def_Flag (No_Short_Option, Empty_String, Empty_String);
      end Get_Option_Def;

      --  True while one more AST node fits (the derived capacity,
      --  llr_8_parse.50).  Every Add_* below is guarded by it.
      function Room_For_Node return Boolean
      is (Natural (AST.Length (Result.Tree.Nodes)) < AST.Max_Nodes);

      --  Record an exhausted node capacity as a defined parse error.
      procedure Fail_Overflow (Position : Natural) is
      begin
         Result :=
           (Status => Parse_Error,
            Tree   => Result.Tree,
            Error  =>
              (Kind     => Error_Too_Many_Arguments,
               Message  => Too_Many_Arguments_Message,
               Token    => Empty_String,
               Is_Long  => False,
               Loc      => No_Loc,
               Position => Position));
      end Fail_Overflow;

   begin
      Result.Tree := AST.Empty_Tree;

      --  SPARK Proof Deferred: Loop invariant removed due to SPARK limitation
      --  with non-scalar objects in declare blocks, works but not yet proven
      while Context.Current_Index <= Tok.Last_Index (Tokens) and then Context.State /= State_Done loop
         declare
            Current_Token : constant Tok.Token := Tok.Element (Tokens, Context.Current_Index);
            Token_Value   : constant String_Type := Current_Token.Value;
         begin
            --  After delimiter, everything is positional
            if Context.State = State_After_Delimiter then
               case Current_Token.Kind is
                  when Tok.Argument | Tok.Short_Option | Tok.Long_Option | Tok.Option_Value =>
                     if not Room_For_Node then
                        Fail_Overflow (Natural (Context.Current_Index));
                        return Result;
                     end if;
                     AST.Add_Argument (Result.Tree, Token_Value, Current_Token.Loc);

                  when Tok.Stdio                                                            =>
                     if not Room_For_Node then
                        Fail_Overflow (Natural (Context.Current_Index));
                        return Result;
                     end if;
                     AST.Add_Argument (Result.Tree, To_String_Type ("-"), Current_Token.Loc);

                  when Tok.End_Of_Input                                                     =>
                     Context.State := State_Done;

                  when others                                                               =>
                     null;
               end case;

            elsif Current_Token.Kind = Tok.Short_Option or else Current_Token.Kind = Tok.Long_Option then
               --  Check if this is a known option
               if Is_Known_Option (Current_Token) then
                  declare
                     Opt_Def : constant Option_Def := Get_Option_Def (Current_Token);
                     Is_Long : constant Boolean := Current_Token.Kind = Tok.Long_Option;
                     --  Token index of the option token (Collector-mode
                     --  out-of-scope reporting) @relation(FUNC-PARSE-027)
                     Opt_Pos : constant Natural := Natural (Context.Current_Index);
                  begin
                     if Opt_Def.Requires_Value then
                        --  Option requires value - look for it
                        --  First check for --opt=value syntax (Option_Value token)
                        --  An optional value takes only a value token of the
                        --  same argv element (FUNC-PARSE-029: a free-standing
                        --  Option_Value such as an invalid short word is not attached).
                        if Next_Is_Value (Tokens, Context.Current_Index)
                          and then (not Opt_Def.Optional_Value
                                    or else Peek_Next (Tokens, Context.Current_Index).Loc.Arg = Current_Token.Loc.Arg)
                        then
                           declare
                              Value_Token : constant Tok.Token := Peek_Next (Tokens, Context.Current_Index);
                           begin
                              if not Room_For_Node then
                                 Fail_Overflow (Natural (Context.Current_Index));
                                 return Result;
                              end if;
                              --  An attached value carries exactly one value and
                              --  no continuation (FUNC-PARSE-024)
                              AST.Add_Option
                                (Result.Tree,
                                 AST.Make_Option
                                   (Token_Value,
                                    Value_Token.Value,
                                    Is_Long,
                                    Position  => Opt_Pos,
                                    Name_Loc  => Current_Token.Loc,
                                    Value_Loc => Value_Token.Loc,
                                    Tag       => Opt_Def.Tag));
                              Context.Current_Index := Context.Current_Index + 1;
                           end;
                        elsif Opt_Def.Optional_Value then
                           --  Bare occurrence of an optional-value option: it
                           --  binds the implicit values; the next token is NOT
                           --  consumed (FUNC-PARSE-029)
                           if not Room_For_Node then
                              Fail_Overflow (Natural (Context.Current_Index));
                              return Result;
                           end if;
                           AST.Add_Option
                             (Result.Tree,
                              AST.Make_Option_No_Value
                                (Token_Value,
                                 Is_Long,
                                 Position => Opt_Pos,
                                 Name_Loc => Current_Token.Loc,
                                 Tag      => Opt_Def.Tag));
                        else
                           --  Check for space-separated value (--opt value syntax)
                           --  Next token must be Argument (not another option,
                           --  delimiter, variadic separator, or end of input)
                           declare
                              Next_Tok : constant Tok.Token := Peek_Next (Tokens, Context.Current_Index);
                           begin
                              if Next_Tok.Kind = Tok.Argument then
                                 if not Room_For_Node then
                                    Fail_Overflow (Natural (Context.Current_Index));
                                    return Result;
                                 end if;
                                 --  Consume argument as option value
                                 AST.Add_Option
                                   (Result.Tree,
                                    AST.Make_Option
                                      (Token_Value,
                                       Next_Tok.Value,
                                       Is_Long,
                                       Position  => Opt_Pos,
                                       Name_Loc  => Current_Token.Loc,
                                       Value_Loc => Next_Tok.Loc,
                                       Tag       => Opt_Def.Tag));
                                 Context.Current_Index := Context.Current_Index + 1;

                                 --  For variadic options, consume additional
                                 --  consecutive Argument tokens as values of
                                 --  the SAME occurrence, bounded by the
                                 --  per-occurrence maximum (FUNC-PARSE-024).
                                 --  Tokens beyond it are left to later
                                 --  parsing (positionals).  With declared
                                 --  delimiters, Taken counts the FIELDS of
                                 --  each captured word (FUNC-PARSE-015).
                                 if Opt_Def.Is_Variadic then
                                    declare
                                       Taken : Natural :=
                                         Ari.Delimited_Field_Count (Next_Tok.Value, Opt_Def.Delimiters);
                                    begin
                                       while Taken < Opt_Def.Max_Values
                                         and then Context.Current_Index < Tok.Last_Index (Tokens)
                                       loop
                                          declare
                                             Lookahead : constant Tok.Token :=
                                               Peek_Next (Tokens, Context.Current_Index);
                                          begin
                                             exit when Lookahead.Kind /= Tok.Argument;
                                             if not Room_For_Node then
                                                Fail_Overflow (Natural (Context.Current_Index));
                                                return Result;
                                             end if;
                                             AST.Add_Option
                                               (Result.Tree,
                                                AST.Make_Option
                                                  (Token_Value,
                                                   Lookahead.Value,
                                                   Is_Long,
                                                   Is_Continuation => True,
                                                   Position        => Opt_Pos,
                                                   Name_Loc        => Current_Token.Loc,
                                                   Value_Loc       => Lookahead.Loc,
                                                   Tag             => Opt_Def.Tag));
                                             Context.Current_Index := Context.Current_Index + 1;
                                             Taken :=
                                               Natural'Min
                                                 (Positive'Last - 1,
                                                  Taken
                                                  + Ari.Delimited_Field_Count (Lookahead.Value, Opt_Def.Delimiters));
                                          end;
                                       end loop;
                                    end;
                                 end if;
                              else
                                 --  Missing required value
                                 Result :=
                                   (Status => Parse_Error,
                                    Tree   => Result.Tree,
                                    Error  =>
                                      (Kind     => Error_Missing_Value,
                                       Message  => Missing_Value_Message (Dashed (Token_Value, Is_Long)),
                                       Token    => Token_Value,
                                       Is_Long  => Is_Long,
                                       Loc      => Current_Token.Loc,
                                       Position => Natural (Context.Current_Index)));
                                 return Result;
                              end if;
                           end;
                        end if;
                     else
                        --  B8 / llr_8_parse.51: a flag declared without a value
                        --  given an attached value from the same argv element
                        --  is a usage error, never a silent extra positional.
                        if Next_Is_Value (Tokens, Context.Current_Index)
                          and then Peek_Next (Tokens, Context.Current_Index).Loc.Arg = Current_Token.Loc.Arg
                        then
                           Result :=
                             (Status => Parse_Error,
                              Tree   => Result.Tree,
                              Error  =>
                                (Kind     => Error_Unexpected_Value,
                                 Message  => Unexpected_Value_Message (Dashed (Token_Value, Is_Long)),
                                 Token    => Token_Value,
                                 Is_Long  => Is_Long,
                                 Loc      => Current_Token.Loc,
                                 Position => Natural (Context.Current_Index)));
                           return Result;
                        end if;

                        --  Detect negation via "no-" prefix on the long form
                        --  only. Short flags keep their original token value
                        --  so lookups like Has_Flag ("v") still resolve.
                        declare
                           Is_Negated : constant Boolean := Is_Long and then Token_Value /= Opt_Def.Long_Name;
                           Flag_Name  : constant String_Type := (if Is_Long then Opt_Def.Long_Name else Token_Value);
                        begin
                           if not Room_For_Node then
                              Fail_Overflow (Natural (Context.Current_Index));
                              return Result;
                           end if;
                           AST.Add_Flag
                             (Result.Tree,
                              AST.Make_Flag
                                (Flag_Name,
                                 Is_Long,
                                 Present  => not Is_Negated,
                                 Position => Opt_Pos,
                                 Loc      => Current_Token.Loc));
                        end;
                     end if;
                  end;
               else
                  --  Unknown option - handle based on mode @relation(FUNC-PARSE-007)
                  case Mode is
                     when Mode_Strict     =>
                        --  Error on unknown (default behavior)
                        Result :=
                          (Status => Parse_Error,
                           Tree   => Result.Tree,
                           Error  =>
                             (Kind     => Error_Unknown_Option,
                              Message  =>
                                Unknown_Option_Message (Dashed (Token_Value, Current_Token.Kind = Tok.Long_Option)),
                              Token    => Token_Value,
                              Is_Long  => Current_Token.Kind = Tok.Long_Option,
                              Loc      => Current_Token.Loc,
                              Position => Natural (Context.Current_Index)));
                        return Result;

                     when Mode_Permissive =>
                        --  Silently skip the unknown option @relation(FUNC-PARSE-007)
                        --  If followed by =value (Option_Value token), skip that too
                        if Next_Is_Value (Tokens, Context.Current_Index) then
                           Context.Current_Index := Context.Current_Index + 1;
                        end if;

                     when Mode_Collector  =>
                        --  Collect the unknown parameter for later retrieval @relation(FUNC-PARSE-007)
                        declare
                           Collected : AST.Unknown_Parameter;
                        begin
                           Collected.Name := Token_Value;
                           Collected.Is_Long := Current_Token.Kind = Tok.Long_Option;
                           Collected.Position := Natural (Context.Current_Index);
                           Collected.Loc := Current_Token.Loc;

                           --  Capture =value if present (Option_Value token from lexer split)
                           if Next_Is_Value (Tokens, Context.Current_Index) then
                              declare
                                 Value_Token : constant Tok.Token := Peek_Next (Tokens, Context.Current_Index);
                              begin
                                 Collected.Value := Value_Token.Value;
                              end;
                              Context.Current_Index := Context.Current_Index + 1;
                           else
                              Collected.Value := Empty_String;
                           end if;

                           if AST.Unknown_Count (Result.Tree) >= AST.MAX_UNKNOWN_PARAMETERS then
                              Result :=
                                (Status => Parse_Error,
                                 Tree   => Result.Tree,
                                 Error  =>
                                   (Kind     => Error_Too_Many_Arguments,
                                    Message  => Too_Many_Unknown_Message,
                                    Token    => Empty_String,
                                    Is_Long  => False,
                                    Loc      => No_Loc,
                                    Position => Natural (Context.Current_Index)));
                              return Result;
                           end if;
                           AST.Add_Unknown (Result.Tree, Collected);
                        end;
                  end case;
               end if;

            else
               --  Process other tokens normally
               Process_Token
                 (Token   => Current_Token,
                  Context => Context,
                  Tree    => Result.Tree,
                  Tokens  => Tokens,
                  Success => Success,
                  Error   => Error);

               if not Success then
                  Result := (Status => Parse_Error, Tree => Result.Tree, Error => Error);
                  return Result;
               end if;
            end if;
         end;

         Context.Current_Index := Context.Current_Index + 1;
      end loop;

      return Result;
   end Parse_With_Options;

end Aclida.CLI.Parsing.Parser;
