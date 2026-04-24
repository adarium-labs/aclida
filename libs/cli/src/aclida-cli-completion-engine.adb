-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Engine - Shell-Agnostic Completion Engine (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-SHELL-004)
--    @relation(FUNC-SHELL-005)
--    @relation(FUNC-SHELL-006)
--    @relation(FUNC-SHELL-007)

with Aclida.CLI.Parsing.Parser;

package body Aclida.CLI.Completion.Engine is

   package Cmd renames Aclida.CLI.Command;
   package Args renames Aclida.CLI.Arguments;
   use type Args.Argument_Access;

   use type Cmd.Command_Id_Extended;

   --  Check if a String_Type starts with a given prefix
   function Starts_With (S : String_Type; Prefix : String_Type) return Boolean is
      S_Str : constant String := To_Latin_1 (S);
      P_Str : constant String := To_Latin_1 (Prefix);
   begin
      if P_Str'Length = 0 then
         return True;
      end if;
      if S_Str'Length < P_Str'Length then
         return False;
      end if;
      return S_Str (S_Str'First .. S_Str'First + P_Str'Length - 1) = P_Str;
   end Starts_With;

   --  Check if a String starts with a given prefix (String variant)
   function Starts_With_Str (S : String; Prefix : String) return Boolean is
   begin
      if Prefix'Length = 0 then
         return True;
      end if;
      if S'Length < Prefix'Length then
         return False;
      end if;
      return S (S'First .. S'First + Prefix'Length - 1) = Prefix;
   end Starts_With_Str;

   ---------------------------------------------------------------------------
   --  Resolve_Partial_Command
   ---------------------------------------------------------------------------

   function Resolve_Partial_Command
     (Registry : Cmd.Command_Registry;
      Root_Id  : Cmd.Command_Id;
      Words    : Args.String_Type_Array;
      Consumed : out Natural) return Cmd.Command_Id
   is
      Current_Id : Cmd.Command_Id := Root_Id;
   begin
      Consumed := 0;

      for I in Words'Range loop
         declare
            Word     : constant String_Type := Words (I);
            Found_Id : constant Cmd.Command_Id_Extended :=
              Cmd.Find_Subcommand (Registry, Current_Id, Word);
         begin
            if Found_Id = Cmd.No_Command then
               --  Word doesn't match any subcommand; stop here
               return Current_Id;
            end if;

            Current_Id := Found_Id;
            Consumed := Consumed + 1;
         end;
      end loop;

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

      function Find_Option_Requires_Value (Long_Name : String) return Boolean is
      begin
         for I in 1 .. Par.Option_Length (Cmd_Rec.Options) loop
            declare
               Opt : constant Par.Option_Def :=
                 Par.Option_Vectors.Element (Cmd_Rec.Options, I);
            begin
               if To_Latin_1 (Opt.Long_Name) = Long_Name then
                  return Opt.Requires_Value;
               end if;
            end;
         end loop;

         return False;
       end Find_Option_Requires_Value;

      function Find_Short_Option_Requires_Value (Short : Character) return Boolean is
      begin
         for I in 1 .. Par.Option_Length (Cmd_Rec.Options) loop
            declare
               Opt : constant Par.Option_Def :=
                 Par.Option_Vectors.Element (Cmd_Rec.Options, I);
            begin
               if Opt.Short_Name = Short then
                  return Opt.Requires_Value;
               end if;
            end;
         end loop;

         return False;
      end Find_Short_Option_Requires_Value;

      function Find_Short_Option_Long_Name (Short : Character) return String_Type is
      begin
         for I in 1 .. Par.Option_Length (Cmd_Rec.Options) loop
            declare
               Opt : constant Par.Option_Def :=
                 Par.Option_Vectors.Element (Cmd_Rec.Options, I);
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
               Word      : constant String := To_Latin_1 (Words (I));
               Equal_Pos : Natural := 0;
            begin
               if Last_Requires_Value then
                  Last_Requires_Value := False;
                  Last_Long_Name := Empty_String;
                elsif Word = "--" then
                  Options_Terminated := True;
               elsif not Options_Terminated
                 and then Word'Length >= 2
                 and then Starts_With_Str (Word, "--")
               then
                  for J in Word'Range loop
                     if Word (J) = '=' then
                        Equal_Pos := J;
                        exit;
                     end if;
                  end loop;

                  if Equal_Pos /= 0 then
                     Last_Requires_Value := False;
                     Last_Long_Name := Empty_String;
                  elsif Word'Length > 2 then
                     Last_Requires_Value := Find_Option_Requires_Value (Word (3 .. Word'Last));
                     if Last_Requires_Value then
                        Last_Long_Name := To_String_Type (Word (3 .. Word'Last));
                     else
                        Last_Long_Name := Empty_String;
                     end if;
                  end if;
               elsif not Options_Terminated
                 and then Word'Length > 1
                 and then Word (Word'First) = '-'
               then
                  Last_Requires_Value := Find_Short_Option_Requires_Value (Word (Word'Last));
                  if Last_Requires_Value then
                     Last_Long_Name := Find_Short_Option_Long_Name (Word (Word'Last));
                  else
                     Last_Long_Name := Empty_String;
                  end if;
               else
                  Position_Count := Position_Count + 1;
               end if;
            end;
         end loop;
      end if;

      if Last_Requires_Value then
         declare
            Resolved_Arg : Args.Argument_Access := null;
         begin
            if Argument_Lookup /= null and then Length (Last_Long_Name) > 0 then
               Resolved_Arg := Argument_Lookup (Last_Long_Name);
            end if;
            return (State          => Expecting_Option_Value,
                    Command_Id     => Resolved_Id,
                    Current_Option => Resolved_Arg,
                    Position_Index => Position_Count);
         end;
      elsif Options_Terminated then
         return (State          => Expecting_Positional,
                 Command_Id     => Resolved_Id,
                 Current_Option => null,
                 Position_Index => Position_Count);
      elsif Cmd.Has_Subcommands (Cmd_Rec) and then Position_Count = 0 then
         return (State          => Expecting_Subcommand,
                 Command_Id     => Resolved_Id,
                 Current_Option => null,
                 Position_Index => 0);
      else
         return (State          => Expecting_Any,
                 Command_Id     => Resolved_Id,
                 Current_Option => null,
                 Position_Index => Position_Count);
      end if;
   end Analyze_Context;

   ---------------------------------------------------------------------------
   --  Get_Option_Completions
   ---------------------------------------------------------------------------

   function Get_Option_Completions
      (Registry          : Cmd.Command_Registry;
       Target_Command_Id : Cmd.Command_Id;
       Prefix            : String_Type;
       Argument_Lookup   : Argument_Lookup_Access := null) return Completion_Result
   is
      Result     : Completion_Result := Empty_Result;
      Current_Id : Cmd.Command_Id_Extended := Target_Command_Id;
      Prefix_Str : constant String := To_Latin_1 (Prefix);
      Seen_Longs : Args.String_Type_Vectors.Vector;
      Seen_Shorts : Args.String_Type_Vectors.Vector;

      function Contains_String
        (Items : Args.String_Type_Vectors.Vector;
         Item  : String_Type) return Boolean
      is
      begin
         for I in 1 .. Natural (Args.String_Type_Vectors.Length (Items)) loop
            if Args.String_Type_Vectors.Element (Items, I) = Item then
               return True;
            end if;
         end loop;

         return False;
      end Contains_String;

      function Contains_Result_Value (Value : String) return Boolean is
      begin
         for I in 1 .. Item_Count (Result) loop
            if To_Latin_1 (Completion_Item_Vectors.Element (Result.Items, I).Value) = Value then
               return True;
            end if;
         end loop;

         return False;
      end Contains_Result_Value;

      function Is_Filtered_Out (Long_Name : String_Type) return Boolean is
         Arg : Args.Argument_Access := null;
      begin
         if Argument_Lookup = null then
            return False;
         end if;

         Arg := Argument_Lookup (Long_Name);

         return Arg /= null
           and then (Args.Is_Hidden (Arg) or else Args.Is_Deprecated (Arg));
      end Is_Filtered_Out;

      procedure Append_If_New (Value : String; Description : String) is
      begin
         if not Contains_Result_Value (Value) and then Starts_With_Str (Value, Prefix_Str) then
            Append (Result, To_String_Type (Value), To_String_Type (Description));
         end if;
      end Append_If_New;

      procedure Append_Command_Options (Command_Id : Cmd.Command_Id) is
         Cmd_Rec : constant Cmd.Command := Cmd.Get_Command (Registry, Command_Id);
      begin
         for I in 1 .. Aclida.CLI.Parsing.Parser.Option_Length (Cmd_Rec.Options) loop
            declare
               Opt : constant Aclida.CLI.Parsing.Parser.Option_Def :=
                 Aclida.CLI.Parsing.Parser.Option_Vectors.Element (Cmd_Rec.Options, I);
               Long         : constant String := To_Latin_1 (Opt.Long_Name);
               Short        : constant Character := Opt.Short_Name;
               Desc         : constant String := To_Latin_1 (Opt.Description);
               Short_String : constant String_Type :=
                 (if Short = Character'Val (0) then Empty_String else To_String_Type ((1 => Short)));
               Long_Seen    : constant Boolean :=
                 Long'Length > 0 and then Contains_String (Seen_Longs, Opt.Long_Name);
               Short_Seen   : constant Boolean :=
                 Short /= Character'Val (0) and then Contains_String (Seen_Shorts, Short_String);
            begin
               if Long_Seen or else Short_Seen then
                  null;
               elsif Long'Length > 0 and then Is_Filtered_Out (Opt.Long_Name) then
                  if Long'Length > 0 then
                     Args.String_Type_Vectors.Append (Seen_Longs, Opt.Long_Name);
                  end if;
                  if Short /= Character'Val (0) then
                     Args.String_Type_Vectors.Append (Seen_Shorts, Short_String);
                  end if;
               else
                  if Long'Length > 0 then
                     Append_If_New ("--" & Long, Desc);
                     Args.String_Type_Vectors.Append (Seen_Longs, Opt.Long_Name);
                  end if;

                  if Short /= Character'Val (0) then
                     Append_If_New ("-" & Short, Desc);
                     Args.String_Type_Vectors.Append (Seen_Shorts, Short_String);
                  end if;
               end if;
            end;
         end loop;
      end Append_Command_Options;
    begin
      while Current_Id /= Cmd.No_Command loop
         Append_Command_Options (Cmd.Command_Id (Current_Id));
         Current_Id := Cmd.Get_Parent_Command (Registry, Cmd.Command_Id (Current_Id));
      end loop;

      --  Built-in --help is always available
      Append_If_New ("--help", "Display help for this command");

      if Cmd.Get_Parent_Command (Registry, Target_Command_Id) = Cmd.No_Command then
         Append_If_New ("--version", "Display version information");
      end if;

      return Result;
   end Get_Option_Completions;

   ---------------------------------------------------------------------------
   --  Get_Subcommand_Completions
   ---------------------------------------------------------------------------

   function Get_Subcommand_Completions
     (Registry          : Cmd.Command_Registry;
      Target_Command_Id : Cmd.Command_Id;
      Prefix            : String_Type) return Completion_Result
   is
      Result  : Completion_Result := Empty_Result;
      Cmd_Rec : constant Cmd.Command :=
        Cmd.Get_Command (Registry, Target_Command_Id);
      Prefix_Str : constant String := To_Latin_1 (Prefix);
   begin
      for I in 1 .. Cmd.Subcommand_Count (Cmd_Rec) loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (Cmd_Rec, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            Name    : constant String := Cmd.Get_Name (Sub_Cmd);
            Desc    : constant String := Cmd.Get_Description (Sub_Cmd);
         begin
            --  Skip deprecated and hidden commands @relation(FUNC-SHELL-001)
            if not Cmd.Is_Deprecated (Sub_Cmd)
              and then not Cmd.Is_Hidden (Sub_Cmd)
              and then Starts_With_Str (Name, Prefix_Str)
            then
               Append (Result,
                       To_String_Type (Name),
                       To_String_Type (Desc));
            end if;
         end;
      end loop;

      return Result;
   end Get_Subcommand_Completions;

   ---------------------------------------------------------------------------
   --  Filter_By_Prefix
   ---------------------------------------------------------------------------

   procedure Filter_By_Prefix
     (Result : in out Completion_Result;
      Prefix : String_Type)
   is
      Filtered : Completion_Result := Empty_Result;
      Filtered_Directive : constant Completion_Directive := Result.Directive;
   begin
      if Length (Prefix) = 0 then
         return;  --  Empty prefix matches everything
      end if;

      for I in 1 .. Item_Count (Result) loop
         declare
            Item : constant Completion_Item :=
              Completion_Item_Vectors.Element (Result.Items, I);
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
      Argument_Lookup : Argument_Lookup_Access := null) return Completion_Result
   is
      Consumed    : Natural;
      Resolved_Id : Cmd.Command_Id;
      Context     : Completion_Context;
      Result      : Completion_Result;
      Cursor_Word : constant String_Type := Words (Cursor);

      --  Words before cursor (for command resolution)
      --  Skip first word (binary name) and resolve from remaining
      subtype Pre_Cursor_Range is Positive range
        Words'First + 1 .. Positive'Max (Words'First, Cursor - 1);
      Pre_Words : constant Args.String_Type_Array := Words (Pre_Cursor_Range);
   begin
      --  Step 1: Resolve the deepest matching command from pre-cursor words
      Resolved_Id := Resolve_Partial_Command
        (Registry, Root_Id, Pre_Words, Consumed);

      --  Step 2: Analyze what kind of completion the cursor expects
      Context := Analyze_Context
        (Registry, Resolved_Id, Words, Consumed, Cursor, Argument_Lookup);

      --  Step 3: Generate candidates based on context
      case Context.State is
         when Expecting_Subcommand =>
            --  Offer both subcommands and options
            Result := Get_Subcommand_Completions
              (Registry, Context.Command_Id, Cursor_Word);
            declare
               Opt_Result : constant Completion_Result :=
                  Get_Option_Completions
                    (Registry, Context.Command_Id, Cursor_Word, Argument_Lookup);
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
                  Hint : constant Value_Hint_Kind :=
                    Args.Get_Value_Hint (Context.Current_Option);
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

         when Expecting_Positional =>
            --  Positional argument — try value hint or provider if available
            Result := Empty_Result;

         when Expecting_Any =>
             --  Could be option or positional; offer options
             Result := Get_Option_Completions
               (Registry, Context.Command_Id, Cursor_Word, Argument_Lookup);
      end case;

      --  Step 4: Filter by prefix (already partially done in generators
      --  but this catches cross-context candidates)
      Filter_By_Prefix (Result, Cursor_Word);

      return Result;
   end Generate_Completions;

end Aclida.CLI.Completion.Engine;
