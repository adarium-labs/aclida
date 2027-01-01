private package Pp_Lib.Hidden is
   type Secret is private;
   function Make return Secret with Post => Value (Make'Result) = 42;
   function Value (S : Secret) return Integer;
   function Twice (X : Integer) return Integer is (2 * X)
     with Pre => X in 0 .. 1000, Post => Twice'Result = 2 * X;
private
   type Secret is record V : Integer := 1; end record;
end Pp_Lib.Hidden;
