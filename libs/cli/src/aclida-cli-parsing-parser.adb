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

package body Aclida.CLI.Parsing.Parser
  with SPARK_Mode
is

   use type Tok.Token_Kind;

   package Ari renames Aclida.CLI.Arity;

   ---------------------------------------------------------------------------
   --  Error_Of Implementation
   ---------------------------------------------------------------------------

   function Error_Of (Result : Parse_Result) return Parse_Diagnostic
   is (Result.Error);

   --  The default English text of the three option diagnostics.  The
   --  parameter is the option spelling with its dashes, as typed (Dashed,
   --  at most MAX_DIAGNOSTIC_TOKEN_LENGTH + 2 characters: the bound makes
   --  each concatenation provable, llr_8_parse.55).
   --  The parser stores this text untranslated; Localized_Message
   --  (Parse_Messages) translates it at render time from the same Kind,
   --  Token and Is_Long.
   function Missing_Value_Message (Option_Name : String_Type) return String_Type
   is (To_String_Type ("the option '") & Option_Name & To_String_Type ("' has no value"))
   with Pre => Length (Option_Name) <= MAX_DIAGNOSTIC_TOKEN_LENGTH + 2;

   --  B8 / llr_8_parse.51: a flag declared without a value given an attached
   --  value.
   function Unexpected_Value_Message (Option_Name : String_Type) return String_Type
   is (To_String_Type ("option '") & Option_Name & To_String_Type ("' does not take a value"))
   with Pre => Length (Option_Name) <= MAX_DIAGNOSTIC_TOKEN_LENGTH + 2;

   function Unknown_Option_Message (Option_Name : String_Type) return String_Type
   is (To_String_Type ("the option '") & Option_Name & To_String_Type ("' is not defined"))
   with Pre => Length (Option_Name) <= MAX_DIAGNOSTIC_TOKEN_LENGTH + 2;

   --  ASCII octets are well-formed UTF-8: each one is its own sequence.
   procedure Lemma_ASCII_Well_Formed (Text : String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => (for all C of Text => Character'Pos (C) <= 127),
     Post   => Aclida.UTF_8.Is_Well_Formed (Text)
   is
   begin
      null;
   end Lemma_ASCII_Well_Formed;

   --  Decimal image without a leading space; the capacity diagnostics must
   --  read "limit 1000 tokens", never "limit  1000" (llr_8_parse.50).  Natural
   --  has at most ten decimal digits: they are written right to left into a
   --  zero-padded buffer, and the leading zeros are skipped.
   function Decimal_Image (Value : Natural) return Aclida.UTF_8.UTF_8_String
   with Post => Decimal_Image'Result'Length in 1 .. 10 and then (for all C of Decimal_Image'Result => C in '0' .. '9')
   is
      Buffer : String (1 .. 10) := [others => '0'];
      Rest   : Natural := Value;
      First  : Positive := 1;
   begin
      for Index in reverse 1 .. 10 loop
         Buffer (Index) := Character'Val (Character'Pos ('0') + Rest mod 10);
         Rest := Rest / 10;
         pragma Loop_Invariant (for all J in 1 .. 10 => Buffer (J) in '0' .. '9');
      end loop;
      while First < 10 and then Buffer (First) = '0' loop
         First := First + 1;
         pragma Loop_Invariant (First in 1 .. 10);
         pragma Loop_Variant (Increases => First);
      end loop;
      Lemma_ASCII_Well_Formed (Buffer (First .. 10));
      return Buffer (First .. 10);
   end Decimal_Image;

   --  The diagnostic of an exhausted parse-tree capacity; it names the limit.
   function Too_Many_Arguments_Message return String_Type
   is (To_String_Type (String'("too many command-line arguments (limit "))
       & To_String_Type (Decimal_Image (AST.Max_Nodes))
       & To_String_Type (String'(" nodes)")));

   --  The diagnostic of an exhausted collector capacity; it names the limit.
   --  Every octet is ASCII (a literal and decimal digits), so the text is
   --  well-formed UTF-8 whatever its pieces: it is built as a String, and the
   --  ASCII lemma states the predicate before it is returned.
   function Too_Many_Unknown_Message return Aclida.UTF_8.UTF_8_String is
      Head    : constant String := "too many unknown parameters (limit ";
      Image   : constant Aclida.UTF_8.UTF_8_String := Decimal_Image (AST.MAX_UNKNOWN_PARAMETERS);
      Message : constant String := Head & Image & ")";
   begin
      pragma Assert (for all C of Head => Character'Pos (C) <= 127);
      pragma Assert (for all C of Image => Character'Pos (C) <= 127);
      Lemma_ASCII_Well_Formed (Message);
      return Message;
   end Too_Many_Unknown_Message;

   ---------------------------------------------------------------------------
   --  Option Definition Implementation
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Option
     (Short          : Character_Type;
      Long           : Aclida.UTF_8.UTF_8_String;
      Requires_Value : Boolean := True;
      Description    : Aclida.UTF_8.UTF_8_String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : Aclida.UTF_8.UTF_8_String := "") return Option_Def is
   begin
      return
        (Short_Name       => Short,
         Long_Text        => To_Option_Text (Long),
         Requires_Value   => Requires_Value,
         Description_Text => To_Option_Text (Description),
         Is_Variadic      => Is_Variadic,
         Max_Values       => Max_Values,
         Optional_Value   => Optional_Value,
         Delimiters_Text  => To_Option_Text (Delimiters),
         others           => <>);
   end Def_Option;

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Long_Option
     (Long           : Aclida.UTF_8.UTF_8_String;
      Requires_Value : Boolean := True;
      Description    : Aclida.UTF_8.UTF_8_String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : Aclida.UTF_8.UTF_8_String := "") return Option_Def is
   begin
      return
        (Short_Name       => No_Short_Option,
         Long_Text        => To_Option_Text (Long),
         Requires_Value   => Requires_Value,
         Description_Text => To_Option_Text (Description),
         Is_Variadic      => Is_Variadic,
         Max_Values       => Max_Values,
         Optional_Value   => Optional_Value,
         Delimiters_Text  => To_Option_Text (Delimiters),
         others           => <>);
   end Def_Long_Option;

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029)
   function Def_Short_Option
     (Short          : Character_Type;
      Requires_Value : Boolean := True;
      Description    : Aclida.UTF_8.UTF_8_String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : Aclida.UTF_8.UTF_8_String := "") return Option_Def is
   begin
      return
        (Short_Name       => Short,
         Long_Text        => Empty_Option_Text,
         Requires_Value   => Requires_Value,
         Description_Text => To_Option_Text (Description),
         Is_Variadic      => Is_Variadic,
         Max_Values       => Max_Values,
         Optional_Value   => Optional_Value,
         Delimiters_Text  => To_Option_Text (Delimiters),
         others           => <>);
   end Def_Short_Option;

   --  @relation(FUNC-PARSE-024)
   function Def_Flag
     (Short : Character_Type; Long : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "")
      return Option_Def is
   begin
      return
        (Short_Name       => Short,
         Long_Text        => To_Option_Text (Long),
         Requires_Value   => False,
         Is_Variadic      => False,
         Description_Text => To_Option_Text (Description),
         Max_Values       => 1,
         others           => <>);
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
        and then Long_Name (Left) = Long_Name (Right)
        and then Left.Requires_Value = Right.Requires_Value
        and then Left.Is_Variadic = Right.Is_Variadic
        and then Left.Max_Values = Right.Max_Values
        and then Left.Optional_Value = Right.Optional_Value
        and then Delimiters (Left) = Delimiters (Right);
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
      Token_Value : constant Aclida.UTF_8.UTF_8_String := Tok.Get_Value (Token);
   begin
      case Token.Kind is
         when Tok.Short_Option =>
            return Token_Value'Length = 1 and then Token_Value (Token_Value'First) = Opt.Short_Name;

         when Tok.Long_Option  =>
            return
              Long_Name (Opt) /= ""
              and then (Token_Value = Long_Name (Opt)
                        or else (not Opt.Requires_Value
                                 and then Token_Value'Length >= 3
                                 and then Token_Value (Token_Value'First .. Token_Value'First + 2) = "no-"
                                 and then Token_Value (Token_Value'First + 3 .. Token_Value'Last) = Long_Name (Opt)));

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
      Token_Value : constant Aclida.UTF_8.UTF_8_String := Tok.Get_Value (Token);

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
               AST.Add_Argument (Tree, "-", Token.Loc);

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
                       Tok.Get_Value (Value_Token),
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
                       Tok.Get_Value (Value_Token),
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
         is (Token.Kind = Tok.Long_Option
             and then Long_Name (Def) /= ""
             and then Tok.Get_Value (Token) = Long_Name (Def));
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
         return Def_Flag (No_Short_Option, "", "");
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
            Token_Value   : constant Aclida.UTF_8.UTF_8_String := Tok.Get_Value (Current_Token);
         begin
            --  After delimiter, everything is positional
            if Context.State = State_After_Delimiter then
               case Current_Token.Kind is
                  when Tok.Argument | Tok.Short_Option | Tok.Long_Option | Tok.Option_Value =>
                     if not Room_For_Node then
                        Fail_Overflow (Natural (Context.Current_Index));
                        return Result;
                     end if;
                     AST.Add_Argument (Result.Tree, Tok.Get_Value (Current_Token), Current_Token.Loc);

                  when Tok.Stdio                                                            =>
                     if not Room_For_Node then
                        Fail_Overflow (Natural (Context.Current_Index));
                        return Result;
                     end if;
                     AST.Add_Argument (Result.Tree, "-", Current_Token.Loc);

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
                                   (Tok.Get_Value (Current_Token),
                                    Tok.Get_Value (Value_Token),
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
                                (Tok.Get_Value (Current_Token),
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
                                      (Tok.Get_Value (Current_Token),
                                       Tok.Get_Value (Next_Tok),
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
                                         Ari.Field_Count_Up_To
                                           (To_String_Type (Tok.Get_Value (Next_Tok)),
                                            To_String_Type (Delimiters (Opt_Def)),
                                            Opt_Def.Max_Values);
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
                                                  (Tok.Get_Value (Current_Token),
                                                   Tok.Get_Value (Lookahead),
                                                   Is_Long,
                                                   Is_Continuation => True,
                                                   Position        => Opt_Pos,
                                                   Name_Loc        => Current_Token.Loc,
                                                   Value_Loc       => Lookahead.Loc,
                                                   Tag             => Opt_Def.Tag));
                                             Context.Current_Index := Context.Current_Index + 1;
                                             declare
                                                Added : constant Natural :=
                                                  Ari.Field_Count_Up_To
                                                    (To_String_Type (Tok.Get_Value (Lookahead)),
                                                     To_String_Type (Delimiters (Opt_Def)),
                                                     Opt_Def.Max_Values);
                                             begin
                                                --  Saturating addition: no overflow obligation for the prover. The
                                                --  loop guard (Taken < Max_Values) ends the run at the cap.
                                                if Added >= Natural'Last - Taken then
                                                   Taken := Natural'Last;
                                                else
                                                   Taken := Taken + Added;
                                                end if;
                                             end;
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
                                       Message  =>
                                         Missing_Value_Message (Dashed (To_String_Type (Token_Value), Is_Long)),
                                       Token    => To_String_Type (Token_Value),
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
                                 Message  => Unexpected_Value_Message (Dashed (To_String_Type (Token_Value), Is_Long)),
                                 Token    => To_String_Type (Token_Value),
                                 Is_Long  => Is_Long,
                                 Loc      => Current_Token.Loc,
                                 Position => Natural (Context.Current_Index)));
                           return Result;
                        end if;

                        --  Detect negation via "no-" prefix on the long form
                        --  only. Short flags keep their original token value
                        --  so lookups like Has_Flag ("v") still resolve.
                        declare
                           Is_Negated : constant Boolean := Is_Long and then Token_Value /= Long_Name (Opt_Def);
                           Flag_Name  : constant Aclida.UTF_8.UTF_8_String :=
                             (if Is_Long then Long_Name (Opt_Def) else Tok.Get_Value (Current_Token));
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
                                Unknown_Option_Message
                                  (Dashed (To_String_Type (Token_Value), Current_Token.Kind = Tok.Long_Option)),
                              Token    => To_String_Type (Token_Value),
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
                           Collected_Position : constant Natural := Natural (Context.Current_Index);
                           --  Computed once: neither Context.Current_Index nor Tokens changes before its uses
                           Has_Value          : constant Boolean := Next_Is_Value (Tokens, Context.Current_Index);
                           --  Capture =value if present (Option_Value token from lexer split)
                           Collected_Value    : constant Aclida.UTF_8.UTF_8_String :=
                             (if Has_Value then Tok.Get_Value (Peek_Next (Tokens, Context.Current_Index)) else "");
                        begin
                           if Has_Value then
                              Context.Current_Index := Context.Current_Index + 1;
                           end if;

                           if AST.Unknown_Count (Result.Tree) >= AST.MAX_UNKNOWN_PARAMETERS then
                              Result :=
                                (Status => Parse_Error,
                                 Tree   => Result.Tree,
                                 Error  =>
                                   (Kind     => Error_Too_Many_Arguments,
                                    Message  => To_String_Type (Too_Many_Unknown_Message),
                                    Token    => Empty_String,
                                    Is_Long  => False,
                                    Loc      => No_Loc,
                                    Position => Natural (Context.Current_Index)));
                              return Result;
                           end if;
                           AST.Add_Unknown
                             (Result.Tree,
                              AST.Make_Unknown
                                (Name     => Tok.Get_Value (Current_Token),
                                 Value    => Collected_Value,
                                 Is_Long  => Current_Token.Kind = Tok.Long_Option,
                                 Position => Collected_Position,
                                 Loc      => Current_Token.Loc));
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
