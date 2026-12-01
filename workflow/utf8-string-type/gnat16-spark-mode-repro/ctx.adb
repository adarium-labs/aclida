package body Ctx with SPARK_Mode is
   procedure Report (X : in out E) with SPARK_Mode => Off is
   begin
      X.N := 1;
   end Report;
end Ctx;
