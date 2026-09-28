-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Engine - Shell-Agnostic Completion Engine (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-SHELL-004)
--    @relation(FUNC-SHELL-005)
--    @relation(FUNC-SHELL-006)
--    @relation(FUNC-SHELL-007)

with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Parsing.Parser;

package body Aclida.CLI.Completion.Engine is

   package Cmd renames Aclida.CLI.Command;
   package Args renames Aclida.CLI.Arguments;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   use type Args.Argument_Access;

   use type Cmd.Command_Id_Extended;

   ---------------------------------------------------------------------------
   --  Resolve_Partial_Command
   ---------------------------------------------------------------------------

   function Resolve_Partial_Command
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Words : Args.String_Type_Array; Consumed : out Natural)
      return Cmd.Command_Id
   is
      Current_Id : Cmd.Command_Id := Root_Id;
      Consumed_C : Natural := 0;
   begin
      for I in Words'Range loop
         declare
            Word        : constant String_Type := Words (I);
            Word_Len    : constant Natural := Length (Word);
            Found_Id    : constant Cmd.Command_Id_Extended :=
              Cmd.Find_Subcommand (Registry, Current_Id, Word);
         begin
            --  A "--" terminator ends subcommand resolution: everything after
            --  it is a positional argument, never a subcommand name.
            if Word_Len >= 2 and then Element (Word, 1) = '-' and then Element (Word, 2) = '-' then
               if Word_Len = 2 then
                  return Current_Id;
               end if;
               --  Long option token (e.g. "--debug"); skip it so the deepest
               --  subcommand is still recovered when global options precede it
               --  (e.g. `--debug install --p` must resolve to `install`).
               null;
            --  Short option token (e.g. "-v"); skip it for the same reason.
            elsif Word_Len > 0 and then Element (Word, 1) = '-' then
               null;
            elsif Found_Id = Cmd.No_Command then
               --  Plain word that doesn't match any subcommand; stop here
               return Current_Id;
            else
               Current_Id := Found_Id;
               Consumed_C := Consumed_C + 1;
            end if;
         end;
      end loop;

      Consumed := Consumed_C;
      return Current_Id;
   end Resolve_Partial_Command;

   ---------------------------------------------------------------------------
   --  Analyze_Context
   ---------------------------------------------------------------------------

   function Analyze_Context
     (Registry        : Cmd.Command_Registry;
      Resolved_Id     : Cmd.Command_Id;
      Words           : Args.String_Type_Array;
      Consumed        : Natural;
      Cursor          : Positive;
      Argument_Lookup : Argument_Lookup_Access := null) return Completion_Context
   is
      package Par renames Aclida.CLI.Parsing.Parser;

      Cmd_Rec             : constant Cmd.Command := Cmd.Get_Command (Registry, Resolved_Id);
      Options_Terminated  : Boolean := False;
      Position_Count      : Natural := 0;
      Last_Requires_Value : Boolean := False;
      Last_Long_Name      : String_Type := Empty_String;

      function Find_Option_Requires_Value (Long_Name : String_Type) return Boolean is
      begin
         for I in 1 .. Par.Option_Length (Cmd_Rec.Options) loop
            declare
               Opt : constant Par.Option_Def := Par.Option_Vectors.Element (Cmd_Rec.Options, I);
            begin
               if Opt.Long_Name = Long_Name then
                  return Opt.Requires_Value;
               end if;
            end;
         end loop;

         return False;
      end Find_Option_Requires_Value;

      function Find_Short_Option_Requires_Value (Short : Character_Type) return Boolean is
      begin
         for I in 1 .. Par.Option_Length (Cmd_Rec.Options) loop
            declare
               Opt : constant Par.Option_Def := Par.Option_Vectors.Element (Cmd_Rec.Options, I);
            begin
               if Opt.Short_Name = Short then
                  return Opt.Requires_Value;
               end if;
            end;
         end loop;

         return False;
      end Find_Short_Option_Requires_Value;

      function Find_Short_Option_Long_Name (Short : Character_Type) return String_Type is
      begin
         for I in 1 .. Par.Option_Length (Cmd_Rec.Options) loop
            declare
               Opt : constant Par.Option_Def := Par.Option_Vectors.Element (Cmd_Rec.Options, I);
            begin
               if Opt.Short_Name = Short then
                  return Opt.Long_Name;
               end if;
            end;
         end loop;

         return Empty_String;
      end Find_Short_Option_Long_Name;
   begin
      if Cursor > Words'First + 1 + Consumed then
         for I in Words'First + 1 + Consumed .. Cursor - 1 loop
            declare
               Word      : constant String_Type := Words (I);
               Word_Len  : constant Natural := Length (Word);
               Equal_Pos : Natural := 0;
            begin
               if Last_Requires_Value then
                  Last_Requires_Value := False;
                  Last_Long_Name := Empty_String;
               elsif Word = To_String_Type ("--") then
                  Options_Terminated := True;
               elsif not Options_Terminated
                 and then Word_Len >= 2
                 and then Element (Word, 1) = '-'
                 and then Element (Word, 2) = '-'
               then
                  for J in 1 .. Word_Len loop
                     if Element (Word, J) = '=' then
                        Equal_Pos := J;
                        exit;
                     end if;
                  end loop;

                  if Equal_Pos /= 0 then
                     Last_Requires_Value := False;
                     Last_Long_Name := Empty_String;
                  elsif Word_Len > 2 then
                     declare
                        Bare : constant String_Type := Slice (Word, 3, Word_Len);
                     begin
                        Last_Requires_Value := Find_Option_Requires_Value (Bare);
                        if Last_Requires_Value then
                           Last_Long_Name := Bare;
                        else
                           Last_Long_Name := Empty_String;
                        end if;
                     end;
                  end if;
               elsif not Options_Terminated
                 and then Word_Len > 1
                 and then Element (Word, 1) = '-'
               then
                  declare
                     Last_Char : constant Character_Type := Element (Word, Word_Len);
                  begin
                     Last_Requires_Value := Find_Short_Option_Requires_Value (Last_Char);
                     if Last_Requires_Value then
                        Last_Long_Name := Find_Short_Option_Long_Name (Last_Char);
                     else
                        Last_Long_Name := Empty_String;
                     end if;
                  end;
               else
                  Position_Count := Position_Count + 1;
               end if;
            end;
         end loop;
      end if;

      if Last_Requires_Value then
         declare
            Resolved_Arg : Args.Nullable_Argument_Access := null;
         begin
            if Argument_Lookup /= null and then Length (Last_Long_Name) > 0 then
               Resolved_Arg := Argument_Lookup (Last_Long_Name);
            end if;
            return
              (State          => Expecting_Option_Value,
               Command_Id     => Resolved_Id,
               Current_Option => Resolved_Arg,
               Position_Index => Position_Count);
         end;
      elsif Options_Terminated then
         return
           (State          => Expecting_Positional,
            Command_Id     => Resolved_Id,
            Current_Option => null,
            Position_Index => Position_Count);
      elsif Cmd.Has_Subcommands (Cmd_Rec) and then Position_Count = 0 then
         return (State => Expecting_Subcommand, Command_Id => Resolved_Id, Current_Option => null, Position_Index => 0);
      else
         return
           (State          => Expecting_Any,
            Command_Id     => Resolved_Id,
            Current_Option => null,
            Position_Index => Position_Count);
      end if;
   end Analyze_Context;

   ---------------------------------------------------------------------------
   --  Get_Option_Completions
   ---------------------------------------------------------------------------

   --  @relation(FUNC-SHELL-014) @relation(FUNC-SHELL-015)
   function Get_Option_Completions
     (Registry          : Cmd.Command_Registry;
      Target_Command_Id : Cmd.Command_Id;
      Prefix            : String_Type;
      Already_Used      : Args.String_Type_Vectors.Vector := Args.String_Type_Vectors.Empty_Vector;
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single)
      return Completion_Result
   is
      package Par renames Aclida.CLI.Parsing.Parser;

      Result      : Completion_Result := Empty_Result;
      Current_Id  : Cmd.Command_Id_Extended := Target_Command_Id;
      Seen_Longs  : Args.String_Type_Vectors.Vector;
      Seen_Shorts : Args.String_Type_Vectors.Vector;

      function Contains_String (Items : Args.String_Type_Vectors.Vector; Item : String_Type) return Boolean is
      begin
         for I in 1 .. Natural (Args.String_Type_Vectors.Length (Items)) loop
            if Args.String_Type_Vectors.Element (Items, I) = Item then
               return True;
            end if;
         end loop;

         return False;
      end Contains_String;

      function Contains_Result_Value (Value : String_Type) return Boolean is
      begin
         for I in 1 .. Item_Count (Result) loop
            if Completion_Item_Vectors.Element (Result.Items, I).Value = Value then
               return True;
            end if;
         end loop;

         return False;
      end Contains_Result_Value;

      function Is_Filtered_Out (Long_Name : String_Type) return Boolean is
         Arg : Args.Nullable_Argument_Access := null;
      begin
         if Argument_Lookup = null then
            return False;
         end if;

         Arg := Argument_Lookup (Long_Name);

         return Arg /= null and then (Args.Is_Hidden (Arg) or else Args.Is_Deprecated (Arg));
      end Is_Filtered_Out;

      --  Resolve rich argument metadata for a long option name when the lookup
      --  callback is available; returns null otherwise.
      function Resolve_Argument (Long_Name : String_Type) return Args.Nullable_Argument_Access is
      begin
         if Argument_Lookup = null or else Length (Long_Name) = 0 then
            return null;
         end if;

         return Argument_Lookup (Long_Name);
      end Resolve_Argument;

      --  An option whose further occurrence is legal (effective occurrence
      --  policy Repeatable or Last_Wins, resolved against Default_Policy) is
      --  suggested even after use; every other already-used option is
      --  excluded from further suggestions.  Without rich metadata the root
      --  default decides: repetition no longer derives from the arity
      --  (ADR-0029).
      --  @relation(FUNC-SHELL-014) @relation(FUNC-PARSE-025)
      function Is_Repeatable_Def (Long : String_Type) return Boolean is
         use type Aclida.CLI.Occurrences.Occurrence_Declaration;
         Arg : constant Args.Nullable_Argument_Access := Resolve_Argument (Long);
      begin
         if Arg /= null then
            return Args.Is_Repeatable (Args.Argument_Access (Arg), Default_Policy);
         end if;

         return Default_Policy /= Aclida.CLI.Occurrences.Single;
      end Is_Repeatable_Def;

      procedure Append_If_New (Value : String_Type; Description : String_Type) is
      begin
         if not Contains_Result_Value (Value)
           and then String_Types.Starts_With (Value, Prefix)
         then
            Append (Result, Value, Description);
         end if;
      end Append_If_New;

      --  Append the options owned by a single command in the resolved chain.
      --  Is_Target selects the leaf command whose chain is being completed:
      --  ancestor commands only contribute their Inheritable options
      --  (FUNC-SHELL-015), while the leaf contributes all of its own options.
      procedure Append_Command_Options (Command_Id : Cmd.Command_Id; Is_Target : Boolean) is
         Cmd_Rec : constant Cmd.Command := Cmd.Get_Command (Registry, Command_Id);
      begin
         for I in 1 .. Par.Option_Length (Cmd_Rec.Options) loop
            declare
               Opt           : constant Par.Option_Def :=
                 Par.Option_Vectors.Element (Cmd_Rec.Options, I);
               Long          : constant String_Type := Opt.Long_Name;
               Long_Len      : constant Natural := Length (Long);
               Short_Char    : constant Character_Type := Opt.Short_Name;
               Has_Short     : constant Boolean := Short_Char /= Par.No_Short_Option;
               Desc          : constant String_Type := Opt.Description;
               Short_String  : constant String_Type :=
                 (if Has_Short then From_Character (Short_Char) else Empty_String);
               Long_Seen     : constant Boolean :=
                 Long_Len > 0 and then Contains_String (Seen_Longs, Long);
               Short_Seen    : constant Boolean :=
                 Has_Short and then Contains_String (Seen_Shorts, Short_String);
               Was_Used      : constant Boolean :=
                 Long_Len > 0 and then Contains_String (Already_Used, Long);
               Not_Inherited : Boolean := False;
            begin
               --  FUNC-SHELL-015: an ancestor option is not offered unless it
               --  is declared Inheritable. When rich metadata is unavailable
               --  the default (inheritable) is assumed, preserving the
               --  historical chain-walking behaviour.
               if not Is_Target and then Long_Len > 0 then
                  declare
                     Arg : constant Args.Nullable_Argument_Access := Resolve_Argument (Long);
                  begin
                     if Arg /= null and then not Args.Is_Inheritable (Arg) then
                        Not_Inherited := True;
                     end if;
                  end;
               end if;

               if Long_Seen or else Short_Seen then
                  null;
               elsif Long_Len > 0 and then Is_Filtered_Out (Long) then
                  Args.String_Type_Vectors.Append (Seen_Longs, Long);
                  if Has_Short then
                     Args.String_Type_Vectors.Append (Seen_Shorts, Short_String);
                  end if;
               elsif Was_Used and then not Is_Repeatable_Def (Long) then
                  --  FUNC-SHELL-014: an already-used non-repeatable option is
                  --  suppressed from further suggestions (still deduplicated).
                  Args.String_Type_Vectors.Append (Seen_Longs, Long);
                  if Has_Short then
                     Args.String_Type_Vectors.Append (Seen_Shorts, Short_String);
                  end if;
               elsif Not_Inherited then
                  null;
               else
                  if Long_Len > 0 then
                     Append_If_New (To_String_Type ("--") & Long, Desc);
                     Args.String_Type_Vectors.Append (Seen_Longs, Long);
                  end if;

                  if Has_Short then
                     Append_If_New (To_String_Type ("-") & Short_String, Desc);
                     Args.String_Type_Vectors.Append (Seen_Shorts, Short_String);
                  end if;
               end if;
            end;
         end loop;
      end Append_Command_Options;
   begin
      while Current_Id /= Cmd.No_Command loop
         Append_Command_Options
           (Command_Id => Cmd.Command_Id (Current_Id),
            Is_Target  => Cmd.Command_Id (Current_Id) = Target_Command_Id);
         Current_Id := Cmd.Get_Parent_Command (Registry, Cmd.Command_Id (Current_Id));
      end loop;

      --  Built-in --help is always available
      --  I18N-LOCALIZATION (§4.6.AC, ctxt "builtin-description", D4
      --  identity): the completion-candidate descriptions are user-visible
      --  prose and route through the seam.
      Append_If_New
        (To_String_Type ("--help"),
         I18n_Calls.Tr (To_String_Type ("Display help for this command"), "builtin-description"));

      if Cmd.Get_Parent_Command (Registry, Target_Command_Id) = Cmd.No_Command then
         Append_If_New
           (To_String_Type ("--version"),
            I18n_Calls.Tr (To_String_Type ("Display version information"), "builtin-description"));
      end if;

      return Result;
   end Get_Option_Completions;

   --  @relation(FUNC-SHELL-014)
   function Get_Option_Completions
     (Registry          : Cmd.Command_Registry;
      Target_Command_Id : Cmd.Command_Id;
      Prefix            : String_Type;
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single)
      return Completion_Result
   is
   begin
      return Get_Option_Completions
        (Registry          => Registry,
         Target_Command_Id => Target_Command_Id,
         Prefix            => Prefix,
         Already_Used      => Args.String_Type_Vectors.Empty_Vector,
         Argument_Lookup   => Argument_Lookup,
         Default_Policy    => Default_Policy);
   end Get_Option_Completions;

   ---------------------------------------------------------------------------
   --  Get_Subcommand_Completions
   ---------------------------------------------------------------------------

   function Get_Subcommand_Completions
     (Registry : Cmd.Command_Registry; Target_Command_Id : Cmd.Command_Id; Prefix : String_Type)
      return Completion_Result
   is
      Result  : Completion_Result := Empty_Result;
      Cmd_Rec : constant Cmd.Command := Cmd.Get_Command (Registry, Target_Command_Id);
   begin
      for I in 1 .. Cmd.Subcommand_Count (Cmd_Rec) loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (Cmd_Rec, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            Name    : constant String := As_UTF_8 (Cmd.Get_Name (Sub_Cmd));
            --  REQ-TOPIC-008: declared topics carry the " (topic)" annotation
            --  in their descriptive text; filtering (prefix/deprecated/hidden)
            --  and ordering are untouched — identical treatment flows through
            --  Filter_By_Prefix and every shell backend.
            Desc    : constant String :=
              As_UTF_8 (Cmd.Get_Description (Sub_Cmd))
              & (if Cmd.Is_Topic_Mode (Sub_Cmd) then " (topic)" else "");
         begin
            --  Skip deprecated and hidden commands @relation(FUNC-SHELL-001)
            if not Cmd.Is_Deprecated (Sub_Cmd)
              and then not Cmd.Is_Hidden (Sub_Cmd)
              and then String_Types.Starts_With (To_String_Type (Name), Prefix)
            then
               Append (Result, To_String_Type (Name), To_String_Type (Desc));
            end if;
         end;
      end loop;

      return Result;
   end Get_Subcommand_Completions;

   ---------------------------------------------------------------------------
   --  Filter_By_Prefix
   ---------------------------------------------------------------------------

   procedure Filter_By_Prefix (Result : in out Completion_Result; Prefix : String_Type) is
      Filtered           : Completion_Result := Empty_Result;
      Filtered_Directive : constant Completion_Directive := Result.Directive;
   begin
      if Length (Prefix) = 0 then
         return;  --  Empty prefix matches everything

      end if;

      for I in 1 .. Item_Count (Result) loop
         declare
            Item : constant Completion_Item := Completion_Item_Vectors.Element (Result.Items, I);
         begin
            if Starts_With (Item.Value, Prefix) then
               Completion_Item_Vectors.Append (Filtered.Items, Item);
            end if;
         end;
      end loop;

      Filtered.Directive := Filtered_Directive;
      Result := Filtered;
   end Filter_By_Prefix;

   ---------------------------------------------------------------------------
   --  Generate_Completions (main entry point)
   ---------------------------------------------------------------------------

   function Generate_Completions
     (Registry        : Cmd.Command_Registry;
      Root_Id         : Cmd.Command_Id;
      Words           : Args.String_Type_Array;
      Cursor          : Positive;
      Argument_Lookup : Argument_Lookup_Access := null;
      Default_Policy  : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single)
      return Completion_Result
   is
      Consumed    : Natural;
      Resolved_Id : Cmd.Command_Id;
      Context     : Completion_Context;
      Result      : Completion_Result;
      Cursor_Word : constant String_Type := Words (Cursor);

      --  Words before cursor (for command resolution)
      --  Skip first word (binary name) and resolve from remaining
      subtype Pre_Cursor_Range is Positive range Words'First + 1 .. Positive'Max (Words'First, Cursor - 1);
      Pre_Words : constant Args.String_Type_Array := Words (Pre_Cursor_Range);

      Cursor_Starts_Dash : constant Boolean :=
        Length (Cursor_Word) >= 1 and then Element (Cursor_Word, 1) = '-';

      --  Collect the long option/flag names (without the "--" prefix) that
      --  already appear on the command line before the cursor.  These are
      --  threaded into Get_Option_Completions so that non-repeatable options
      --  already matched are excluded from further suggestions
      --  (FUNC-SHELL-014).  Only explicit long-form "--name[=value]" words are
      --  gathered; the corresponding rich argument metadata (when available)
      --  decides repeatability exactly.
      function Collect_Already_Used return Args.String_Type_Vectors.Vector is
         Used : Args.String_Type_Vectors.Vector;

         function Already_Present (Item : String_Type) return Boolean is
         begin
            for K in 1 .. Natural (Args.String_Type_Vectors.Length (Used)) loop
               if Args.String_Type_Vectors.Element (Used, K) = Item then
                  return True;
               end if;
            end loop;

            return False;
         end Already_Present;
      begin
         for I in Pre_Cursor_Range loop
            declare
               Word     : constant String_Type := Words (I);
               Word_Len : constant Natural := Length (Word);
               Equal_Pos : Natural := 0;
            begin
               --  Only explicit long-form options "--name" or "--name=value".
               if Word_Len >= 3
                 and then Element (Word, 1) = '-'
                 and then Element (Word, 2) = '-'
               then
                  for J in 3 .. Word_Len loop
                     if Element (Word, J) = '=' then
                        Equal_Pos := J;
                        exit;
                     end if;
                  end loop;

                  declare
                     Name_Len : constant Natural :=
                       (if Equal_Pos = 0 then Word_Len else Equal_Pos - 1);
                     Name     : constant String_Type := Slice (Word, 3, Name_Len);
                  begin
                     if not Already_Present (Name) then
                        Args.String_Type_Vectors.Append (Used, Name);
                     end if;
                  end;
               end if;
            end;
         end loop;

         return Used;
      end Collect_Already_Used;
   begin
      --  Step 1: Resolve the deepest matching command from pre-cursor words
      Resolved_Id := Resolve_Partial_Command (Registry, Root_Id, Pre_Words, Consumed);

      --  Step 2: Analyze what kind of completion the cursor expects
      Context := Analyze_Context (Registry, Resolved_Id, Words, Consumed, Cursor, Argument_Lookup);

      --  Step 3: Generate candidates based on context
      --  When the word being completed already begins with '-' the user is
      --  typing an option/flag name, so always offer option-name completions
      --  (with already-used non-repeatable exclusion, FUNC-SHELL-014)
      --  regardless of the option-value state that a prior "--opt" would
      --  otherwise imply.
      if Cursor_Starts_Dash then
         declare
            Used : constant Args.String_Type_Vectors.Vector := Collect_Already_Used;
         begin
            Result := Get_Option_Completions
              (Registry          => Registry,
               Target_Command_Id => Context.Command_Id,
               Prefix            => Cursor_Word,
               Already_Used      => Used,
               Argument_Lookup   => Argument_Lookup,
               Default_Policy    => Default_Policy);
         end;
      else
         case Context.State is
            when Expecting_Subcommand   =>
               --  Offer both subcommands and options
               Result := Get_Subcommand_Completions (Registry, Context.Command_Id, Cursor_Word);
               declare
                  Opt_Result : constant Completion_Result :=
                    Get_Option_Completions
                      (Registry, Context.Command_Id, Cursor_Word, Argument_Lookup, Default_Policy => Default_Policy);
               begin
                  for I in 1 .. Item_Count (Opt_Result) loop
                     Completion_Item_Vectors.Append
                       (Result.Items,
                        Completion_Item_Vectors.Element (Opt_Result.Items, I));
                  end loop;
               end;

            when Expecting_Option_Value =>
               --  If we have a current option with a completion provider, use it
               if Context.Current_Option /= null then
                  declare
                     Provider : constant Completion_Provider_Access :=
                       Args.Get_Completion_Provider (Context.Current_Option);
                     Hint     : constant Value_Hint_Kind := Args.Get_Value_Hint (Context.Current_Option);
                  begin
                     if Provider /= null then
                        Result := Provider (Cursor_Word);
                     elsif Hint /= No_Hint then
                        Result := Apply_Value_Hint (Hint);
                     else
                        Result := Empty_Result;
                     end if;
                  end;
               else
                  Result := Empty_Result;
               end if;

            when Expecting_Positional   =>
               --  Positional argument — try value hint or provider if available
               Result := Empty_Result;

            when Expecting_Any          =>
               --  Could be option or positional; offer options
               Result :=
                 Get_Option_Completions
                   (Registry, Context.Command_Id, Cursor_Word, Argument_Lookup, Default_Policy => Default_Policy);
         end case;
      end if;

      --  Step 4: Filter by prefix (already partially done in generators
      --  but this catches cross-context candidates)
      Filter_By_Prefix (Result, Cursor_Word);

      return Result;
   end Generate_Completions;

end Aclida.CLI.Completion.Engine;
