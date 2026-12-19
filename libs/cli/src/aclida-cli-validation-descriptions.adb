-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Descriptions - Closed structural descriptions (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-014)

package body Aclida.CLI.Validation.Descriptions is

   package Storage renames Aclida.UTF_8_Storage;

   package body Value_Vectors is

      function Empty_Vector return Vector
      is (Items => Stored_Values.Empty_Vector);

      function Length (Container : Vector) return Ada.Containers.Count_Type
      is (Stored_Values.Length (Container.Items));

      function Is_Empty (Container : Vector) return Boolean
      is (Stored_Values.Is_Empty (Container.Items));

      function Element (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
      is (Storage.Value (Stored_Values.Element (Container.Items, Index)));

      procedure Append (Container : in out Vector; Item : Aclida.UTF_8.UTF_8_String) is
      begin
         Stored_Values.Append (Container.Items, Storage.To_Stored (Item));
      end Append;

   end Value_Vectors;

   ---------------------------------------------------------------------------
   --  Building
   ---------------------------------------------------------------------------

   --  A description of exactly one node.
   function One (Node : Rule_Node) return Description is
      Result : Description;
   begin
      Node_Vectors.Append (Result.Nodes, Node);
      return Result;
   end One;

   --  The nodes of Item, or the one-node Unknown tree for an empty (Unknown)
   --  description, so that every operand occupies at least one position.
   function Materialised (Item : Description) return Node_Vectors.Vector is
   begin
      if Node_Vectors.Is_Empty (Item.Nodes) then
         return Node_Vectors.To_Vector (Rule_Node'(Op => Op_Unknown), 1);
      end if;
      return Item.Nodes;
   end Materialised;

   function Unknown return Description is
   begin
      return (Nodes => Node_Vectors.Empty_Vector);
   end Unknown;

   function Always return Description
   is (One (Rule_Node'(Op => Op_Always)));

   function Never return Description
   is (One (Rule_Node'(Op => Op_Never)));

   function Present (Arg : Argument_Access) return Description
   is (One (Rule_Node'(Op => Op_Present, Presence_Arg => Arg)));

   function Absent (Arg : Argument_Access) return Description
   is (One (Rule_Node'(Op => Op_Absent, Presence_Arg => Arg)));

   function Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Eq, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Not_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Ne, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Less (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Lt, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Less_Or_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Le, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Greater (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Gt, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Greater_Or_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Ge, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Length_Less (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Length_Lt, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Length_Less_Or_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Length_Le, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Length_Greater (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Length_Gt, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Length_Greater_Or_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Length_Ge, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Starts_With (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Starts_With, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Ends_With (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Ends_With, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Contains (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Contains, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Only_Characters (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Only_Chars, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function Without_Characters (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Without_Chars, Compared_Arg => Arg, Compared_Value => Storage.To_Stored (Value))));

   function In_Range (Arg : Argument_Access; Minimum, Maximum : Aclida.UTF_8.UTF_8_String) return Description
   is (One
         (Rule_Node'
            (Op          => Op_In_Range,
             Bounded_Arg => Arg,
             Minimum     => Storage.To_Stored (Minimum),
             Maximum     => Storage.To_Stored (Maximum))));

   function Length_In_Range (Arg : Argument_Access; Minimum, Maximum : Aclida.UTF_8.UTF_8_String) return Description
   is (One
         (Rule_Node'
            (Op          => Op_Length_In_Range,
             Bounded_Arg => Arg,
             Minimum     => Storage.To_Stored (Minimum),
             Maximum     => Storage.To_Stored (Maximum))));

   function One_Of (Arg : Argument_Access; Values : Value_Vectors.Vector) return Description
   is (One (Rule_Node'(Op => Op_One_Of, Listed_Arg => Arg, Listed_Values => Values)));

   function Not_One_Of (Arg : Argument_Access; Values : Value_Vectors.Vector) return Description
   is (One (Rule_Node'(Op => Op_Not_One_Of, Listed_Arg => Arg, Listed_Values => Values)));

   function Must_Have (Args : Handle_Vectors.Vector) return Description
   is (One (Rule_Node'(Op => Op_Must_Have, Handles => Args)));

   function Must_Have_One (Args : Handle_Vectors.Vector) return Description
   is (One (Rule_Node'(Op => Op_Must_Have_One, Handles => Args)));

   function Must_Not_Have (Args : Handle_Vectors.Vector) return Description
   is (One (Rule_Node'(Op => Op_Must_Not_Have, Handles => Args)));

   function Exactly_One (Args : Handle_Vectors.Vector) return Description
   is (One (Rule_Node'(Op => Op_Exactly_One, Handles => Args)));

   function Fail (Message : Aclida.UTF_8.UTF_8_String) return Description
   is (One (Rule_Node'(Op => Op_Fail, Message => Storage.To_Stored (Message))));

   function Negate (Child : Description) return Description is
      Result : Description;
   begin
      Result.Nodes := Materialised (Child);
      Node_Vectors.Append (Result.Nodes, Rule_Node'(Op => Op_Not));
      return Result;
   end Negate;

   --  The left operand is copied first, then the right one, then the
   --  composite node.  The right child is the node just before the composite;
   --  the left child lies past the right operand, at the distance Length (R)
   --  + 1 from the composite node.
   function Conjoin (Left, Right : Description) return Description is
      L      : constant Node_Vectors.Vector := Materialised (Left);
      R      : constant Node_Vectors.Vector := Materialised (Right);
      Result : Description;
   begin
      Node_Vectors.Append (Result.Nodes, L);
      Node_Vectors.Append (Result.Nodes, R);
      Node_Vectors.Append
        (Result.Nodes, Rule_Node'(Op => Op_And, Left_Distance => Positive (Node_Vectors.Length (R)) + 1));
      return Result;
   end Conjoin;

   function Disjoin (Left, Right : Description) return Description is
      L      : constant Node_Vectors.Vector := Materialised (Left);
      R      : constant Node_Vectors.Vector := Materialised (Right);
      Result : Description;
   begin
      Node_Vectors.Append (Result.Nodes, L);
      Node_Vectors.Append (Result.Nodes, R);
      Node_Vectors.Append
        (Result.Nodes, Rule_Node'(Op => Op_Or, Left_Distance => Positive (Node_Vectors.Length (R)) + 1));
      return Result;
   end Disjoin;

   ---------------------------------------------------------------------------
   --  Reading
   ---------------------------------------------------------------------------

   procedure Walk (Item : Description; Depth : Natural) is

      procedure Visit (Index : Positive; Level : Natural) is
         Node : constant Rule_Node := Node_Vectors.Element (Item.Nodes, Index);
      begin
         case Node.Op is
            when Op_Unknown | Op_Always | Op_Never                                   =>
               On_Constant (Node.Op, Level);

            when Op_Present | Op_Absent                                              =>
               On_Argument (Node.Op, Node.Presence_Arg, Level);

            when Op_Eq
               | Op_Ne
               | Op_Lt
               | Op_Le
               | Op_Gt
               | Op_Ge
               | Op_Length_Lt
               | Op_Length_Le
               | Op_Length_Gt
               | Op_Length_Ge
               | Op_Starts_With
               | Op_Ends_With
               | Op_Contains
               | Op_Only_Chars
               | Op_Without_Chars                                                    =>
               On_Compared (Node.Op, Node.Compared_Arg, Storage.Value (Node.Compared_Value), Level);

            when Op_In_Range | Op_Length_In_Range                                    =>
               On_Bounded
                 (Node.Op, Node.Bounded_Arg, Storage.Value (Node.Minimum), Storage.Value (Node.Maximum), Level);

            when Op_One_Of | Op_Not_One_Of                                           =>
               On_Listed (Node.Op, Node.Listed_Arg, Node.Listed_Values, Level);

            when Op_Must_Have | Op_Must_Have_One | Op_Must_Not_Have | Op_Exactly_One =>
               On_Handles (Node.Op, Node.Handles, Level);

            when Op_Fail                                                             =>
               On_Fail (Storage.Value (Node.Message), Level);

            when Op_Not                                                              =>
               Enter_Composite (Op_Not, Level);
               Enter_Child (Level + 1);
               Visit (Index - 1, Level + 1);
               Leave_Child (Level + 1);
               Leave_Composite (Op_Not, Level);

            when Op_And | Op_Or                                                      =>
               Enter_Composite (Node.Op, Level);
               Enter_Child (Level + 1);
               Visit (Index - Node.Left_Distance, Level + 1);
               Leave_Child (Level + 1);
               Enter_Child (Level + 1);
               Visit (Index - 1, Level + 1);
               Leave_Child (Level + 1);
               Leave_Composite (Node.Op, Level);
         end case;
      end Visit;

   begin
      if Node_Vectors.Is_Empty (Item.Nodes) then
         On_Constant (Op_Unknown, Depth);
      else
         Visit (Node_Vectors.Last_Index (Item.Nodes), Depth);
      end if;
   end Walk;

   function Some_Handle (Item : Description) return Boolean is

      function Hit (Node : Rule_Node) return Boolean is
      begin
         case Node.Op is
            when Op_Present | Op_Absent                                              =>
               return Is_Wanted (Node.Presence_Arg);

            when Op_Eq
               | Op_Ne
               | Op_Lt
               | Op_Le
               | Op_Gt
               | Op_Ge
               | Op_Length_Lt
               | Op_Length_Le
               | Op_Length_Gt
               | Op_Length_Ge
               | Op_Starts_With
               | Op_Ends_With
               | Op_Contains
               | Op_Only_Chars
               | Op_Without_Chars                                                    =>
               return Is_Wanted (Node.Compared_Arg);

            when Op_In_Range | Op_Length_In_Range                                    =>
               return Is_Wanted (Node.Bounded_Arg);

            when Op_One_Of | Op_Not_One_Of                                           =>
               return Is_Wanted (Node.Listed_Arg);

            when Op_Must_Have | Op_Must_Have_One | Op_Must_Not_Have | Op_Exactly_One =>
               for Arg of Node.Handles loop
                  if Is_Wanted (Arg) then
                     return True;
                  end if;
               end loop;
               return False;

            when others                                                              =>
               return False;
         end case;
      end Hit;

   begin
      for Node of Item.Nodes loop
         if Hit (Node) then
            return True;
         end if;
      end loop;
      return False;
   end Some_Handle;

end Aclida.CLI.Validation.Descriptions;
