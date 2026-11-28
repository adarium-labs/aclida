--  Negative probe, oracle f: the arena's Clear forgets to free its children
--  (the argument objects) before freeing the table. Expected: a leak message
--  at the deallocation of the table.
package K2.Arenas.Neg_Forget
  with SPARK_Mode
is

   procedure Bad_Clear (A : in out Arena)
   with Global => null, Post => Is_Reclaimed (A);

end K2.Arenas.Neg_Forget;
