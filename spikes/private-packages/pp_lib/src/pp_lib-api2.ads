private with Pp_Lib.Hidden;
package Pp_Lib.Api2 is
   type Handle is private;
   function Create return Handle;
   function Get (H : Handle) return Integer;
private
   type Handle is record S : Pp_Lib.Hidden.Secret; end record;
end Pp_Lib.Api2;
