-------------------------------------------------------------------------------
--  Aclida.CLI.Context - Execution Context for Command Handlers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-CMD-004)
--    @relation(FUNC-CMD-005)
--    @relation(FUNC-CMD-009)
--    @relation(FUNC-VAL-008)
--    @relation(FUNC-VAL-009)

with Ada.Characters.Handling;
with String_Types; use String_Types;

package body Aclida.CLI.Context
  with SPARK_Mode
is

   use type Args.Argument_Access;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Case-insensitive string comparison
   function Equal_Case_Insensitive (Left, Right : String_Type) return Boolean is
      L_Len : constant Natural := Length (Left);
   begin
      if L_Len /= Length (Right) then
         return False;
      end if;

      for I in 1 .. L_Len loop
         if Ada.Characters.Handling.To_Lower (Element (Left, I))
           /= Ada.Characters.Handling.To_Lower (Element (Right, I))
         then
            return False;
         end if;
      end loop;

      return True;
   end Equal_Case_Insensitive;

   ---------------------------------------------------------------------------
   --  Context Creation
   ---------------------------------------------------------------------------

   function Create_Context return Execution_Context is
   begin
      return
        (Command_Id        => Cmd.No_Command,
         Command_Name      => Empty_String,
         Command_Path      => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
         Arguments         => Argument_Vectors.Empty_Vector (Max_Arguments),
         Options           => Opt.Extended_Option_Vectors.Empty_Vector (Opt.Max_Extended_Options),
         Unknown_Params    => AST.Unknown_Parameter_Vectors.Empty_Vector (AST.MAX_UNKNOWN_PARAMETERS),
         Typed_Args        => (Count => 0, Refs => [others => <>]),
         State             =>
           (Phase => Phase_Not_Started, Error_Msg => Empty_String, Exit_Code => 0, Should_Exit => False),
         Metadata          => Metadata_Vectors.Empty_Vector (Max_Metadata),
         Conflict_Strategy => Opt.Local_Priority);
   end Create_Context;

   function Create_Context (Command_Id : Cmd.Command_Id; Path : Cmd.Command_Path) return Execution_Context is
      Ctx : Execution_Context := Create_Context;
   begin
      Ctx.Command_Id := Cmd.Command_Id_Extended (Command_Id);
      Ctx.Command_Path := Path;
      return Ctx;
   end Create_Context;

   ---------------------------------------------------------------------------
   --  Command Path Access
   ---------------------------------------------------------------------------

   function Get_Path_Command_Id (Ctx : Execution_Context; Index : Positive) return Cmd.Command_Id is
   begin
      return Cmd.Path_Element (Ctx.Command_Path, Index);
   end Get_Path_Command_Id;

   ---------------------------------------------------------------------------
   --  Argument Access
   ---------------------------------------------------------------------------

   function Get_Value (Result : Argument_Result) return String is
   begin
      return To_Latin_1 (Result.Value);
   end Get_Value;

   function Get_Argument (Ctx : Execution_Context; Name : String_Type) return Argument_Result is
   begin
      for I in 1 .. Natural (Argument_Vectors.Length (Ctx.Arguments)) loop
         declare
            Arg : constant Argument_Entry := Argument_Vectors.Element (Ctx.Arguments, I);
         begin
            if Equal_Case_Insensitive (Arg.Name, Name) then
               return (Found => True, Value => Arg.Value);
            end if;
         end;
      end loop;

      return No_Argument;
   end Get_Argument;

   function Get_Argument (Ctx : Execution_Context; Index : Positive) return Argument_Result is
   begin
      --  Find argument at given position index
      for I in 1 .. Natural (Argument_Vectors.Length (Ctx.Arguments)) loop
         declare
            Arg : constant Argument_Entry := Argument_Vectors.Element (Ctx.Arguments, I);
         begin
            if Arg.Index = Index then
               return (Found => True, Value => Arg.Value);
            end if;
         end;
      end loop;

      return No_Argument;
   end Get_Argument;

   function Get_Argument_Or (Ctx : Execution_Context; Name : String_Type; Default : String_Type) return String is
      Result : constant Argument_Result := Get_Argument (Ctx, Name);
   begin
      if Result.Found then
         return To_Latin_1 (Result.Value);
      else
         return To_Latin_1 (Default);
      end if;
   end Get_Argument_Or;

   ---------------------------------------------------------------------------
   --  Option Access
   ---------------------------------------------------------------------------

   function Get_Value (Result : Option_Result) return String is
   begin
      return To_Latin_1 (Result.Value);
   end Get_Value;

   function Get_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result is
      Index : constant Natural := Opt.Find_By_Name (Ctx.Options, Name);
   begin
      if Index > 0 then
         declare
            Opt_Entry : constant Opt.Extended_Option := Opt.Extended_Option_Vectors.Element (Ctx.Options, Index);
         begin
            if Opt.Is_Flag (Opt_Entry) then
               --  For flags, return "true" or "false" as value
               if Opt.Get_Flag_Value (Opt_Entry) then
                  return (Found => True, Value => To_String_Type ("true"));
               else
                  return (Found => True, Value => To_String_Type ("false"));
               end if;
            else
               --  For options, return the value
               return (Found => True, Value => To_String_Type (Opt.Get_Value (Opt_Entry)));
            end if;
         end;
      end if;

      return No_Option;
   end Get_Option;

   function Get_Option_Or (Ctx : Execution_Context; Name : String_Type; Default : String_Type) return String is
      Result : constant Option_Result := Get_Option (Ctx, Name);
   begin
      if Result.Found then
         return To_Latin_1 (Result.Value);
      else
         return To_Latin_1 (Default);
      end if;
   end Get_Option_Or;

   function Get_Option_Values (Ctx : Execution_Context; Name : String_Type) return Opt.Value_Vector is
      Index  : constant Natural := Opt.Find_By_Name (Ctx.Options, Name);
      Result : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      if Index > 0 then
         declare
            Opt_Entry : constant Opt.Extended_Option := Opt.Extended_Option_Vectors.Element (Ctx.Options, Index);
         begin
            --  Copy all values
            for I in 1 .. Opt.Value_Count (Opt_Entry) loop
               Opt.Value_Vectors.Append (Result, Opt.Value_Vectors.Element (Opt_Entry.Values, I));
            end loop;
         end;
      end if;

      return Result;
   end Get_Option_Values;

   ---------------------------------------------------------------------------
   --  Level-Aware Option Access (FUNC-PARSE-005) @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Helper: convert an Extended_Option to Option_Result
   function To_Option_Result (Opt_Entry : Opt.Extended_Option) return Option_Result is
   begin
      if Opt.Is_Flag (Opt_Entry) then
         if Opt.Get_Flag_Value (Opt_Entry) then
            return (Found => True, Value => To_String_Type ("true"));
         else
            return (Found => True, Value => To_String_Type ("false"));
         end if;
      else
         return (Found => True, Value => To_String_Type (Opt.Get_Value (Opt_Entry)));
      end if;
   end To_Option_Result;

   --  Helper: find an option matching Name with a specific Origin_Command_Id.
   --  Returns the Option_Result if found, No_Option otherwise.
   --  @relation(FUNC-PARSE-005)
   function Find_Option_At_Level
     (Ctx : Execution_Context; Name : String_Type; Level_Id : Cmd.Command_Id_Extended) return Option_Result is
   begin
      for I in 1 .. Natural (Opt.Extended_Option_Vectors.Length (Ctx.Options)) loop
         declare
            Opt_Entry : constant Opt.Extended_Option := Opt.Extended_Option_Vectors.Element (Ctx.Options, I);
         begin
            if Opt.Matches_Any (Opt_Entry, Name) and then Opt_Entry.Origin_Command_Id = Level_Id then
               return To_Option_Result (Opt_Entry);
            end if;
         end;
      end loop;

      return No_Option;
   end Find_Option_At_Level;

   --  Strategy-aware option resolution.
   --  Searches the command hierarchy according to the given strategy.
   --  @relation(FUNC-PARSE-005)
   function Get_Option
     (Ctx : Execution_Context; Name : String_Type; Strategy : Opt.Conflict_Strategy) return Option_Result
   is
      Depth : constant Natural := Get_Path_Depth (Ctx);
   begin
      case Strategy is
         when Opt.Local_Priority  =>
            --  Walk from leaf (deepest) toward root, return first match
            for Idx in reverse 1 .. Depth loop
               declare
                  Level_Id : constant Cmd.Command_Id := Cmd.Path_Element (Ctx.Command_Path, Idx);
                  Result   : constant Option_Result :=
                    Find_Option_At_Level (Ctx, Name, Cmd.Command_Id_Extended (Level_Id));
               begin
                  if Result.Found then
                     return Result;
                  end if;
               end;
            end loop;

            --  Fallback: try untagged options (Origin = No_Command) for backward compat
            return Find_Option_At_Level (Ctx, Name, Cmd.No_Command);

         when Opt.Global_Priority =>
            --  Walk from root toward leaf, return first match
            for Idx in 1 .. Depth loop
               declare
                  Level_Id : constant Cmd.Command_Id := Cmd.Path_Element (Ctx.Command_Path, Idx);
                  Result   : constant Option_Result :=
                    Find_Option_At_Level (Ctx, Name, Cmd.Command_Id_Extended (Level_Id));
               begin
                  if Result.Found then
                     return Result;
                  end if;
               end;
            end loop;

            --  Fallback: try untagged options for backward compat
            return Find_Option_At_Level (Ctx, Name, Cmd.No_Command);

         when Opt.Strict_Error    =>
            --  Find all matches across levels; if exactly one, return it.
            --  If more than one with different origins, return No_Option.
            declare
               Found_Result : Option_Result := No_Option;
               Found_Origin : Cmd.Command_Id_Extended := Cmd.No_Command;
               Conflict     : Boolean := False;
            begin
               for I in 1 .. Natural (Opt.Extended_Option_Vectors.Length (Ctx.Options)) loop
                  declare
                     Opt_Entry : constant Opt.Extended_Option := Opt.Extended_Option_Vectors.Element (Ctx.Options, I);
                  begin
                     if Opt.Matches_Any (Opt_Entry, Name) then
                        if not Found_Result.Found then
                           Found_Result := To_Option_Result (Opt_Entry);
                           Found_Origin := Opt_Entry.Origin_Command_Id;
                        elsif Opt_Entry.Origin_Command_Id /= Found_Origin then
                           Conflict := True;
                        end if;
                     end if;
                  end;
               end loop;

               if Conflict then
                  return No_Option;
               end if;

               return Found_Result;
            end;

         when Opt.Merge_Values    =>
            --  For primary accessor, return leaf value (same as Local_Priority).
            --  Use Get_Option_Chain for the full merged list.
            for Idx in reverse 1 .. Depth loop
               declare
                  Level_Id : constant Cmd.Command_Id := Cmd.Path_Element (Ctx.Command_Path, Idx);
                  Result   : constant Option_Result :=
                    Find_Option_At_Level (Ctx, Name, Cmd.Command_Id_Extended (Level_Id));
               begin
                  if Result.Found then
                     return Result;
                  end if;
               end;
            end loop;

            --  Fallback: try untagged options for backward compat
            return Find_Option_At_Level (Ctx, Name, Cmd.No_Command);
      end case;
   end Get_Option;

   --  Get option from the local (leaf) command only.
   --  @relation(FUNC-PARSE-005)
   function Get_Local_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result is
   begin
      --  Search for option whose origin matches the leaf command (Ctx.Command_Id)
      return Find_Option_At_Level (Ctx, Name, Ctx.Command_Id);
   end Get_Local_Option;

   function Get_Parent_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result is
   begin
      --  Stub: need at least 2 levels for a parent to exist
      if Get_Path_Depth (Ctx) < 2 then
         return No_Option;
      end if;

      declare
         Parent_Id : constant Cmd.Command_Id := Cmd.Path_Element (Ctx.Command_Path, Get_Path_Depth (Ctx) - 1);
      begin
         for I in 1 .. Natural (Opt.Extended_Option_Vectors.Length (Ctx.Options)) loop
            declare
               Opt_Entry : constant Opt.Extended_Option := Opt.Extended_Option_Vectors.Element (Ctx.Options, I);
            begin
               if Opt.Matches_Any (Opt_Entry, Name)
                 and then Opt_Entry.Origin_Command_Id = Cmd.Command_Id_Extended (Parent_Id)
               then
                  return To_Option_Result (Opt_Entry);
               end if;
            end;
         end loop;
      end;

      return No_Option;
   end Get_Parent_Option;

   --  Get option from the root command only.
   --  @relation(FUNC-PARSE-005)
   function Get_Root_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result is
   begin
      if Get_Path_Depth (Ctx) < 1 then
         return No_Option;
      end if;

      declare
         Root_Id : constant Cmd.Command_Id := Cmd.Path_Element (Ctx.Command_Path, 1);
      begin
         return Find_Option_At_Level (Ctx, Name, Cmd.Command_Id_Extended (Root_Id));
      end;
   end Get_Root_Option;

   function Get_Option_Chain (Ctx : Execution_Context; Name : String_Type) return Opt.Value_Vector is
      Result : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      --  Stub: collect all values for matching options, ordered root to leaf
      --  Walk the command path from root (index 1) to leaf
      for Path_Idx in 1 .. Get_Path_Depth (Ctx) loop
         declare
            Path_Cmd_Id : constant Cmd.Command_Id := Cmd.Path_Element (Ctx.Command_Path, Path_Idx);
         begin
            for I in 1 .. Natural (Opt.Extended_Option_Vectors.Length (Ctx.Options)) loop
               declare
                  Opt_Entry : constant Opt.Extended_Option := Opt.Extended_Option_Vectors.Element (Ctx.Options, I);
               begin
                  if Opt.Matches_Any (Opt_Entry, Name)
                    and then Opt_Entry.Origin_Command_Id = Cmd.Command_Id_Extended (Path_Cmd_Id)
                  then
                     for V in 1 .. Opt.Value_Count (Opt_Entry) loop
                        if Natural (Opt.Value_Vectors.Length (Result)) < Opt.Max_Stored_Values then
                           Opt.Value_Vectors.Append (Result, Opt.Value_Vectors.Element (Opt_Entry.Values, V));
                        end if;
                     end loop;
                  end if;
               end;
            end loop;
         end;
      end loop;

      return Result;
   end Get_Option_Chain;

   ---------------------------------------------------------------------------
   --  Flag Access
   ---------------------------------------------------------------------------

   function Get_Flag (Ctx : Execution_Context; Name : String_Type) return Boolean is
      Index : constant Natural := Opt.Find_By_Name (Ctx.Options, Name);
   begin
      if Index > 0 then
         declare
            Opt_Entry : constant Opt.Extended_Option := Opt.Extended_Option_Vectors.Element (Ctx.Options, Index);
         begin
            if Opt.Is_Flag (Opt_Entry) then
               return Opt.Get_Flag_Value (Opt_Entry);
            end if;
         end;
      end if;

      return False;
   end Get_Flag;

   ---------------------------------------------------------------------------
   --  Typed Argument Access
   ---------------------------------------------------------------------------

   function Get_Argument_Ref (Ctx : Execution_Context; Name : String_Type) return Args.Argument_Access
   with SPARK_Mode => Off
   is
   begin
      for I in 1 .. Ctx.Typed_Args.Count loop
         if Equal_Case_Insensitive (Ctx.Typed_Args.Refs (I).Name, Name) then
            return Ctx.Typed_Args.Refs (I).Ref;
         end if;
      end loop;

      return null;
   end Get_Argument_Ref;

   function Has_Typed_Arg (Ctx : Execution_Context; Name : String_Type) return Boolean with SPARK_Mode => Off is
   begin
      for I in 1 .. Ctx.Typed_Args.Count loop
         if Equal_Case_Insensitive (Ctx.Typed_Args.Refs (I).Name, Name) then
            return True;
         end if;
      end loop;

      return False;
   end Has_Typed_Arg;

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   function Get_Metadata (Ctx : Execution_Context; Key : String_Type) return String is
   begin
      for I in 1 .. Natural (Metadata_Vectors.Length (Ctx.Metadata)) loop
         declare
            Entry_Val : constant Metadata_Entry := Metadata_Vectors.Element (Ctx.Metadata, I);
         begin
            if Equal_Case_Insensitive (Entry_Val.Key, Key) then
               return To_Latin_1 (Entry_Val.Value);
            end if;
         end;
      end loop;

      return "";
   end Get_Metadata;

   function Has_Metadata (Ctx : Execution_Context; Key : String_Type) return Boolean is
   begin
      for I in 1 .. Natural (Metadata_Vectors.Length (Ctx.Metadata)) loop
         declare
            Entry_Val : constant Metadata_Entry := Metadata_Vectors.Element (Ctx.Metadata, I);
         begin
            if Equal_Case_Insensitive (Entry_Val.Key, Key) then
               return True;
            end if;
         end;
      end loop;

      return False;
   end Has_Metadata;

   ---------------------------------------------------------------------------
   --  Context Modification
   ---------------------------------------------------------------------------

   procedure Add_Argument (Ctx : in out Execution_Context; Name : String_Type; Value : String_Type; Index : Positive) is
      Entry_Val : constant Argument_Entry := (Name => Name, Value => Value, Index => Index);
   begin
      Argument_Vectors.Append (Ctx.Arguments, Entry_Val);
   end Add_Argument;

   procedure Add_Option (Ctx : in out Execution_Context; Opt : Aclida.CLI.Command.Options.Extended_Option) is
   begin
      Aclida.CLI.Command.Options.Extended_Option_Vectors.Append (Ctx.Options, Opt);
   end Add_Option;

   procedure Add_Typed_Arg_Ref (Ctx : in out Execution_Context; Name : String_Type; Ref : Args.Argument_Access)
   with SPARK_Mode => Off
   is
   begin
      if Ctx.Typed_Args.Count < Max_Typed_Args and then Ref /= null then
         Ctx.Typed_Args.Count := Ctx.Typed_Args.Count + 1;
         Ctx.Typed_Args.Refs (Ctx.Typed_Args.Count) := (Name => Name, Ref => Ref);
      end if;
   end Add_Typed_Arg_Ref;

   procedure Set_Metadata (Ctx : in out Execution_Context; Key : String_Type; Value : String_Type) is
   begin
      --  Check if key already exists
      for I in 1 .. Natural (Metadata_Vectors.Length (Ctx.Metadata)) loop
         declare
            Entry_Val : Metadata_Entry := Metadata_Vectors.Element (Ctx.Metadata, I);
         begin
            if Equal_Case_Insensitive (Entry_Val.Key, Key) then
               Entry_Val.Value := Value;
               Metadata_Vectors.Replace_Element (Ctx.Metadata, I, Entry_Val);
               return;
            end if;
         end;
      end loop;

      --  Add new entry if key doesn't exist
      if Natural (Metadata_Vectors.Length (Ctx.Metadata)) < Max_Metadata then
         Metadata_Vectors.Append (Ctx.Metadata, (Key => Key, Value => Value));
      end if;
   end Set_Metadata;

   procedure Set_Phase (Ctx : in out Execution_Context; Phase : Execution_Phase) is
   begin
      Ctx.State.Phase := Phase;
   end Set_Phase;

   procedure Set_Error (Ctx : in out Execution_Context; Message : String_Type) is
   begin
      Ctx.State.Phase := Phase_Error;
      Ctx.State.Error_Msg := Message;
      Ctx.State.Should_Exit := True;
      if Ctx.State.Exit_Code = 0 then
         Ctx.State.Exit_Code := 1;  --  Default error exit code

      end if;
   end Set_Error;

   procedure Request_Exit (Ctx : in out Execution_Context; Exit_Code : Integer := 0) is
   begin
      Ctx.State.Should_Exit := True;
      Ctx.State.Exit_Code := Exit_Code;
   end Request_Exit;

   procedure Set_Exit_Code (Ctx : in out Execution_Context; Exit_Code : Integer) is
   begin
      Ctx.State.Exit_Code := Exit_Code;
   end Set_Exit_Code;

   procedure Set_Command_Name (Ctx : in out Execution_Context; Name : String_Type) is
   begin
      Ctx.Command_Name := Name;
   end Set_Command_Name;

   procedure Clear_Error (Ctx : in out Execution_Context) is
   begin
      if Ctx.State.Phase = Phase_Error then
         Ctx.State.Phase := Phase_Not_Started;
      end if;
      Ctx.State.Error_Msg := Empty_String;
      Ctx.State.Should_Exit := False;
      Ctx.State.Exit_Code := 0;
   end Clear_Error;

   ---------------------------------------------------------------------------
   --  Unknown Parameter Access (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   function Get_Unknown_Parameter (Ctx : Execution_Context; Index : Positive) return AST.Unknown_Parameter is
   begin
      return AST.Unknown_Parameter_Vectors.Element (Ctx.Unknown_Params, Index);
   end Get_Unknown_Parameter;

   procedure Add_Unknown_Parameter (Ctx : in out Execution_Context; Param : AST.Unknown_Parameter) is
   begin
      AST.Unknown_Parameter_Vectors.Append (Ctx.Unknown_Params, Param);
   end Add_Unknown_Parameter;

end Aclida.CLI.Context;
