with Ada.Unchecked_Deallocation;

package body Ki051.Arguments
  with SPARK_Mode
is

   procedure Free (Item : in out Argument_Ptr) is
      procedure Deallocate is new Ada.Unchecked_Deallocation (Abstract_Argument'Class, Argument_Ptr);
   begin
      Deallocate (Item);
   end Free;

end Ki051.Arguments;
