package body Ki051.Probe_G
  with SPARK_Mode
is
   procedure Push (Texts : in out Vector; Item : String_Type) is
   begin
      Append (Texts, Item);
   end Push;
end Ki051.Probe_G;
