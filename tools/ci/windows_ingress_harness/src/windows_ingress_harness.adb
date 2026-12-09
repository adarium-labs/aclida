--  Windows ingress transport harness (lot CI-W, decision W1 option A).
--
--  One executable in two modes. Without arguments it is the parent: for every vector of
--  Harness_Vectors it launches this executable through CreateProcessW in child mode, and compares
--  the UTF-16 code units the child reports with the units it sent. Exit status 1 when a vector
--  differs. With the argument --child it is the child (Harness_Probe).

with Ada.Command_Line;
with Ada.Text_IO;
with Harness_Launch;
with Harness_Probe;
with Harness_Utf16;
with Harness_Vectors;
with Interfaces;

procedure Windows_Ingress_Harness is

   use type Interfaces.Unsigned_32;

   Child_Argument : constant String := "--child";
   Line_Feed      : constant Character := Character'Val (10);

   procedure Run_Parent is
      Failures   : Natural := 0;
      Captured   : Harness_Launch.Captured_Output;
      Path_Error : Interfaces.Unsigned_32 := 0;
      Path       : constant Wide_String := Harness_Launch.Module_Path (Path_Error);
   begin
      Ada.Text_IO.Put_Line ("Windows ingress transport: UTF-16 units through CreateProcessW");

      if Path'Length = 0 then
         Ada.Text_IO.Put_Line
           ("KO (module path unavailable, GetLastError=" & Harness_Launch.Decimal (Path_Error) & ")");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;

      for Index in Harness_Vectors.Vector_Index loop
         declare
            Name              : constant String := Harness_Vectors.Name (Index);
            Command_Line      : constant Wide_String :=
              Harness_Launch.Child_Command_Line (Path, Harness_Vectors.Command_Tail (Index));
            Environment_Value : constant Wide_String := Harness_Vectors.Environment_Value (Index);
            Expected          : constant String :=
              "CMD " & Harness_Utf16.Hex_Of (Command_Line) & Line_Feed
              & "ENV " & Harness_Utf16.Hex_Of (Environment_Value) & Line_Feed;
            Launched          : constant Boolean :=
              Harness_Launch.Run_Child (Command_Line, Environment_Value, Captured);
         begin
            if not Launched then
               Failures := Failures + 1;
               Ada.Text_IO.Put_Line
                 (Index'Image & " " & Name & ": KO (" & Harness_Launch.Failure_Text (Captured) & ")");
            else
               declare
                  Actual     : constant String := Captured.Text (1 .. Captured.Length);
                  Difference : constant Natural := Harness_Utf16.First_Difference (Expected, Actual);
               begin
                  if Difference = 0 and then Captured.Exit_Code = 0 then
                     Ada.Text_IO.Put_Line (Index'Image & " " & Name & ": OK");
                  else
                     Failures := Failures + 1;
                     Ada.Text_IO.Put_Line (Index'Image & " " & Name & ": KO");
                     if Difference /= 0 then
                        Ada.Text_IO.Put_Line
                          ("  first difference at hex digit" & Natural'Image (Difference));
                     end if;
                     if Captured.Exit_Code /= 0 then
                        Ada.Text_IO.Put_Line
                          ("  child exit code" & Interfaces.Unsigned_32'Image (Captured.Exit_Code));
                     end if;
                     Ada.Text_IO.Put_Line ("  expected: " & Expected);
                     Ada.Text_IO.Put_Line ("  received: " & Actual);
                  end if;
               end;
            end if;
         end;
      end loop;

      Ada.Text_IO.Put_Line
        ("vectors:" & Harness_Vectors.Vector_Index'Image (Harness_Vectors.Vector_Index'Last)
         & " failed:" & Natural'Image (Failures));

      if Failures > 0 then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end Run_Parent;

begin
   if Ada.Command_Line.Argument_Count >= 1
     and then Ada.Command_Line.Argument (1) = Child_Argument
   then
      Harness_Probe.Report;
   else
      Run_Parent;
   end if;
end Windows_Ingress_Harness;
