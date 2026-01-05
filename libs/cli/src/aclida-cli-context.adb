-------------------------------------------------------------------------------
--  Aclida.CLI.Context - Execution Context for Command Handlers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Handling;

package body Aclida.CLI.Context with SPARK_Mode is

   use type Ops.Unbounded_String;
   use type Args.Argument_Access;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Case-insensitive string comparison
   function Equal_Case_Insensitive (Left, Right : String) return Boolean is
   begin
      if Left'Length /= Right'Length then
         return False;
      end if;

      for I in Left'Range loop
         if Ada.Characters.Handling.To_Lower (Left (I)) /=
            Ada.Characters.Handling.To_Lower
              (Right (Right'First + (I - Left'First)))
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
        (Command_Id   => Cmd.No_Command,
         Command_Name => Ops.Null_Unbounded_String,
         Command_Path => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
         Arguments    => Argument_Vectors.Empty_Vector (Max_Arguments),
         Options      => Opt.Extended_Option_Vectors.Empty_Vector
                           (Opt.Max_Extended_Options),
         Typed_Args   => (Count => 0, Refs => [others => <>]),
         State        => (Phase       => Phase_Not_Started,
                          Error_Msg   => Ops.Null_Unbounded_String,
                          Exit_Code   => 0,
                          Should_Exit => False),
         Metadata     => Metadata_Vectors.Empty_Vector (Max_Metadata));
   end Create_Context;

   function Create_Context
     (Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path) return Execution_Context
   is
      Ctx : Execution_Context := Create_Context;
   begin
      Ctx.Command_Id := Cmd.Command_Id_Extended (Command_Id);
      Ctx.Command_Path := Path;
      return Ctx;
   end Create_Context;

   ---------------------------------------------------------------------------
   --  Command Path Access
   ---------------------------------------------------------------------------

   function Get_Path_Command_Id
     (Ctx   : Execution_Context;
      Index : Positive) return Cmd.Command_Id
   is
   begin
      return Cmd.Path_Element (Ctx.Command_Path, Index);
   end Get_Path_Command_Id;

   ---------------------------------------------------------------------------
   --  Argument Access
   ---------------------------------------------------------------------------

   function Get_Value (Result : Argument_Result) return String is
   begin
      return Ops.To_String (Result.Value);
   end Get_Value;

   function Get_Argument
     (Ctx  : Execution_Context;
      Name : String) return Argument_Result
   is
   begin
      for I in 1 .. Natural (Argument_Vectors.Length (Ctx.Arguments)) loop
         declare
            Arg : constant Argument_Entry :=
              Argument_Vectors.Element (Ctx.Arguments, I);
         begin
            if Equal_Case_Insensitive (Ops.To_String (Arg.Name), Name) then
               return (Found => True, Value => Arg.Value);
            end if;
         end;
      end loop;

      return No_Argument;
   end Get_Argument;

   function Get_Argument
     (Ctx   : Execution_Context;
      Index : Positive) return Argument_Result
   is
   begin
      --  Find argument at given position index
      for I in 1 .. Natural (Argument_Vectors.Length (Ctx.Arguments)) loop
         declare
            Arg : constant Argument_Entry :=
              Argument_Vectors.Element (Ctx.Arguments, I);
         begin
            if Arg.Index = Index then
               return (Found => True, Value => Arg.Value);
            end if;
         end;
      end loop;

      return No_Argument;
   end Get_Argument;

   function Get_Argument_Or
     (Ctx     : Execution_Context;
      Name    : String;
      Default : String) return String
   is
      Result : constant Argument_Result := Get_Argument (Ctx, Name);
   begin
      if Result.Found then
         return Ops.To_String (Result.Value);
      else
         return Default;
      end if;
   end Get_Argument_Or;

   ---------------------------------------------------------------------------
   --  Option Access
   ---------------------------------------------------------------------------

   function Get_Value (Result : Option_Result) return String is
   begin
      return Ops.To_String (Result.Value);
   end Get_Value;

   function Get_Option
     (Ctx  : Execution_Context;
      Name : String) return Option_Result
   is
      Index : constant Natural := Opt.Find_By_Name (Ctx.Options, Name);
   begin
      if Index > 0 then
         declare
            Opt_Entry : constant Opt.Extended_Option :=
              Opt.Extended_Option_Vectors.Element (Ctx.Options, Index);
         begin
            if Opt.Is_Flag (Opt_Entry) then
               --  For flags, return "true" or "false" as value
               if Opt.Get_Flag_Value (Opt_Entry) then
                  return (Found => True,
                          Value => Ops.To_Unbounded_String ("true"));
               else
                  return (Found => True,
                          Value => Ops.To_Unbounded_String ("false"));
               end if;
            else
               --  For options, return the value
               return (Found => True,
                       Value => Ops.To_Unbounded_String
                                  (Opt.Get_Value (Opt_Entry)));
            end if;
         end;
      end if;

      return No_Option;
   end Get_Option;

   function Get_Option_Or
     (Ctx     : Execution_Context;
      Name    : String;
      Default : String) return String
   is
      Result : constant Option_Result := Get_Option (Ctx, Name);
   begin
      if Result.Found then
         return Ops.To_String (Result.Value);
      else
         return Default;
      end if;
   end Get_Option_Or;

   function Get_Option_Values
     (Ctx  : Execution_Context;
      Name : String) return Opt.Value_Vector
   is
      Index  : constant Natural := Opt.Find_By_Name (Ctx.Options, Name);
      Result : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      if Index > 0 then
         declare
            Opt_Entry : constant Opt.Extended_Option :=
              Opt.Extended_Option_Vectors.Element (Ctx.Options, Index);
         begin
            --  Copy all values
            for I in 1 .. Opt.Value_Count (Opt_Entry) loop
               Opt.Value_Vectors.Append
                 (Result,
                  Opt.Value_Vectors.Element (Opt_Entry.Values, I));
            end loop;
         end;
      end if;

      return Result;
   end Get_Option_Values;

   ---------------------------------------------------------------------------
   --  Flag Access
   ---------------------------------------------------------------------------

   function Get_Flag
     (Ctx  : Execution_Context;
      Name : String) return Boolean
   is
      Index : constant Natural := Opt.Find_By_Name (Ctx.Options, Name);
   begin
      if Index > 0 then
         declare
            Opt_Entry : constant Opt.Extended_Option :=
              Opt.Extended_Option_Vectors.Element (Ctx.Options, Index);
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

   function Get_Argument_Ref
     (Ctx  : Execution_Context;
      Name : String) return Args.Argument_Access
   with SPARK_Mode => Off
   is
   begin
      for I in 1 .. Ctx.Typed_Args.Count loop
         if Equal_Case_Insensitive
              (Ops.To_String (Ctx.Typed_Args.Refs (I).Name), Name)
         then
            return Ctx.Typed_Args.Refs (I).Ref;
         end if;
      end loop;

      return null;
   end Get_Argument_Ref;

   function Has_Typed_Arg
     (Ctx  : Execution_Context;
      Name : String) return Boolean
   with SPARK_Mode => Off
   is
   begin
      for I in 1 .. Ctx.Typed_Args.Count loop
         if Equal_Case_Insensitive
              (Ops.To_String (Ctx.Typed_Args.Refs (I).Name), Name)
         then
            return True;
         end if;
      end loop;

      return False;
   end Has_Typed_Arg;

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   function Get_Metadata
     (Ctx : Execution_Context;
      Key : String) return String
   is
   begin
      for I in 1 .. Natural (Metadata_Vectors.Length (Ctx.Metadata)) loop
         declare
            Entry_Val : constant Metadata_Entry :=
              Metadata_Vectors.Element (Ctx.Metadata, I);
         begin
            if Equal_Case_Insensitive (Ops.To_String (Entry_Val.Key), Key) then
               return Ops.To_String (Entry_Val.Value);
            end if;
         end;
      end loop;

      return "";
   end Get_Metadata;

   function Has_Metadata
     (Ctx : Execution_Context;
      Key : String) return Boolean
   is
   begin
      for I in 1 .. Natural (Metadata_Vectors.Length (Ctx.Metadata)) loop
         declare
            Entry_Val : constant Metadata_Entry :=
              Metadata_Vectors.Element (Ctx.Metadata, I);
         begin
            if Equal_Case_Insensitive (Ops.To_String (Entry_Val.Key), Key) then
               return True;
            end if;
         end;
      end loop;

      return False;
   end Has_Metadata;

   ---------------------------------------------------------------------------
   --  Context Modification
   ---------------------------------------------------------------------------

   procedure Add_Argument
     (Ctx   : in out Execution_Context;
      Name  : String;
      Value : String;
      Index : Positive)
   is
      Entry_Val : constant Argument_Entry :=
        (Name  => Ops.To_Unbounded_String (Name),
         Value => Ops.To_Unbounded_String (Value),
         Index => Index);
   begin
      Argument_Vectors.Append (Ctx.Arguments, Entry_Val);
   end Add_Argument;

   procedure Add_Option
     (Ctx : in out Execution_Context;
      Opt : Aclida.CLI.Command.Options.Extended_Option)
   is
   begin
      Aclida.CLI.Command.Options.Extended_Option_Vectors.Append
        (Ctx.Options, Opt);
   end Add_Option;

   procedure Add_Typed_Arg_Ref
     (Ctx  : in out Execution_Context;
      Name : String;
      Ref  : Args.Argument_Access)
   with SPARK_Mode => Off
   is
   begin
      if Ctx.Typed_Args.Count < Max_Typed_Args and then Ref /= null then
         Ctx.Typed_Args.Count := Ctx.Typed_Args.Count + 1;
         Ctx.Typed_Args.Refs (Ctx.Typed_Args.Count) :=
           (Name => Ops.To_Unbounded_String (Name),
            Ref  => Ref);
      end if;
   end Add_Typed_Arg_Ref;

   procedure Set_Metadata
     (Ctx   : in out Execution_Context;
      Key   : String;
      Value : String)
   is
   begin
      --  Check if key already exists
      for I in 1 .. Natural (Metadata_Vectors.Length (Ctx.Metadata)) loop
         declare
            Entry_Val : Metadata_Entry :=
              Metadata_Vectors.Element (Ctx.Metadata, I);
         begin
            if Equal_Case_Insensitive (Ops.To_String (Entry_Val.Key), Key) then
               Entry_Val.Value := Ops.To_Unbounded_String (Value);
               Metadata_Vectors.Replace_Element (Ctx.Metadata, I, Entry_Val);
               return;
            end if;
         end;
      end loop;

      --  Add new entry if key doesn't exist
      if Natural (Metadata_Vectors.Length (Ctx.Metadata)) < Max_Metadata then
         Metadata_Vectors.Append
           (Ctx.Metadata,
            (Key   => Ops.To_Unbounded_String (Key),
             Value => Ops.To_Unbounded_String (Value)));
      end if;
   end Set_Metadata;

   procedure Set_Phase
     (Ctx   : in out Execution_Context;
      Phase : Execution_Phase)
   is
   begin
      Ctx.State.Phase := Phase;
   end Set_Phase;

   procedure Set_Error
     (Ctx     : in out Execution_Context;
      Message : String)
   is
   begin
      Ctx.State.Phase := Phase_Error;
      Ctx.State.Error_Msg := Ops.To_Unbounded_String (Message);
      Ctx.State.Should_Exit := True;
      if Ctx.State.Exit_Code = 0 then
         Ctx.State.Exit_Code := 1;  --  Default error exit code
      end if;
   end Set_Error;

   procedure Request_Exit
     (Ctx       : in out Execution_Context;
      Exit_Code : Integer := 0)
   is
   begin
      Ctx.State.Should_Exit := True;
      Ctx.State.Exit_Code := Exit_Code;
   end Request_Exit;

   procedure Set_Exit_Code
     (Ctx       : in out Execution_Context;
      Exit_Code : Integer)
   is
   begin
      Ctx.State.Exit_Code := Exit_Code;
   end Set_Exit_Code;

   procedure Set_Command_Name
     (Ctx  : in out Execution_Context;
      Name : String)
   is
   begin
      Ctx.Command_Name := Ops.To_Unbounded_String (Name);
   end Set_Command_Name;

   procedure Clear_Error
     (Ctx : in out Execution_Context)
   is
   begin
      if Ctx.State.Phase = Phase_Error then
         Ctx.State.Phase := Phase_Not_Started;
      end if;
      Ctx.State.Error_Msg := Ops.Null_Unbounded_String;
      Ctx.State.Should_Exit := False;
      Ctx.State.Exit_Code := 0;
   end Clear_Error;

end Aclida.CLI.Context;
