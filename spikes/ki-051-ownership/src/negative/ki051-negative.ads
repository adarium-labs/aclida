--  KI-051 spike: probes that GNATprove must reject (KI051_NEGATIVE=yes). Each
--  one is a misuse the model is meant to rule out statically.
with Ki051.Roots;

package Ki051.Negative
  with SPARK_Mode, Always_Terminates
is

   --  A root left live at the end of its scope: expected leak message.
   procedure Leak_Without_Destroy
   with Global => (In_Out => Roots.Identity_State);

   --  A handle read after Destroy: expected precondition failure.
   procedure Read_After_Destroy (Seen : out Boolean)
   with Global => (In_Out => Roots.Identity_State);

   --  A handle of one root read on another: expected precondition failure.
   procedure Read_On_Other_Root (Seen : out Boolean)
   with Global => (In_Out => Roots.Identity_State);

   --  A rule tree dropped without Add_Rule or Destroy: expected leak message.
   procedure Leak_Rule
   with Global => (In_Out => Roots.Identity_State);

end Ki051.Negative;
