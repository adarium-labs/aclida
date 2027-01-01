package body Pp_Lib.Hidden is
   function Make return Secret is (V => 42);
   function Value (S : Secret) return Integer is (S.V);
end Pp_Lib.Hidden;
