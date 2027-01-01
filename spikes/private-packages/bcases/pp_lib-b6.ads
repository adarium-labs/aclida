private with Pp_Lib.Hidden;
package Pp_Lib.B6 is
   function F return Integer;
private
   function H (X : Integer) return Integer
     with Pre => Pp_Lib.Hidden.Twice (X) > 0;
   function F return Integer is (1);
end Pp_Lib.B6;
