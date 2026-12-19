-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Descriptions - Closed structural descriptions
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Descriptions
--
--  Purpose: The structural description of a condition or an effect (ADR-0033
--    section 9), built by application code through operation-specific
--    constructors and read back through a generic walk.
--
--  Design Notes:
--    * A Description is opaque.  Its constructors take exactly the operands of
--      their operation (Present takes an argument, Equal an argument and a
--      value, In_Range two bounds, ...), so no caller can assemble a node
--      whose arity disagrees with its operator (requirement r12), and a
--      composite can only reference children that are themselves descriptions
--      built before it (requirement r13).
--    * Unknown is the default value: a description that was never assigned
--      reads as Unknown.  Negate, Conjoin and Disjoin treat an Unknown operand
--      as a one-node Unknown tree.
--    * The representation is a post-order list of one tree.  A binary node
--      stores the distance back to its left child; its right child directly
--      precedes it, and a negation's child directly precedes it.
--    * Texts are UTF-8 (ADR-0045): the operands are read and walked as
--      Aclida.UTF_8.UTF_8_String, and each one is stored as a Stored_String
--      inside its node.
--    * No evaluation happens here: a description is a value to read, never a
--      check to run.
--
--  Requirements Coverage:
--    - FUNC-VAL-014: Structural description of conditions and effects
--
--  SPARK Status: Not SPARK (validation package, SPARK Off)

with Ada.Containers;
with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Vectors;
with Aclida.CLI.Arguments;
with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;

