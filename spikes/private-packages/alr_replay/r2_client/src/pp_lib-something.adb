with Pp_Lib.Hidden;
package body Pp_Lib.Something is
   function Peek return Integer is (Pp_Lib.Hidden.Twice (21));
end Pp_Lib.Something;
