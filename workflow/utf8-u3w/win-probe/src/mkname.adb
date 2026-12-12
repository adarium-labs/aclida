with Ada.Text_IO;

procedure Mkname is
   F : Ada.Text_IO.File_Type;
   Name : constant String :=
     Character'Val (16#C3#) & Character'Val (16#A9#) & ".txt";  --  UTF-8 bytes of e-acute.txt
begin
   Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, "globdir\" & Name);
   Ada.Text_IO.Close (F);
   Ada.Text_IO.Put_Line ("CREATED " & Name'Length'Image);
end Mkname;
