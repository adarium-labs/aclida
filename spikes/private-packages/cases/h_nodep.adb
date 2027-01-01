pragma Restrictions (No_Dependence => Pp_Lib.Internal);
with Pp_Lib.Internal; with Ada.Text_IO;
procedure Main is
begin
   Ada.Text_IO.Put_Line (Pp_Lib.Internal.Answer'Image);
end Main;
