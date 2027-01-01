private package Pp_Lib.Hidden is
   type Secret is private;
   function Make return Secret;
   function Value (S : Secret) return Integer;
   function Twice (X : Integer) return Integer is (2 * X);
private
   type Secret is record V : Integer := 1; end record;
end Pp_Lib.Hidden;
