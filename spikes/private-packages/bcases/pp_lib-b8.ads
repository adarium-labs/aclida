private with Pp_Lib.Hidden.Pub;
package Pp_Lib.B8 is
   function F return Integer;
private
   function F return Integer is (Pp_Lib.Hidden.Pub.P);
end Pp_Lib.B8;
