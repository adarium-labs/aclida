with Pp_Lib.Api; with Pp_Lib.Api2; with Ada.Text_IO;
procedure Main is
   H : constant Pp_Lib.Api2.Handle := Pp_Lib.Api2.Create;
begin
   Ada.Text_IO.Put_Line (Pp_Lib.Api.Hello'Image & Pp_Lib.Api2.Get (H)'Image);
end Main;
