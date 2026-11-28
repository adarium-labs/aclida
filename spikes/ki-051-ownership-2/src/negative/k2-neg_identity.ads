--  Negative probes, oracle a: exhaustion is a precondition, never a wrap.
with K2.Identities; use K2.Identities;

package K2.Neg_Identity
  with SPARK_Mode
is

   --  No knowledge of the issuer: Initialize must be rejected.
   procedure No_Knowledge
   with Global => (In_Out => Issuer_State);

   --  One identity left: the first Initialize is proved, the second rejected.
   procedure Last_Identity
   with Global => (In_Out => Issuer_State), Pre => Last_Issued = MAX_IDENTITY - 1;

   --  Destroy, re-Initialize at the same place: the old handle is rejected.
   procedure Old_Handle_After_Reinit (Seen : out Boolean)
   with Global => (In_Out => Issuer_State), Pre => Last_Issued < MAX_IDENTITY - 2;

   --  The arena is full: a declaration must be rejected.
   procedure Capacity_Unknown
   with Global => (In_Out => Issuer_State), Pre => Last_Issued < MAX_IDENTITY - 1;

end K2.Neg_Identity;
