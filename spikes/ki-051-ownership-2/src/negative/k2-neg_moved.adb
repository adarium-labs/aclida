with Ada.Unchecked_Deallocation;
with String_Types; use String_Types;
with K2.Roots;

package body K2.Neg_Moved
  with SPARK_Mode
is

   type Root_Ptr is access K2.Roots.Root_Command;

   procedure Free is new Ada.Unchecked_Deallocation (K2.Roots.Root_Command, Root_Ptr);

   procedure Reuse_Moved_Root is
      P    : Root_Ptr := new K2.Roots.Root_Command;
      Q    : Root_Ptr;
      Main : K2.Roots.Command_Handle;
   begin
      Q := P;                                                       --  P is moved into Q
      K2.Roots.Initialize (P.all, To_String_Type ("a"), Main);      --  expected: error, P was moved
      K2.Roots.Destroy (Q.all);
      Free (Q);
   end Reuse_Moved_Root;

end K2.Neg_Moved;
