--  Negative probe, oracle f: the root's Destroy frees the arena but forgets
--  the handler bindings (owned children). Expected: the postcondition
--  Is_Reclaimed is not proved (so a client could not discharge its own leak
--  check at end of scope).

package K2.Roots.Neg_Forget
  with SPARK_Mode
is

   procedure Bad_Destroy (Root : in out Root_Command)
   with Global => null, Post => not Is_Live (Root) and then Is_Reclaimed (Root);

end K2.Roots.Neg_Forget;
