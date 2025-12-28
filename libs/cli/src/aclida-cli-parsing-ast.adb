-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.AST - Abstract Syntax Tree (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Strings.Unbounded;

package body Aclida.CLI.Parsing.AST with SPARK_Mode is

   use Ada.Strings.Unbounded;

   ---------------------------------------------------------------------------
   --  Parsed Option Implementation
   ---------------------------------------------------------------------------

   function Make_Option
     (Name    : String;
      Value   : String;
      Is_Long : Boolean := True) return Parsed_Option
   is
   begin
      return
        (Name      => Ops.To_Unbounded_String (Name),
         Value     => Ops.To_Unbounded_String (Value),
         Is_Long   => Is_Long,
         Has_Value => Value'Length > 0);
   end Make_Option;

   function Make_Option_No_Value
     (Name    : String;
      Is_Long : Boolean := True) return Parsed_Option
   is
   begin
      return
        (Name      => Ops.To_Unbounded_String (Name),
         Value     => Ops.Null_Unbounded_String,
         Is_Long   => Is_Long,
         Has_Value => False);
   end Make_Option_No_Value;

   ---------------------------------------------------------------------------
   --  Parsed Flag Implementation
   ---------------------------------------------------------------------------

   function Make_Flag
     (Name    : String;
      Is_Long : Boolean := True;
      Present : Boolean := True) return Parsed_Flag
   is
   begin
      return
        (Name    => Ops.To_Unbounded_String (Name),
         Is_Long => Is_Long,
         Present => Present);
   end Make_Flag;

   ---------------------------------------------------------------------------
   --  Parsed Argument Implementation
   ---------------------------------------------------------------------------

   function Make_Argument
     (Position : Positive;
      Value    : String) return Parsed_Argument
   is
   begin
      return
        (Position => Position,
         Value    => Ops.To_Unbounded_String (Value));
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
         when Node_Option =>
            return Left.Option_Data.Name = Right.Option_Data.Name
                   and then Left.Option_Data.Value = Right.Option_Data.Value
                   and then Left.Option_Data.Is_Long = Right.Option_Data.Is_Long
                   and then Left.Option_Data.Has_Value = Right.Option_Data.Has_Value;

         when Node_Flag =>
            return Left.Flag_Data.Name = Right.Flag_Data.Name
                   and then Left.Flag_Data.Is_Long = Right.Flag_Data.Is_Long
                   and then Left.Flag_Data.Present = Right.Flag_Data.Present;

         when Node_Argument =>
            return Left.Arg_Data.Position = Right.Arg_Data.Position
                   and then Left.Arg_Data.Value = Right.Arg_Data.Value;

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
        (Nodes           => AST_Vectors.Empty_Vector (Max_Nodes),
         Argument_Count  => 0,
         Option_Count    => 0,
         Flag_Count      => 0,
         Has_Delimiter   => False,
         Has_Variadic_Sep => False,
         Has_Stdio       => False);
   end Empty_Tree;

   procedure Add_Option
     (Tree : in Out Parse_Tree;
      Opt  : Parsed_Option)
   is
   begin
      Append (Tree.Nodes, Make_Option_Node (Opt));
      Tree.Option_Count := Tree.Option_Count + 1;
   end Add_Option;

   procedure Add_Flag
     (Tree : in Out Parse_Tree;
      Flag : Parsed_Flag)
   is
   begin
      Append (Tree.Nodes, Make_Flag_Node (Flag));
      Tree.Flag_Count := Tree.Flag_Count + 1;
   end Add_Flag;

   procedure Add_Argument
     (Tree  : in Out Parse_Tree;
      Value : String)
   is
   begin
      Tree.Argument_Count := Tree.Argument_Count + 1;
      Append (Tree.Nodes,
              Make_Argument_Node (Make_Argument (Tree.Argument_Count, Value)));
   end Add_Argument;

   procedure Mark_Stdio (Tree : in Out Parse_Tree) is
   begin
      if not Tree.Has_Stdio then
         Append (Tree.Nodes, Make_Stdio_Node);
         Tree.Has_Stdio := True;
      end if;
   end Mark_Stdio;

   procedure Mark_Delimiter (Tree : in Out Parse_Tree) is
   begin
      if not Tree.Has_Delimiter then
         Append (Tree.Nodes, Make_Delimiter_Node);
         Tree.Has_Delimiter := True;
      end if;
   end Mark_Delimiter;

   procedure Mark_Variadic_Sep (Tree : in Out Parse_Tree) is
   begin
      --  Unlike delimiter, variadic sep can appear multiple times
      --  (for multiple variadic arguments), so always append
      Append (Tree.Nodes, Make_Variadic_Sep_Node);
      Tree.Has_Variadic_Sep := True;
   end Mark_Variadic_Sep;

   ---------------------------------------------------------------------------
   --  Parse Tree Query Operations
   ---------------------------------------------------------------------------

   function Has_Option (Tree : Parse_Tree; Name : String) return Boolean is
      Target : constant Ops.Unbounded_String := Ops.To_Unbounded_String (Name);
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Option
               and then Node.Option_Data.Name = Target
            then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Option;

   function Get_Option_Value (Tree : Parse_Tree; Name : String) return String is
      Target : constant Ops.Unbounded_String := Ops.To_Unbounded_String (Name);
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Option
               and then Node.Option_Data.Name = Target
            then
               return Ops.To_String (Node.Option_Data.Value);
            end if;
         end;
      end loop;
      return "";
   end Get_Option_Value;

   function Has_Flag (Tree : Parse_Tree; Name : String) return Boolean is
      Target : constant Ops.Unbounded_String := Ops.To_Unbounded_String (Name);
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Flag
               and then Node.Flag_Data.Name = Target
               and then Node.Flag_Data.Present
            then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Flag;

   function Get_Argument (Tree : Parse_Tree; Index : Positive) return String is
   begin
      for I in First_Index (Tree.Nodes) .. Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST_Node := Element (Tree.Nodes, I);
         begin
            if Node.Kind = Node_Argument
               and then Node.Arg_Data.Position = Index
            then
               return Ops.To_String (Node.Arg_Data.Value);
            end if;
         end;
      end loop;
      return "";  --  Should not happen with precondition
   end Get_Argument;

end Aclida.CLI.Parsing.AST;
