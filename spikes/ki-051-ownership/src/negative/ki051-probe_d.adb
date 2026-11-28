with Ada.Unchecked_Deallocation;

package body Ki051.Probe_D
  with SPARK_Mode
is
   procedure Free (Ptr : in out Item_Ptr)
   with SPARK_Mode => Off
   is
      procedure Deallocate is new Ada.Unchecked_Deallocation (Item, Item_Ptr);
   begin
      Deallocate (Ptr);
   end Free;
end Ki051.Probe_D;
