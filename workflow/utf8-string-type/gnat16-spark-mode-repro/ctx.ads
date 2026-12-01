with Holder;
package Ctx with SPARK_Mode is
   type E is record
      D : Holder.H;
      N : Integer := 0;
   end record;
   procedure Report (X : in out E) with SPARK_Mode => Off;
end Ctx;
