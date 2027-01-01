with Pp_Lib.Hidden;
package body Pp_Lib.Tests is
   function Probe return Integer is (Pp_Lib.Hidden.Twice (21));
end Pp_Lib.Tests;
