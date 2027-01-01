with G_Lib.Gen_Priv; with Ada.Text_IO;
procedure Main is
   type Small is range 0 .. 100;
   package I is new G_Lib.Gen_Priv (Small);
begin
   Ada.Text_IO.Put_Line (I.Get (I.Make (41))'Image);
end Main;
