private with Pp_Lib.Hidden;
package Pp_Lib.B4 is
   function F (X : Integer) return Integer;
   function G (X : Integer) return Integer is (Pp_Lib.Hidden.Twice (X));
end Pp_Lib.B4;
