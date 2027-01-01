private with G_Lib.Secret;
generic
   type T is range <>;
package G_Lib.Gen_Priv is
   type Handle is private;
   function Make (X : T) return Handle;
   function Get (H : Handle) return Integer;
private
   type Handle is record B : G_Lib.Secret.Box; end record;
end G_Lib.Gen_Priv;
