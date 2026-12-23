-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.AST - Abstract Syntax Tree (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Parsing.AST
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Unknown Parameter Implementation
   ---------------------------------------------------------------------------

   function Make_Unknown
     (Name          : Aclida.UTF_8.UTF_8_String;
      Value         : Aclida.UTF_8.UTF_8_String;
      Is_Long       : Boolean;
      Position      : Natural;
      Loc           : Source_Loc := No_Loc;
      Is_Positional : Boolean := False) return Unknown_Parameter is
   begin
      return
        (Name          => To_Parse_Text (Name),
         Value         => To_Parse_Text (Value),
         Is_Long       => Is_Long,
         Position      => Position,
         Loc           => Loc,
         Is_Positional => Is_Positional);
   end Make_Unknown;

   ---------------------------------------------------------------------------
   --  Parsed Option Implementation
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-027)
   function Make_Option
     (Name            : Aclida.UTF_8.UTF_8_String;
      Value           : Aclida.UTF_8.UTF_8_String;
      Is_Long         : Boolean := True;
      Is_Continuation : Boolean := False;
      Position        : Natural := 0;
      Name_Loc        : Source_Loc := No_Loc;
      Value_Loc       : Source_Loc := No_Loc;
      Tag             : Natural := 0) return Parsed_Option is
   begin
      return
        (Name            => To_Parse_Text (Name),
         Value           => To_Parse_Text (Value),
         Is_Long         => Is_Long,
         Has_Value       => True,
         --  a value token is present, even empty (FUNC-PARSE-030)
         Is_Continuation => Is_Continuation,
         Position        => Position,
         Name_Loc        => Name_Loc,
         Value_Loc       => Value_Loc,
         Tag             => Tag);
   end Make_Option;

   --  @relation(FUNC-PARSE-029)
   function Make_Option_No_Value
     (Name     : Aclida.UTF_8.UTF_8_String;
      Is_Long  : Boolean := True;
      Position : Natural := 0;
      Name_Loc : Source_Loc := No_Loc;
      Tag      : Natural := 0) return Parsed_Option is
   begin
      return
        (Name            => To_Parse_Text (Name),
         Value           => Empty_Parse_Text,
         Is_Long         => Is_Long,
         Has_Value       => False,
         Is_Continuation => False,
         Position        => Position,
         Name_Loc        => Name_Loc,
         Value_Loc       => No_Loc,
         Tag             => Tag);
   end Make_Option_No_Value;

   ---------------------------------------------------------------------------
   --  Parsed Flag Implementation
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-027)
   function Make_Flag
     (Name     : Aclida.UTF_8.UTF_8_String;
      Is_Long  : Boolean := True;
      Present  : Boolean := True;
      Position : Natural := 0;
      Loc      : Source_Loc := No_Loc) return Parsed_Flag is
   begin
      return (Name => To_Parse_Text (Name), Is_Long => Is_Long, Present => Present, Position => Position, Loc => Loc);
   end Make_Flag;

   ---------------------------------------------------------------------------
   --  Parsed Argument Implementation
   ---------------------------------------------------------------------------

   function Make_Argument
     (Position : Positive; Value : Aclida.UTF_8.UTF_8_String; Loc : Source_Loc := No_Loc) return Parsed_Argument is
   begin
      return (Position => Position, Value => To_Parse_Text (Value), Loc => Loc);
   end Make_Argument;

   ---------------------------------------------------------------------------
   --  Parse Tree Implementation
   ---------------------------------------------------------------------------

   function Empty_Tree return Parse_Tree is
   begin
      return
        (Nodes            => AST_Vectors.Empty_Vector (Max_Nodes),
         Argument_Count   => 0,
         Option_Count     => 0,
         Flag_Count       => 0,
         Has_Delimiter    => False,
         Delimiter_Index  => 0,
         Has_Variadic_Sep => False,
         Has_Stdio        => False,
         Unknown_Params   => Unknown_Parameter_Vectors.Empty_Vector (MAX_UNKNOWN_PARAMETERS));
   end Empty_Tree;

   procedure Add_Option (Tree : in out Parse_Tree; Opt : Parsed_Option) is
   begin
      Append (Tree.Nodes, Make_Option_Node (Opt));
      Tree.Option_Count := Tree.Option_Count + 1;
   end Add_Option;

   procedure Add_Flag (Tree : in out Parse_Tree; Flag : Parsed_Flag) is
   begin
      Append (Tree.Nodes, Make_Flag_Node (Flag));
      Tree.Flag_Count := Tree.Flag_Count + 1;
   end Add_Flag;

   procedure Add_Argument (Tree : in out Parse_Tree; Value : Aclida.UTF_8.UTF_8_String; Loc : Source_Loc := No_Loc) is
      Position : constant Node_Total := Tree.Argument_Count + 1;
   begin
      --  The node first, then its count: the count never exceeds the nodes.
      Append (Tree.Nodes, Make_Argument_Node (Make_Argument (Position, Value, Loc)));
      Tree.Argument_Count := Position;
   end Add_Argument;

   procedure Mark_Stdio (Tree : in out Parse_Tree) is
   begin
      if not Tree.Has_Stdio then
         Append (Tree.Nodes, Make_Stdio_Node);
         Tree.Has_Stdio := True;
      end if;
   end Mark_Stdio;

   procedure Mark_Delimiter (Tree : in out Parse_Tree) is
   begin
      if not Tree.Has_Delimiter then
         Append (Tree.Nodes, Make_Delimiter_Node);
         Tree.Has_Delimiter := True;
         Tree.Delimiter_Index := Tree.Argument_Count;
      end if;
   end Mark_Delimiter;

   procedure Mark_Variadic_Sep (Tree : in out Parse_Tree) is
   begin
      --  Unlike delimiter, variadic sep can appear multiple times
      Append (Tree.Nodes, Make_Variadic_Sep_Node);
      Tree.Has_Variadic_Sep := True;
   end Mark_Variadic_Sep;

   ---------------------------------------------------------------------------
   --  Parse Tree Query Operations
   ---------------------------------------------------------------------------

   function Has_Option (Tree : Parse_Tree; Name : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Option and then Get_Name (Node.Option_Data) = Name then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Option;

   function Has_Flag (Tree : Parse_Tree; Name : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Flag and then Get_Name (Node.Flag_Data) = Name and then Node.Flag_Data.Present then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Flag;

   function Get_Argument (Tree : Parse_Tree; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Argument and then Node.Arg_Data.Position = Index then
               return Get_Value (Node.Arg_Data);
            end if;
         end;
      end loop;
      return "";  --  Should not happen with precondition
   end Get_Argument;

   function Get_Argument_Loc (Tree : Parse_Tree; Index : Positive) return Source_Loc is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Argument and then Node.Arg_Data.Position = Index then
               return Node.Arg_Data.Loc;
            end if;
         end;
      end loop;
      return No_Loc;
   end Get_Argument_Loc;

   ---------------------------------------------------------------------------
   --  Unknown Parameter Operations (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   procedure Add_Unknown (Tree : in out Parse_Tree; Param : Unknown_Parameter) is
   begin
      Unknown_Parameter_Vectors.Append (Tree.Unknown_Params, Param);
   end Add_Unknown;

   function Get_Unknown (Tree : Parse_Tree; Index : Positive) return Unknown_Parameter is
   begin
      return Unknown_Parameter_Vectors.Element (Tree.Unknown_Params, Index);
   end Get_Unknown;

end Aclida.CLI.Parsing.AST;
