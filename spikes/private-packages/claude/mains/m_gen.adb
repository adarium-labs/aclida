with G_Lib.Gen; with Ada.Text_IO;
procedure Main is
   type Small is range 0 .. 100;
   package I is new G_Lib.Gen (Small);
begin
   Ada.Text_IO.Put_Line (I.Apply (20)'Image);
end Main;
