--  KI-051 spike: a recursive owned structure, in the shape of the libs/cli
--  typed-rule conditions (And/Or/Not over Present/Absent, today allocated by
--  Validation.Concrete_Conditions and never freed). A leaf names its target
--  by arena index, never by access value: the tree cannot dangle into the
--  argument arena.
with Ada.Numerics.Big_Numbers.Big_Integers; use Ada.Numerics.Big_Numbers.Big_Integers;

package Ki051.Conditions
  with SPARK_Mode, Always_Terminates
is

   MAX_ARGUMENTS : constant := 32;

   subtype Argument_Index is Positive range 1 .. MAX_ARGUMENTS;

   --  Presence of each arena slot during a run (False for an unused slot).
   type Presence_Array is array (Argument_Index) of Boolean;

   type Condition_Kind is (Present_Of, Not_Of, And_Of);

   type Condition_Node;
   type Condition_Ptr is access Condition_Node;

   type Condition_Node (Kind : Condition_Kind := Present_Of) is record
      case Kind is
         when Present_Of =>
            Target : Argument_Index := Argument_Index'First;

         when Not_Of =>
            Inner : Condition_Ptr;

         when And_Of =>
            Left  : Condition_Ptr;
            Right : Condition_Ptr;
      end case;
   end record;

   --  Every inner node has its operands.
   function Well_Formed (C : access constant Condition_Node) return Boolean
   is (C /= null
       and then (case C.Kind is
                   when Present_Of => True,
                   when Not_Of => Well_Formed (C.Inner),
                   when And_Of => Well_Formed (C.Left) and then Well_Formed (C.Right)))
   with Ghost, Subprogram_Variant => (Structural => C);

   --  Number of nodes: the variant of Destroy, whose second recursive call
   --  (And_Of) is not on a subcomponent of the value C had on entry once the
   --  first call has cleared C.Left, so a structural variant cannot apply.
   function Size (C : access constant Condition_Node) return Big_Natural
   is (if C = null
       then 0
       else
         (case C.Kind is
            when Present_Of => 1,
            when Not_Of => 1 + Size (C.Inner),
            when And_Of => 1 + Size (C.Left) + Size (C.Right)))
   with Ghost, Subprogram_Variant => (Structural => C);

   function Evaluate (C : access constant Condition_Node; Presence : Presence_Array) return Boolean
   with Global => null, Pre => Well_Formed (C), Subprogram_Variant => (Structural => C);

   function New_Present (Target : Argument_Index) return Condition_Ptr
   with Global => null, Post => Well_Formed (New_Present'Result);

   --  Ownership moves: the operands become part of Result.
   procedure Make_Not (Inner : in out Condition_Ptr; Result : out Condition_Ptr)
   with Global => null, Pre => Well_Formed (Inner), Post => Inner = null and then Well_Formed (Result);

   procedure Make_And (Left, Right : in out Condition_Ptr; Result : out Condition_Ptr)
   with
     Global => null,
     Pre    => Well_Formed (Left) and then Well_Formed (Right),
     Post   => Left = null and then Right = null and then Well_Formed (Result);

   --  Recursive reclamation of the whole tree.
   procedure Destroy (C : in out Condition_Ptr)
   with Global => null, Post => C = null, Subprogram_Variant => (Decreases => Size (C));

end Ki051.Conditions;
