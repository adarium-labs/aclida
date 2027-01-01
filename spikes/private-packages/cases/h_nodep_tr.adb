pragma Restrictions (No_Dependence => Pp_Lib.Internal);
with Pp_Lib.Api; with Ada.Text_IO;
procedure Main is
begin
   Ada.Text_IO.Put_Line (Pp_Lib.Api.Hello'Image);
end Main;
