package body G_Lib.Gen_Priv is
   function Make (X : T) return Handle is (B => (V => G_Lib.Secret.Plus_One (Integer (X))));
   function Get (H : Handle) return Integer is (H.B.V);
end G_Lib.Gen_Priv;
