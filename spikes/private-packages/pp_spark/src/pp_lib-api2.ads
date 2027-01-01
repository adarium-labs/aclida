private with Pp_Lib.Hidden;
package Pp_Lib.Api2 is
   type Handle is private;
   function Is_Valid (H : Handle) return Boolean;
   function Create return Handle with Post => Is_Valid (Create'Result);
   function Get (H : Handle) return Integer with Pre => Is_Valid (H), Post => Get'Result = 42;
   function Double (X : Integer) return Integer with Pre => X in 0 .. 1000, Post => Double'Result = 2 * X;
private
   type Handle is record S : Pp_Lib.Hidden.Secret; end record;
   function Is_Valid (H : Handle) return Boolean is (Pp_Lib.Hidden.Value (H.S) = 42);
end Pp_Lib.Api2;