package Aclida.CLI.Validation.Descriptions is

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   --  The operator of one node.  Conditions and effects share the composite
   --  operators (Op_And, Op_Or, Op_Not); the others belong to one tree.
   type Rule_Op is
     (Op_Unknown,
      Op_Present,
      Op_Absent,
      Op_And,
      Op_Or,
      Op_Not,
      Op_Always,
      Op_Never,
      Op_Eq,
      Op_Ne,
      Op_Lt,
      Op_Le,
      Op_Gt,
      Op_Ge,
      Op_In_Range,
      Op_One_Of,
      Op_Not_One_Of,
      Op_Length_Lt,
      Op_Length_Le,
      Op_Length_Gt,
      Op_Length_Ge,
      Op_Length_In_Range,
      Op_Starts_With,
      Op_Ends_With,
      Op_Contains,
      Op_Only_Chars,
      Op_Without_Chars,
      Op_Must_Have,
      Op_Must_Have_One,
      Op_Must_Not_Have,
      Op_Exactly_One,
      Op_Fail);

   --  Argument handles referenced by an effect node, in declaration order.
   package Handle_Vectors is new
     Ada.Containers.Indefinite_Vectors
       (Index_Type   => Positive,
        Element_Type => Argument_Access,
        "="          => Aclida.CLI.Arguments."=");

   --  Ordered value texts of a node (decimal digits for lengths, the text of
   --  a string or the image of a typed value).  The vector is private and has
   --  no configured capacity; texts are read and appended as UTF-8.
   type Value_Vector is private;

   package Value_Vectors is

      subtype Vector is Value_Vector;

      function Empty_Vector return Vector;

      function Length (Container : Vector) return Ada.Containers.Count_Type;

      function Is_Empty (Container : Vector) return Boolean;

      function Element (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
      with Pre => Index <= Natural (Length (Container));

      procedure Append (Container : in out Vector; Item : Aclida.UTF_8.UTF_8_String);

   end Value_Vectors;

   --  The description of one condition or effect.  Default: Unknown.
   type Description is private;

   ---------------------------------------------------------------------------
   --  Constructors (one per operation; the operands are the operation's)
   ---------------------------------------------------------------------------

   --  The description that does not describe itself.
   function Unknown return Description;

   --  Always holds / never holds.
   function Always return Description;
   function Never return Description;

   --  The argument is present / absent.
   function Present (Arg : Argument_Access) return Description;
   function Absent (Arg : Argument_Access) return Description;

   --  The value of the argument compares to Value (an empty value is allowed).
   function Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Not_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Less (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Less_Or_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Greater (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Greater_Or_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;

   --  The value of the argument lies between Minimum and Maximum (inclusive).
   function In_Range (Arg : Argument_Access; Minimum, Maximum : Aclida.UTF_8.UTF_8_String) return Description;

   --  The value of the argument is one of Values / none of Values, in order.
   function One_Of (Arg : Argument_Access; Values : Value_Vectors.Vector) return Description;
   function Not_One_Of (Arg : Argument_Access; Values : Value_Vectors.Vector) return Description;

   --  The length of the value compares to Value / lies between the bounds.
   function Length_Less (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Length_Less_Or_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Length_Greater (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Length_Greater_Or_Equal (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Length_In_Range (Arg : Argument_Access; Minimum, Maximum : Aclida.UTF_8.UTF_8_String) return Description;

   --  The value of the argument starts with, ends with or contains Value.
   function Starts_With (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Ends_With (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Contains (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;

   --  Every character of the value is in Value / no character of it is.
   function Only_Characters (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;
   function Without_Characters (Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String) return Description;

   --  Effects over argument handles (an empty sequence is allowed).
   function Must_Have (Args : Handle_Vectors.Vector) return Description;
   function Must_Have_One (Args : Handle_Vectors.Vector) return Description;
   function Must_Not_Have (Args : Handle_Vectors.Vector) return Description;
   function Exactly_One (Args : Handle_Vectors.Vector) return Description;

   --  Unconditional failure; the message may be empty.
   function Fail (Message : Aclida.UTF_8.UTF_8_String) return Description;

   --  Composites over descriptions built earlier.
   function Negate (Child : Description) return Description;
   function Conjoin (Left, Right : Description) return Description;
   function Disjoin (Left, Right : Description) return Description;

   ---------------------------------------------------------------------------
   --  Reading
   ---------------------------------------------------------------------------

   --  Walks Item depth-first, left child before right child.  Each family of
   --  node calls its own callback with the operands of that family; a
   --  composite announces itself, then each child between Enter_Child and
   --  Leave_Child, then Leave_Composite.  Depth is the nesting level of the
   --  node reported (Walk's own Depth for the root).
   generic
      with procedure On_Constant (Op : Rule_Op; Depth : Natural);
      with procedure On_Argument (Op : Rule_Op; Arg : Argument_Access; Depth : Natural);
      with
        procedure On_Compared (Op : Rule_Op; Arg : Argument_Access; Value : Aclida.UTF_8.UTF_8_String; Depth : Natural);
      with
        procedure On_Bounded
          (Op      : Rule_Op;
           Arg     : Argument_Access;
           Minimum : Aclida.UTF_8.UTF_8_String;
           Maximum : Aclida.UTF_8.UTF_8_String;
           Depth   : Natural);
      with procedure On_Listed (Op : Rule_Op; Arg : Argument_Access; Values : Value_Vectors.Vector; Depth : Natural);
      with procedure On_Handles (Op : Rule_Op; Args : Handle_Vectors.Vector; Depth : Natural);
      with procedure On_Fail (Message : Aclida.UTF_8.UTF_8_String; Depth : Natural);
      with procedure Enter_Composite (Op : Rule_Op; Depth : Natural);
      with procedure Enter_Child (Depth : Natural);
      with procedure Leave_Child (Depth : Natural);
      with procedure Leave_Composite (Op : Rule_Op; Depth : Natural);
   procedure Walk (Item : Description; Depth : Natural);

   --  True when some argument handle of Item satisfies Is_Wanted.  Stops at
   --  the first match.
   generic
      with function Is_Wanted (Arg : Argument_Access) return Boolean;
   function Some_Handle (Item : Description) return Boolean;

private

   package Stored_Values is new
     Ada.Containers.Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Aclida.UTF_8_Storage."=");

   type Value_Vector is record
      Items : Stored_Values.Vector;
   end record;

   --  One node of a described tree.  The variant fixes the operands of each
   --  operator: no node can carry an operand its operator does not take.
   --  Each text is stored as a Stored_String.
   type Rule_Node (Op : Rule_Op := Op_Unknown) is record
      case Op is
         when Op_Unknown | Op_Always | Op_Never | Op_Not =>
            null;

         when Op_Present | Op_Absent =>
            Presence_Arg : Argument_Access;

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
            | Op_Without_Chars
         =>
            Compared_Arg   : Argument_Access;
            Compared_Value : Aclida.UTF_8_Storage.Stored_String;

         when Op_In_Range | Op_Length_In_Range =>
            Bounded_Arg : Argument_Access;
            Minimum     : Aclida.UTF_8_Storage.Stored_String;
            Maximum     : Aclida.UTF_8_Storage.Stored_String;

         when Op_One_Of | Op_Not_One_Of =>
            Listed_Arg    : Argument_Access;
            Listed_Values : Value_Vectors.Vector;

         when Op_Must_Have | Op_Must_Have_One | Op_Must_Not_Have | Op_Exactly_One =>
            Handles : Handle_Vectors.Vector;

         when Op_Fail =>
            Message : Aclida.UTF_8_Storage.Stored_String;

         when Op_And | Op_Or =>
            --  Distance from this node back to its left child (the right child
            --  is the node just before this one).
            Left_Distance : Positive;
      end case;
   end record;

   package Node_Vectors is new Ada.Containers.Indefinite_Vectors (Index_Type => Positive, Element_Type => Rule_Node);

   type Description is record
      Nodes : Node_Vectors.Vector;
   end record;

end Aclida.CLI.Validation.Descriptions;
