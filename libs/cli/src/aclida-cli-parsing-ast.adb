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
   --  Parsed Option Implementation
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-027)
   function Make_Option
     (Name            : String_Type;
      Value           : String_Type;
      Is_Long         : Boolean := True;
      Is_Continuation : Boolean := False;
      Position        : Natural := 0;
      Name_Loc        : Source_Loc := No_Loc;
      Value_Loc       : Source_Loc := No_Loc;
      Tag             : Natural := 0) return Parsed_Option is
   begin
      return
        (Name            => Name,
         Value           => Value,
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
     (Name     : String_Type;
      Is_Long  : Boolean := True;
      Position : Natural := 0;
      Name_Loc : Source_Loc := No_Loc;
      Tag      : Natural := 0) return Parsed_Option is
   begin
      return
        (Name            => Name,
         Value           => Empty_String,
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
     (Name     : String_Type;
      Is_Long  : Boolean := True;
      Present  : Boolean := True;
      Position : Natural := 0;
      Loc      : Source_Loc := No_Loc) return Parsed_Flag is
   begin
      return (Name => Name, Is_Long => Is_Long, Present => Present, Position => Position, Loc => Loc);
   end Make_Flag;

   ---------------------------------------------------------------------------
   --  Parsed Argument Implementation
   ---------------------------------------------------------------------------

   function Make_Argument (Position : Positive; Value : String_Type; Loc : Source_Loc := No_Loc) return Parsed_Argument
   is
   begin
      return (Position => Position, Value => Value, Loc => Loc);
   end Make_Argument;

   ---------------------------------------------------------------------------
   --  AST Node Equality
   ---------------------------------------------------------------------------

   function Nodes_Equal (Left, Right : AST_Node) return Boolean is
   begin
      if Left.Kind /= Right.Kind then
         return False;
      end if;

      case Left.Kind is
         when Node_Option                                     =>
            return
              Left.Option_Data.Name = Right.Option_Data.Name
              and then Left.Option_Data.Value = Right.Option_Data.Value
              and then Left.Option_Data.Is_Long = Right.Option_Data.Is_Long
              and then Left.Option_Data.Has_Value = Right.Option_Data.Has_Value
              and then Left.Option_Data.Is_Continuation = Right.Option_Data.Is_Continuation
              and then Left.Option_Data.Position = Right.Option_Data.Position;

         when Node_Flag                                       =>
            return
              Left.Flag_Data.Name = Right.Flag_Data.Name
              and then Left.Flag_Data.Is_Long = Right.Flag_Data.Is_Long
              and then Left.Flag_Data.Present = Right.Flag_Data.Present
              and then Left.Flag_Data.Position = Right.Flag_Data.Position;

         when Node_Argument                                   =>
            return Left.Arg_Data.Position = Right.Arg_Data.Position and then Left.Arg_Data.Value = Right.Arg_Data.Value;

         when Node_Stdio | Node_Delimiter | Node_Variadic_Sep =>
            return True;  --  Same kind is sufficient
      end case;
   end Nodes_Equal;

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

   procedure Add_Argument (Tree : in out Parse_Tree; Value : String_Type; Loc : Source_Loc := No_Loc) is
   begin
      Tree.Argument_Count := Tree.Argument_Count + 1;
      Append (Tree.Nodes, Make_Argument_Node (Make_Argument (Tree.Argument_Count, Value, Loc)));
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

   function Has_Option (Tree : Parse_Tree; Name : String_Type) return Boolean is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Option and then Node.Option_Data.Name = Name then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Option;

   function Get_Option_Value (Tree : Parse_Tree; Name : String_Type) return String_Type is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Option and then Node.Option_Data.Name = Name then
               return Node.Option_Data.Value;
            end if;
         end;
      end loop;
      return Empty_String;
   end Get_Option_Value;

   function Has_Flag (Tree : Parse_Tree; Name : String_Type) return Boolean is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Flag and then Node.Flag_Data.Name = Name and then Node.Flag_Data.Present then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Flag;

   function Get_Argument (Tree : Parse_Tree; Index : Positive) return String_Type is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Argument and then Node.Arg_Data.Position = Index then
               return Node.Arg_Data.Value;
            end if;
         end;
      end loop;
      return Empty_String;  --  Should not happen with precondition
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

   function Unknown_Params_Equal (Left, Right : Unknown_Parameter) return Boolean is
   begin
      return
        Left.Name = Right.Name
        and then Left.Value = Right.Value
        and then Left.Is_Long = Right.Is_Long
        and then Left.Position = Right.Position;
   end Unknown_Params_Equal;

   procedure Add_Unknown (Tree : in out Parse_Tree; Param : Unknown_Parameter) is
   begin
      Unknown_Parameter_Vectors.Append (Tree.Unknown_Params, Param);
   end Add_Unknown;

   function Get_Unknown (Tree : Parse_Tree; Index : Positive) return Unknown_Parameter is
   begin
      return Unknown_Parameter_Vectors.Element (Tree.Unknown_Params, Index);
   end Get_Unknown;

end Aclida.CLI.Parsing.AST;
