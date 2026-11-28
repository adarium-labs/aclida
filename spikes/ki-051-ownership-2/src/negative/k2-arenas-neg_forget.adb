with Ada.Unchecked_Deallocation;

package body K2.Arenas.Neg_Forget
  with SPARK_Mode
is

   procedure Free_Table is new Ada.Unchecked_Deallocation (Slot_Array, Slot_Array_Ptr);

   procedure Bad_Clear (A : in out Arena) is
   begin
      if A.Table /= null then
         Free_Table (A.Table);                                      --  expected: memory leak might occur
      end if;
      A.Identity := NO_IDENTITY;
      A.Count := 0;
   end Bad_Clear;

end K2.Arenas.Neg_Forget;
