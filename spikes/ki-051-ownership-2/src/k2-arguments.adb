with Ada.Unchecked_Deallocation;

package body K2.Arguments
  with SPARK_Mode
is

   procedure Free (Item : in out Argument_Ptr) is
      procedure Deallocate is new Ada.Unchecked_Deallocation (Abstract_Argument'Class, Argument_Ptr);
   begin
      Deallocate (Item);
   end Free;

end K2.Arguments;
