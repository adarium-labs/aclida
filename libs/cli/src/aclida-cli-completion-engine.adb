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
with String_Types;
with Aclida.CLI.Command_Lookup;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Short_Names;
with Aclida.CLI.Text_Seam;
with Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8.Simple_Case;
with Aclida.UTF_8.Substitution;
with SPARK.Containers.Formal.Unbounded_Vectors;

package body Aclida.CLI.Completion.Engine is

   package Cmd renames Aclida.CLI.Command;
   package Args renames Aclida.CLI.Arguments;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Lookup renames Aclida.CLI.Command_Lookup;
   use type Args.Argument_Access;

   --  Octet-level helpers on the UTF-8 words (ADR-0045): positions are 1-based
   --  from the first octet of the text, whatever its lower bound.
   function Length (Text : Aclida.UTF_8.UTF_8_String) return Natural
   is (Text'Length);

   function Element (Text : Aclida.UTF_8.UTF_8_String; Index : Positive) return Character
   is (Text (Text'First + Index - 1))
   with Pre => Index <= Text'Length;

   function Slice (Text : Aclida.UTF_8.UTF_8_String; First_Index, Last_Index : Natural) return Aclida.UTF_8.UTF_8_String
   is (Text (Text'First + First_Index - 1 .. Text'First + Last_Index - 1))
   with Pre => First_Index <= Last_Index + 1 and then Last_Index <= Text'Length;

   function Text_Of (Item : Aclida.UTF_8_Storage.Stored_String) return Aclida.UTF_8.UTF_8_String
   renames Aclida.UTF_8_Storage.Value;

   function Starts_With (Text, Prefix : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Text'Length >= Prefix'Length and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);

   --  The UTF-8 text of a run of code points (the scalar values of Run).
   function Encode_Run (Run : Wide_Wide_String) return Aclida.UTF_8.UTF_8_String is
      Result : Aclida.UTF_8_Storage.Stored_String;
   begin
      for C of Run loop
         Aclida.UTF_8_Storage.Append (Result, Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (C)));
      end loop;
      return Aclida.UTF_8_Storage.Value (Result);
   end Encode_Run;

   --  The completion words as the engine reads them (stored UTF-8, ADR-0045: the engine
   --  reads them through Text_Of; the public boundary stores the UTF-8
   --  words of the caller with To_Words.
   type Word_Array is array (Positive range <>) of Aclida.UTF_8_Storage.Stored_String;

   --  The option names the completion collects, as the engine reads them.
   package Name_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Aclida.UTF_8_Storage."=");

   function To_Words (Items : Aclida.Containers.String_Vectors.Vector) return Word_Array is
      Result : Word_Array (1 .. Natural (Aclida.Containers.String_Vectors.Length (Items)));
   begin
      for I in Result'Range loop
         Result (I) := Aclida.UTF_8_Storage.To_Stored (Aclida.Containers.String_Vectors.Element (Items, I));
      end loop;
      return Result;
   end To_Words;

   ---------------------------------------------------------------------------
   --  Sub-command lookup: the same walk and name comparison as Command.Find_Text
   --  (Command_Lookup.Find_Child), the completion word staying a Aclida.UTF_8.UTF_8_String.
   ---------------------------------------------------------------------------

   function Find_Sub_Text
     (Registry : Cmd.Command_Registry; Parent_Id : Cmd.Command_Id; Name : Aclida.UTF_8.UTF_8_String)
      return Cmd.Command_Id_Extended
   is (Lookup.Find_Subcommand_Text (Registry, Parent_Id, String_Types.To_String_Type (Name)));

   ---------------------------------------------------------------------------
   --  Option lookup along the command chain (FUNC-SHELL-019)
   ---------------------------------------------------------------------------

   --  The option definition of command Id or, inherited, of its nearest
   --  ancestor that declares it: by long name when Long is not empty, else
   --  by short name.  Found is False when no command of the chain has it.
   procedure Find_Chain_Option
     (Registry : Cmd.Command_Registry;
      Id       : Cmd.Command_Id;
      Long     : Aclida.UTF_8.UTF_8_String;
      Short    : Aclida.CLI.Short_Names.Optional_Short_Name;
      Def      : out Aclida.CLI.Parsing.Parser.Option_Def;
      Found    : out Boolean)
   is
      package Par renames Aclida.CLI.Parsing.Parser;
      Current : Cmd.Command_Id_Extended := Id;
   begin
      Def := Par.Def_Flag (Short, (Long));
      Found := False;
      while Current /= Cmd.No_Command loop
         declare
            Cmd_Rec : constant Cmd.Command := Cmd.Get_Command (Registry, Current);
         begin
            for I in 1 .. Cmd.Option_Definition_Count (Cmd_Rec) loop
               declare
                  Opt : constant Par.Option_Def := Cmd.Get_Option_Definition (Cmd_Rec, I);
               begin
                  if (Length (Long) > 0 and then (Par.Long_Name (Opt)) = Long)
                    or else (Length (Long) = 0
                             and then Short /= Aclida.CLI.Short_Names.No_Short
                             and then Opt.Short_Name = Short)
                  then
                     Def := Opt;
                     Found := True;
                     return;
                  end if;
               end;
            end loop;
         end;
         Current := Cmd.Get_Parent_Command (Registry, Current);
      end loop;
   end Find_Chain_Option;

   --  How an option word ("--name", "--name=value", "-abc") of command Id
   --  reads: Next_Is_Value when the word leaves its value to the next word
   --  (a value-taking option without "=" or attached value), and the long
   --  name of that value-taking option (empty for a short-only one).
   procedure Classify_Option_Word
     (Registry      : Cmd.Command_Registry;
      Id            : Cmd.Command_Id;
      Word          : Aclida.UTF_8.UTF_8_String;
      Next_Is_Value : out Boolean;
      Value_Of      : out Aclida.UTF_8_Storage.Stored_String)
   is
      Word_Len : constant Natural := Length (Word);
      Def      : Aclida.CLI.Parsing.Parser.Option_Def;
      Found    : Boolean;
   begin
      Next_Is_Value := False;
      Value_Of := Aclida.UTF_8_Storage.To_Stored ("");
      if Word_Len > 2 and then Element (Word, 2) = '-' then
         for J in 3 .. Word_Len loop
            if Element (Word, J) = '=' then
               return;
            end if;
         end loop;
         Find_Chain_Option (Registry, Id, Slice (Word, 3, Word_Len), Aclida.CLI.Short_Names.No_Short, Def, Found);
         --  A bare optional-value option leaves the next word alone
         --  (FUNC-SHELL-020 AC3, FUNC-PARSE-029)
         if Found and then Def.Requires_Value and then not Def.Optional_Value then
            Next_Is_Value := True;
            Value_Of := Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.Parsing.Parser.Long_Name (Def));
         end if;
      elsif Word_Len > 1 then
         --  Short cluster, read code point by code point (full UTF-8 width):
         --  a code point of the short-name domain is looked up by its raw key
         --  (Find_By_Short); any other code point names no option.  The first
         --  value-taking name takes the rest of the word as its value, or the
         --  next word when it is the last code point.
         declare
            Text     : constant Aclida.UTF_8.UTF_8_String :=
              Aclida.CLI.Text_Seam.Message_Text ((Word), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
            Text_Len : constant Natural := Text'Length;
            Offset   : Natural := 1;
            Width    : Natural;
         begin
            while Offset < Text_Len loop
               Width := Aclida.UTF_8.Sequence_Width_At (Text, Offset);
               declare
                  Code : constant Wide_Wide_Character :=
                    Wide_Wide_Character'Val (Aclida.UTF_8.Case_Mapping.Decode (Text, Text'First + Offset).Code_Point);
                  Name : constant Aclida.CLI.Short_Names.Optional_Short_Name :=
                    (if Aclida.CLI.Short_Names.Is_Valid_Short_Name (Code)
                     then Code
                     else Aclida.CLI.Short_Names.No_Short);
               begin
                  Find_Chain_Option (Registry, Id, "", Name, Def, Found);
                  if Found and then Def.Requires_Value then
                     if Offset + Width = Text_Len and then not Def.Optional_Value then
                        Next_Is_Value := True;
                        Value_Of := Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.Parsing.Parser.Long_Name (Def));
                     end if;
                     return;
                  end if;
               end;
               Offset := Offset + Width;
            end loop;
         end;
      end if;
   end Classify_Option_Word;

   function Is_Option_Word (Word : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Length (Word) > 1 and then Element (Word, 1) = '-' and then Word /= ("--"));

   function Resolve_Partial_Words
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Words : Word_Array; Consumed : out Natural)
      return Cmd.Command_Id
   is
      Current_Id : Cmd.Command_Id := Root_Id;
      Skip_Value : Boolean := False;
      Value_Of   : Aclida.UTF_8_Storage.Stored_String;
   begin
      Consumed := 0;
      for I in Words'Range loop
         declare
            Word : constant Aclida.UTF_8.UTF_8_String := Text_Of (Words (I));
         begin
            if Skip_Value then
               --  The value of the previous option, never a sub-command name
               --  (FUNC-SHELL-019).
               Skip_Value := False;
            elsif Word = "--" then
               --  Everything after "--" is positional.
               exit;
            elsif Is_Option_Word (Word) then
               --  Options may precede the sub-command (`--debug install`).
               Classify_Option_Word (Registry, Current_Id, Word, Skip_Value, Value_Of);
            else
               declare
                  Found_Id : constant Cmd.Command_Id_Extended := Find_Sub_Text (Registry, Current_Id, Word);
               begin
                  --  A plain word that names no sub-command is a positional.
                  exit when Found_Id = Cmd.No_Command;
                  Current_Id := Found_Id;
                  Consumed := I - Words'First + 1;
               end;
            end if;
         end;
      end loop;

      return Current_Id;
   end Resolve_Partial_Words;

   function Analyze_Words
     (Registry        : Cmd.Command_Registry;
      Resolved_Id     : Cmd.Command_Id;
      Words           : Word_Array;
      Consumed        : Natural;
      Cursor          : Positive;
      Argument_Lookup : Argument_Lookup_Access := null) return Completion_Context
   is
      Cmd_Rec             : constant Cmd.Command := Cmd.Get_Command (Registry, Resolved_Id);
      Options_Terminated  : Boolean := False;
      Position_Count      : Natural := 0;
      Last_Requires_Value : Boolean := False;
      Last_Long_Name      : Aclida.UTF_8_Storage.Stored_String;
   begin
      --  Words after the last sub-command name; option values are read with
      --  the options of the whole chain (inherited ones included,
      --  FUNC-SHELL-019).
      if Cursor > Words'First + 1 + Consumed then
         for I in Words'First + 1 + Consumed .. Cursor - 1 loop
            declare
               Word : constant Aclida.UTF_8.UTF_8_String := Text_Of (Words (I));
            begin
               if Last_Requires_Value then
                  Last_Requires_Value := False;
                  Last_Long_Name := Aclida.UTF_8_Storage.To_Stored ("");
               elsif not Options_Terminated and then Word = ("--") then
                  Options_Terminated := True;
               elsif not Options_Terminated and then Is_Option_Word (Word) then
                  Classify_Option_Word (Registry, Resolved_Id, Word, Last_Requires_Value, Last_Long_Name);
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
            if Argument_Lookup /= null and then Length (Text_Of (Last_Long_Name)) > 0 then
               Resolved_Arg := Argument_Lookup (Text_Of (Last_Long_Name));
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
   end Analyze_Words;

   ---------------------------------------------------------------------------
   --  Get_Option_Completions
   ---------------------------------------------------------------------------

   --  @relation(FUNC-SHELL-014) @relation(FUNC-SHELL-015)
   function Get_Option_Completions
     (Registry          : Cmd.Command_Registry;
      Target_Command_Id : Cmd.Command_Id;
      Prefix            : Aclida.UTF_8.UTF_8_String;
      Already_Used      : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (0);
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single)
      return Completion_Result
   is
      package Par renames Aclida.CLI.Parsing.Parser;

      Result      : Completion_Result := Empty_Result;
      Current_Id  : Cmd.Command_Id_Extended := Target_Command_Id;
      Seen_Longs  : Name_Vectors.Vector;
      Seen_Shorts : Name_Vectors.Vector;

      function Contains_Used
        (Items : Aclida.Containers.String_Vectors.Vector; Item : Aclida.UTF_8.UTF_8_String) return Boolean is
      begin
         for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Items)) loop
            if Aclida.Containers.String_Vectors.Element (Items, I) = Item then
               return True;
            end if;
         end loop;
         return False;
      end Contains_Used;

      function Contains_String (Items : Name_Vectors.Vector; Item : Aclida.UTF_8.UTF_8_String) return Boolean is
      begin
         for I in 1 .. Natural (Name_Vectors.Length (Items)) loop
            if Text_Of (Name_Vectors.Element (Items, I)) = Item then
               return True;
            end if;
         end loop;

         return False;
      end Contains_String;

      function Contains_Result_Value (Value : Aclida.UTF_8.UTF_8_String) return Boolean is
      begin
         for I in 1 .. Item_Count (Result) loop
            if Value_Of (Completion_Item_Vectors.Element (Result.Items, I)) = Value then
               return True;
            end if;
         end loop;

         return False;
      end Contains_Result_Value;

      function Is_Filtered_Out (Long_Name : Aclida.UTF_8.UTF_8_String) return Boolean is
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
      function Resolve_Argument (Long_Name : Aclida.UTF_8.UTF_8_String) return Args.Nullable_Argument_Access is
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
      function Is_Repeatable_Def (Long : Aclida.UTF_8.UTF_8_String) return Boolean is
         use type Aclida.CLI.Occurrences.Occurrence_Declaration;
         Arg : constant Args.Nullable_Argument_Access := Resolve_Argument (Long);
      begin
         if Arg /= null then
            return Args.Is_Repeatable (Args.Argument_Access (Arg), Default_Policy);
         end if;

         return Default_Policy /= Aclida.CLI.Occurrences.Single;
      end Is_Repeatable_Def;

      procedure Append_If_New (Value : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String) is
      begin
         if not Contains_Result_Value (Value) and then Starts_With (Value, Prefix) then
            Append (Result, (Value), (Description));
         end if;
      end Append_If_New;

      --  Append the options owned by a single command in the resolved chain.
      --  Is_Target selects the leaf command whose chain is being completed:
      --  ancestor commands only contribute their Inheritable options
      --  (FUNC-SHELL-015), while the leaf contributes all of its own options.
      procedure Append_Command_Options (Command_Id : Cmd.Command_Id; Is_Target : Boolean) is
         Cmd_Rec : constant Cmd.Command := Cmd.Get_Command (Registry, Command_Id);
      begin
         for I in 1 .. Cmd.Option_Definition_Count (Cmd_Rec) loop
            declare
               Opt           : constant Par.Option_Def := Cmd.Get_Option_Definition (Cmd_Rec, I);
               Long          : constant Aclida.UTF_8.UTF_8_String := (Par.Long_Name (Opt));
               Long_Len      : constant Natural := Length (Long);
               Short_Char    : constant Aclida.CLI.Short_Names.Optional_Short_Name := Opt.Short_Name;
               Has_Short     : constant Boolean := Short_Char /= Par.No_Short_Option;
               Desc          : constant Aclida.UTF_8.UTF_8_String := (Par.Description (Opt));
               Short_String  : constant Aclida.UTF_8.UTF_8_String :=
                 (if Has_Short then (Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (Short_Char))) else "");
               Long_Seen     : constant Boolean := Long_Len > 0 and then Contains_String (Seen_Longs, Long);
               Short_Seen    : constant Boolean := Has_Short and then Contains_String (Seen_Shorts, Short_String);
               Was_Used      : constant Boolean := Long_Len > 0 and then Contains_Used (Already_Used, Long);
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
                  Name_Vectors.Append (Seen_Longs, Aclida.UTF_8_Storage.To_Stored (Long));
                  if Has_Short then
                     Name_Vectors.Append (Seen_Shorts, Aclida.UTF_8_Storage.To_Stored (Short_String));
                  end if;
               elsif Was_Used and then not Is_Repeatable_Def (Long) then
                  --  FUNC-SHELL-014: an already-used non-repeatable option is
                  --  suppressed from further suggestions (still deduplicated).
                  Name_Vectors.Append (Seen_Longs, Aclida.UTF_8_Storage.To_Stored (Long));
                  if Has_Short then
                     Name_Vectors.Append (Seen_Shorts, Aclida.UTF_8_Storage.To_Stored (Short_String));
                  end if;
               elsif Not_Inherited then
                  null;
               else
                  if Long_Len > 0 then
                     Append_If_New (("--") & Long, Desc);
                     Name_Vectors.Append (Seen_Longs, Aclida.UTF_8_Storage.To_Stored (Long));
                  end if;

                  if Has_Short then
                     Append_If_New (("-") & Short_String, Desc);
                     Name_Vectors.Append (Seen_Shorts, Aclida.UTF_8_Storage.To_Stored (Short_String));
                  end if;
               end if;
            end;
         end loop;
      end Append_Command_Options;
   begin
      while Current_Id /= Cmd.No_Command loop
         Append_Command_Options
           (Command_Id => Cmd.Command_Id (Current_Id), Is_Target => Cmd.Command_Id (Current_Id) = Target_Command_Id);
         Current_Id := Cmd.Get_Parent_Command (Registry, Cmd.Command_Id (Current_Id));
      end loop;

      --  Built-in --help is always available
      --  I18N-LOCALIZATION (§4.6.AC, ctxt "builtin-description", D4
      --  identity): the completion-candidate descriptions are user-visible
      --  prose and route through the seam.
      Append_If_New (("--help"), (I18n_Calls.Tr ("Display help for this command", "builtin-description")));

      if Cmd.Get_Parent_Command (Registry, Target_Command_Id) = Cmd.No_Command then
         Append_If_New (("--version"), (I18n_Calls.Tr ("Display version information", "builtin-description")));
      end if;

      return Result;
   end Get_Option_Completions;

   --  @relation(FUNC-SHELL-014)
   function Get_Option_Completions
     (Registry          : Cmd.Command_Registry;
      Target_Command_Id : Cmd.Command_Id;
      Prefix            : Aclida.UTF_8.UTF_8_String;
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single)
      return Completion_Result is
   begin
      return
        Get_Option_Completions
          (Registry          => Registry,
           Target_Command_Id => Target_Command_Id,
           Prefix            => Prefix,
           Already_Used      => Aclida.Containers.String_Vectors.Empty_Vector (0),
           Argument_Lookup   => Argument_Lookup,
           Default_Policy    => Default_Policy);
   end Get_Option_Completions;

   ---------------------------------------------------------------------------
   --  Get_Subcommand_Completions
   ---------------------------------------------------------------------------

   function Get_Subcommand_Completions
     (Registry : Cmd.Command_Registry; Target_Command_Id : Cmd.Command_Id; Prefix : Aclida.UTF_8.UTF_8_String)
      return Completion_Result
   is
      Result  : Completion_Result := Empty_Result;
      Cmd_Rec : constant Cmd.Command := Cmd.Get_Command (Registry, Target_Command_Id);
   begin
      for I in 1 .. Cmd.Subcommand_Count (Cmd_Rec) loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (Cmd_Rec, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            Name    : constant String := ((Cmd.Get_Name (Sub_Cmd)));
            --  REQ-TOPIC-008: declared topics carry the " (topic)" annotation
            --  in their descriptive text; filtering (prefix/deprecated/hidden)
            --  and ordering are untouched — identical treatment flows through
            --  Filter_By_Prefix and every shell backend.
            Desc    : constant String :=
              ((Cmd.Get_Description (Sub_Cmd))) & (if Cmd.Is_Topic_Mode (Sub_Cmd) then " (topic)" else "");
         begin
            --  Skip deprecated and hidden commands @relation(FUNC-SHELL-001)
            if not Cmd.Is_Deprecated (Sub_Cmd)
              and then not Cmd.Is_Hidden (Sub_Cmd)
              and then Starts_With ((Name), Prefix)
            then
               Append (Result, Name, Desc);
            end if;
         end;
      end loop;

      return Result;
   end Get_Subcommand_Completions;

   ---------------------------------------------------------------------------
   --  Filter_By_Prefix
   ---------------------------------------------------------------------------

   procedure Filter_By_Prefix (Result : in out Completion_Result; Prefix : Aclida.UTF_8.UTF_8_String) is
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
            if Starts_With ((Value_Of (Item)), Prefix) then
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

   --  The candidates of one argument (option value or positional): its
   --  completion provider, else its value hint, else its declared allowed
   --  values (FUNC-SHELL-006/007/019).
   function Argument_Candidates
     (Arg : Args.Nullable_Argument_Access; Prefix : Aclida.UTF_8.UTF_8_String) return Completion_Result is
   begin
      if Arg = null then
         return Empty_Result;
      end if;
      declare
         Provider : constant Completion_Provider_Access := Args.Get_Completion_Provider (Arg);
         Hint     : constant Value_Hint_Kind := Args.Get_Value_Hint (Arg);
         Values   : constant Aclida.Containers.String_Vectors.Vector := Args.Get_Completion_Values (Arg.all);
         Result   : Completion_Result := Empty_Result;
      begin
         if Provider /= null then
            --  Boundary U5c: the provider takes the UTF-8 word (Completion_Provider_Access).
            return Provider ((Prefix));
         elsif Hint /= No_Hint then
            return Apply_Value_Hint (Hint);
         end if;
         for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Values)) loop
            Append (Result, Aclida.Containers.String_Vectors.Element (Values, I));
         end loop;
         if Item_Count (Result) > 0 then
            Result.Directive := Directive_No_File_Completion or Directive_Keep_Order;
         end if;
         return Result;
      end;
   end Argument_Candidates;

   --  The candidates of an option value word Partial, delimiter-aware
   --  (FUNC-SHELL-020 step 4): Kept is Partial up to and including its last
   --  declared delimiter (code points), Rest the remainder; the candidates
   --  of Arg for Rest become Lead & Kept & value, filtered on Lead &
   --  Partial.  Without delimiters Kept is "" (FUNC-SHELL-019 unchanged).
   --  @relation(FUNC-SHELL-020)
   function Delimited_Candidates
     (Arg : Args.Nullable_Argument_Access; Lead : Aclida.UTF_8.UTF_8_String; Partial : Aclida.UTF_8.UTF_8_String)
      return Completion_Result
   is
      Wide       : constant Wide_Wide_String := Aclida.UTF_8.Case_Mapping.Decode_Run (Partial);
      Set        : constant Wide_Wide_String :=
        (if Arg = null then "" else Aclida.UTF_8.Case_Mapping.Decode_Run (Args.Get_Delimiters (Arg)));
      Last_Delim : Natural := 0;
   begin
      for K in Wide'Range loop
         for D of Set loop
            if Wide (K) = D then
               Last_Delim := K;
            end if;
         end loop;
      end loop;
      declare
         Kept   : constant Aclida.UTF_8.UTF_8_String :=
           (if Last_Delim = 0 then "" else Encode_Run (Wide (Wide'First .. Last_Delim)));
         Rest   : constant Aclida.UTF_8.UTF_8_String :=
           (if Last_Delim = 0 then Partial else Encode_Run (Wide (Last_Delim + 1 .. Wide'Last)));
         Source : constant Completion_Result := Argument_Candidates (Arg, Rest);
         Result : Completion_Result := Empty_Result;
      begin
         for I in 1 .. Item_Count (Source) loop
            declare
               Item : Completion_Item := Completion_Item_Vectors.Element (Source.Items, I);
            begin
               Item := Make_Item ((Lead & Kept) & Value_Of (Item), Description_Of (Item));
               Completion_Item_Vectors.Append (Result.Items, Item);
            end;
         end loop;
         Result.Directive := Source.Directive;
         Filter_By_Prefix (Result, Lead & Partial);
         return Result;
      end;
   end Delimited_Candidates;

   --  How the shell holds the cursor word (FUNC-SHELL-020 step 1): whole
   --  ("--tag=a,b": zsh, fish, PowerShell), the value after a split '='
   --  (bash: "--tag", "=", "a,b") or the '=' alone (bash: "--tag", "=").
   type Word_Shape is (Whole, After_Equals, Equals_Only);

   --  Generate_Completions on normalised words (Shape: how the shell holds
   --  the cursor word).
   function Generate_Normalised
     (Registry          : Cmd.Command_Registry;
      Root_Id           : Cmd.Command_Id;
      Words             : Word_Array;
      Cursor            : Positive;
      Argument_Lookup   : Argument_Lookup_Access;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy;
      Positional_Lookup : Positional_Lookup_Access;
      Shape             : Word_Shape) return Completion_Result
   is
      Consumed    : Natural;
      Resolved_Id : Cmd.Command_Id;
      Context     : Completion_Context;
      Result      : Completion_Result;
      Cursor_Word : constant Aclida.UTF_8.UTF_8_String := Text_Of (Words (Cursor));

      --  Words before cursor (for command resolution)
      --  Skip first word (binary name) and resolve from remaining
      subtype Pre_Cursor_Range is Positive range Words'First + 1 .. Positive'Max (Words'First, Cursor - 1);
      Pre_Words : constant Word_Array := Words (Pre_Cursor_Range);

      Cursor_Starts_Dash : constant Boolean := Length (Cursor_Word) >= 1 and then Element (Cursor_Word, 1) = '-';

      --  Collect the long names (without "--") of the options and flags
      --  already on the command line before the cursor, in their long or
      --  short form (FUNC-SHELL-014, FUNC-SHELL-019).  Option values and the
      --  words after "--" are skipped.  The rich argument metadata (when
      --  available) decides repeatability exactly.
      function Collect_Already_Used return Aclida.Containers.String_Vectors.Vector is
         package Par renames Aclida.CLI.Parsing.Parser;

         Used       : Args.Text_Lists.List := Args.Text_Lists.Empty_List;
         Skip_Value : Boolean := False;
         Value_Of   : Aclida.UTF_8_Storage.Stored_String;

         procedure Add (Name : Aclida.UTF_8.UTF_8_String) is
            Text : constant Aclida.UTF_8.UTF_8_String :=
              Aclida.CLI.Text_Seam.Message_Text ((Name), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
         begin
            if Length (Name) = 0 then
               return;
            end if;
            for K in 1 .. Natural (Args.Text_Lists.Length (Used)) loop
               if Args.Text_Lists.Element (Used, K) = Text then
                  return;
               end if;
            end loop;
            Args.Text_Lists.Append (Used, Text);
         end Add;
      begin
         for I in Pre_Cursor_Range loop
            declare
               Word     : constant Aclida.UTF_8.UTF_8_String := Text_Of (Words (I));
               Word_Len : constant Natural := Length (Word);
            begin
               if Skip_Value then
                  Skip_Value := False;
               elsif Word = "--" then
                  exit;
               elsif Is_Option_Word (Word) then
                  if Element (Word, 2) = '-' then
                     declare
                        Name_Last : Natural := Word_Len;
                     begin
                        for J in 3 .. Word_Len loop
                           if Element (Word, J) = '=' then
                              Name_Last := J - 1;
                              exit;
                           end if;
                        end loop;
                        Add (Slice (Word, 3, Name_Last));
                     end;
                  else
                     --  Short cluster, read code point by code point (full UTF-8
                     --  width): each code point up to the first value-taking
                     --  one names an option; a code point outside the
                     --  short-name domain names none.
                     declare
                        Text     : constant Aclida.UTF_8.UTF_8_String :=
                          Aclida.CLI.Text_Seam.Message_Text ((Word), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
                        Text_Len : constant Natural := Text'Length;
                        Offset   : Natural := 1;
                        Width    : Natural;
                     begin
                        while Offset < Text_Len loop
                           Width := Aclida.UTF_8.Sequence_Width_At (Text, Offset);
                           declare
                              Code  : constant Wide_Wide_Character :=
                                Wide_Wide_Character'Val
                                  (Aclida.UTF_8.Case_Mapping.Decode (Text, Text'First + Offset).Code_Point);
                              Name  : constant Aclida.CLI.Short_Names.Optional_Short_Name :=
                                (if Aclida.CLI.Short_Names.Is_Valid_Short_Name (Code)
                                 then Code
                                 else Aclida.CLI.Short_Names.No_Short);
                              Def   : Par.Option_Def;
                              Found : Boolean;
                           begin
                              Find_Chain_Option (Registry, Resolved_Id, "", Name, Def, Found);
                              exit when not Found;
                              Add ((Par.Long_Name (Def)));
                              exit when Def.Requires_Value;
                           end;
                           Offset := Offset + Width;
                        end loop;
                     end;
                  end if;
                  Classify_Option_Word (Registry, Resolved_Id, Word, Skip_Value, Value_Of);
               end if;
            end;
         end loop;

         return Args.Text_Lists.To_Vector (Used);
      end Collect_Already_Used;

      --  Option-name candidates of the resolved command, already-used
      --  non-repeatable ones excluded (FUNC-SHELL-014).
      function Option_Candidates return Completion_Result
      is (Get_Option_Completions
            (Registry          => Registry,
             Target_Command_Id => Context.Command_Id,
             Prefix            => Cursor_Word,
             Already_Used      => Collect_Already_Used,
             Argument_Lookup   => Argument_Lookup,
             Default_Policy    => Default_Policy));

      --  Candidates of the positional expected at the cursor.
      function Positional_Candidates return Completion_Result
      is (if Positional_Lookup = null
          then Empty_Result
          else Argument_Candidates (Positional_Lookup (Context.Command_Id, Context.Position_Index + 1), Cursor_Word));

      procedure Append_All (Target : in out Completion_Result; Source : Completion_Result) is
      begin
         for I in 1 .. Item_Count (Source) loop
            Completion_Item_Vectors.Append (Target.Items, Completion_Item_Vectors.Element (Source.Items, I));
         end loop;
      end Append_All;
   begin
      --  Step 1: Resolve the deepest matching command from pre-cursor words
      Resolved_Id := Resolve_Partial_Words (Registry, Root_Id, Pre_Words, Consumed);

      --  Step 2: Analyze what kind of completion the cursor expects
      Context := Analyze_Words (Registry, Resolved_Id, Words, Consumed, Cursor, Argument_Lookup);

      --  Step 3a: an attached value "--name=<partial>" of a value-taking
      --  option (required or optional) completes the value, spelled for
      --  the shell (FUNC-SHELL-020 steps 3 and 5).  Before the dash branch,
      --  which would offer option names.
      declare
         Word_Len : constant Natural := Length (Cursor_Word);
         Eq       : Natural := 0;
      begin
         if Word_Len > 2 and then Element (Cursor_Word, 1) = '-' and then Element (Cursor_Word, 2) = '-' then
            for J in 3 .. Word_Len loop
               if Element (Cursor_Word, J) = '=' then
                  Eq := J;
                  exit;
               end if;
            end loop;
         end if;
         if Eq > 3 then
            declare
               package Par renames Aclida.CLI.Parsing.Parser;
               Name  : constant Aclida.UTF_8.UTF_8_String := Slice (Cursor_Word, 3, Eq - 1);
               Def   : Par.Option_Def;
               Found : Boolean;
            begin
               Find_Chain_Option (Registry, Resolved_Id, Name, Aclida.CLI.Short_Names.No_Short, Def, Found);
               if Found and then Def.Requires_Value then
                  declare
                     Lead    : constant Aclida.UTF_8.UTF_8_String := Slice (Cursor_Word, 1, Eq);
                     Partial : constant Aclida.UTF_8.UTF_8_String :=
                       (if Eq < Word_Len then Slice (Cursor_Word, Eq + 1, Word_Len) else "");
                     Arg     : constant Args.Nullable_Argument_Access :=
                       (if Argument_Lookup = null then null else Argument_Lookup (Name));
                     Whole_R : constant Completion_Result := Delimited_Candidates (Arg, Lead, Partial);
                  begin
                     if Shape = Whole then
                        return Whole_R;
                     end if;
                     --  bash: re-spell each candidate for the word it
                     --  replaces (the value, or the '=')
                     Result := Empty_Result;
                     Result.Directive := Whole_R.Directive;
                     for I in 1 .. Item_Count (Whole_R) loop
                        declare
                           Item       : Completion_Item := Completion_Item_Vectors.Element (Whole_R.Items, I);
                           Item_Value : constant Aclida.UTF_8.UTF_8_String := (Value_Of (Item));
                           Tail       : constant Aclida.UTF_8.UTF_8_String :=
                             (if Length (Item_Value) > Eq then Slice (Item_Value, Eq + 1, Length (Item_Value)) else "");
                        begin
                           Item :=
                             Make_Item ((if Shape = Equals_Only then ("=") & Tail else Tail), Description_Of (Item));
                           Completion_Item_Vectors.Append (Result.Items, Item);
                        end;
                     end loop;
                     return Result;
                  end;
               end if;
            end;
         end if;
      end;

      --  Step 3: Generate candidates based on context
      --  When the word being completed already begins with '-' the user is
      --  typing an option/flag name, so always offer option-name completions
      --  regardless of the option-value state that a prior "--opt" would
      --  otherwise imply.
      if Cursor_Starts_Dash then
         Result := Option_Candidates;
      else
         case Context.State is
            when Expecting_Subcommand   =>
               --  Offer both subcommands and options
               Result := Get_Subcommand_Completions (Registry, Context.Command_Id, Cursor_Word);
               Append_All (Result, Option_Candidates);

            when Expecting_Option_Value =>
               --  Delimiter-aware (FUNC-SHELL-020 step 4)
               Result := Delimited_Candidates (Context.Current_Option, "", Cursor_Word);

            when Expecting_Positional   =>
               Result := Positional_Candidates;

            when Expecting_Any          =>
               --  A positional or an option: the positional's values first
               --  (their directive kept), then the option names.
               Result := Positional_Candidates;
               Append_All (Result, Option_Candidates);
         end case;
      end if;

      --  Step 4: Filter by prefix (already partially done in generators
      --  but this catches cross-context candidates)
      Filter_By_Prefix (Result, Cursor_Word);

      return Result;
   end Generate_Normalised;

   --  @relation(FUNC-SHELL-005) @relation(FUNC-SHELL-014) @relation(FUNC-SHELL-019) @relation(FUNC-SHELL-020)
   function Generate_Words
     (Registry          : Cmd.Command_Registry;
      Root_Id           : Cmd.Command_Id;
      Words             : Word_Array;
      Cursor            : Positive;
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single;
      Positional_Lookup : Positional_Lookup_Access := null) return Completion_Result
   is
      Equals : constant Aclida.UTF_8.UTF_8_String := ("=");

      --  A long option word without '=' ("--tag"): the left part of a
      --  bash-split attached value.
      function Is_Long_Word (W : Aclida.UTF_8.UTF_8_String) return Boolean is
      begin
         if Length (W) <= 2 or else Element (W, 1) /= '-' or else Element (W, 2) /= '-' then
            return False;
         end if;
         for J in 3 .. Length (W) loop
            if Element (W, J) = '=' then
               return False;
            end if;
         end loop;
         return True;
      end Is_Long_Word;

      Norm       : Word_Array (Words'First .. Words'Last);
      Last       : Natural := Words'First - 1;
      New_Cursor : Positive := Cursor;
      Shape      : Word_Shape := Whole;
      I          : Positive := Words'First;
   begin
      --  Step 0: word normalisation (FUNC-SHELL-020 step 1): bash splits
      --  "--tag=a,b" into "--tag", "=", "a,b" (COMP_WORDBREAKS); join
      --  [opt, "=", value] into "opt=value" and [opt, "="] at the cursor into
      --  "opt=", recording the shape of the cursor word.
      while I <= Words'Last loop
         if I < Cursor
           and then I + 1 <= Cursor
           and then I + 1 <= Words'Last
           and then Is_Long_Word (Text_Of (Words (I)))
           and then Text_Of (Words (I + 1)) = Equals
         then
            Last := Last + 1;
            if I + 1 = Cursor then
               Norm (Last) := Aclida.UTF_8_Storage.To_Stored (Text_Of (Words (I)) & Equals);
               New_Cursor := Last;
               Shape := Equals_Only;
               I := I + 2;
            elsif I + 2 <= Words'Last then
               Norm (Last) := Aclida.UTF_8_Storage.To_Stored (Text_Of (Words (I)) & Equals & Text_Of (Words (I + 2)));
               if I + 2 = Cursor then
                  New_Cursor := Last;
                  Shape := After_Equals;
               end if;
               I := I + 3;
            else
               Norm (Last) := Words (I);
               I := I + 1;
            end if;
         else
            Last := Last + 1;
            Norm (Last) := Words (I);
            if I = Cursor then
               New_Cursor := Last;
            end if;
            I := I + 1;
         end if;
      end loop;

      return
        Generate_Normalised
          (Registry,
           Root_Id,
           Norm (Words'First .. Last),
           New_Cursor,
           Argument_Lookup,
           Default_Policy,
           Positional_Lookup,
           Shape);
   end Generate_Words;

   --  @relation(FUNC-SHELL-005) @relation(FUNC-SHELL-014) @relation(FUNC-SHELL-019) @relation(FUNC-SHELL-020)
   function Generate_Completions
     (Registry          : Cmd.Command_Registry;
      Root_Id           : Cmd.Command_Id;
      Words             : Aclida.Containers.String_Vectors.Vector;
      Cursor            : Positive;
      Argument_Lookup   : Argument_Lookup_Access := null;
      Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single;
      Positional_Lookup : Positional_Lookup_Access := null) return Completion_Result is
   begin
      return
        Generate_Words
          (Registry, Root_Id, To_Words (Words), Cursor, Argument_Lookup, Default_Policy, Positional_Lookup);
   end Generate_Completions;

end Aclida.CLI.Completion.Engine;
