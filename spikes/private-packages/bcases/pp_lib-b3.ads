private with Pp_Lib.Hidden;
package Pp_Lib.B3 is
   function F return Integer;
private
   Y : constant Integer := Pp_Lib.Hidden.Twice (1);
   function F return Integer is (Y);
end Pp_Lib.B3;
