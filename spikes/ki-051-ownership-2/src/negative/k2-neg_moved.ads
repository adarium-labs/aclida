--  Negative probe, oracle f: a root already transferred is reused. A root on
--  the heap (an application may allocate one) follows SPARK ownership: after
--  Q := P, P is moved and cannot be used. Expected: an ownership error.
with K2.Identities; use K2.Identities;

package K2.Neg_Moved
  with SPARK_Mode
is

   procedure Reuse_Moved_Root
   with Global => (In_Out => Issuer_State), Pre => Last_Issued < MAX_IDENTITY;

end K2.Neg_Moved;
