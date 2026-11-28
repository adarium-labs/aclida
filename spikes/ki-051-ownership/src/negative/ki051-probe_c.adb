with Ada.Unchecked_Deallocation;

package body Ki051.Probe_C
  with SPARK_Mode
is
   procedure Free (Ptr : in out Item_Ptr) is
      procedure Deallocate is new Ada.Unchecked_Deallocation (Item'Class, Item_Ptr);
   begin
      Deallocate (Ptr);
   end Free;
end Ki051.Probe_C;
