package Inv with SPARK_Mode is
   type T is private;
private
   type T is record
      X : Integer := 0;
   end record with Type_Invariant => X >= 0;
end Inv;
