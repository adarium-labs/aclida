private with Pp_Lib.Hidden;
package Pp_Lib.B5 is
   function F (X : Integer) return Integer
     with Pre => Pp_Lib.Hidden.Twice (X) > 0;
end Pp_Lib.B5;
