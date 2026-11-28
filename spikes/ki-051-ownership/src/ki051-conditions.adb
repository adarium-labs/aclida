with Ada.Unchecked_Deallocation;

package body Ki051.Conditions
  with SPARK_Mode
is

   function Evaluate (C : access constant Condition_Node; Presence : Presence_Array) return Boolean is
   begin
      case C.Kind is
         when Present_Of =>
            return Presence (C.Target);

         when Not_Of =>
            return not Evaluate (C.Inner, Presence);

         when And_Of =>
            return Evaluate (C.Left, Presence) and then Evaluate (C.Right, Presence);
      end case;
   end Evaluate;

   function New_Present (Target : Argument_Index) return Condition_Ptr is
   begin
      return new Condition_Node'(Kind => Present_Of, Target => Target);
   end New_Present;

   procedure Make_Not (Inner : in out Condition_Ptr; Result : out Condition_Ptr) is
   begin
      Result := new Condition_Node'(Kind => Not_Of, Inner => Inner);
      Inner := null;
   end Make_Not;

   procedure Make_And (Left, Right : in out Condition_Ptr; Result : out Condition_Ptr) is
   begin
      Result := new Condition_Node'(Kind => And_Of, Left => Left, Right => Right);
      Left := null;
      Right := null;
   end Make_And;

   procedure Destroy (C : in out Condition_Ptr) is
      procedure Deallocate is new Ada.Unchecked_Deallocation (Condition_Node, Condition_Ptr);
   begin
      if C /= null then
         case C.Kind is
            when Present_Of =>
               null;

            when Not_Of =>
               Destroy (C.Inner);

            when And_Of =>
               Destroy (C.Left);
               Destroy (C.Right);
         end case;
         Deallocate (C);
      end if;
   end Destroy;

end Ki051.Conditions;
