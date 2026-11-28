with String_Types; use String_Types;
with Ki051.Probe_D;

package body Ki051.Probe_E
  with SPARK_Mode
is
   procedure Round_Trip is
      First  : Probe_D.Item_Ptr := new Probe_D.Item'(Text => To_String_Type ("x"));
      Second : Probe_D.Item_Ptr;
   begin
      Second := First;
      First := null;
      Probe_D.Free (Second);
   end Round_Trip;
end Ki051.Probe_E;
