package body Pp_Lib.Api2 is
   function Create return Handle is (S => Pp_Lib.Hidden.Make);
   function Get (H : Handle) return Integer is (Pp_Lib.Hidden.Value (H.S));
end Pp_Lib.Api2;
