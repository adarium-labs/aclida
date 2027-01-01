with Pp_Lib.Hidden;
with Pp_Lib.Internal;
package body Pp_Lib.Api is
   function Hello return Integer is (Pp_Lib.Hidden.Value (Pp_Lib.Hidden.Make) + Pp_Lib.Internal.Answer);
end Pp_Lib.Api;
