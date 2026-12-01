with Inv;
package Holder with SPARK_Mode is
   type H is private;
private
   type H is record
      C : Inv.T;
   end record;
end Holder;
