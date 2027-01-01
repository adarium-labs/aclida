with G_Lib.Helper;
with G_Lib.Secret;
package body G_Lib.Gen is
   function Apply (X : T) return Integer is
     (G_Lib.Secret.Plus_One (G_Lib.Helper.Twice (Integer (X))));
end G_Lib.Gen;
