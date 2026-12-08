with Ada.Command_Line;
with Harness_Launch;
with Harness_Utf16;
with Harness_Win32;
with Interfaces;
with System;
with System.Address_To_Access_Conversions;

package body Harness_Probe is

   use type Harness_Utf16.Unit;
   use type Interfaces.Integer_32;
   use type Interfaces.Unsigned_32;

   package Buffer_Access is new System.Address_To_Access_Conversions (Harness_Utf16.Unit_Buffer);

   Line_Feed : constant Character := Character'Val (10);

   --  The NUL-terminated code units at Address, without the terminator, at most Max_Units of them.
   function Units_At (Address : System.Address) return Harness_Utf16.Unit_Array is
      Buffer : constant Buffer_Access.Object_Pointer := Buffer_Access.To_Pointer (Address);
      Length : Natural := 0;
   begin
      while Length < Harness_Utf16.Max_Units and then Buffer (Length + 1) /= 0 loop
         Length := Length + 1;
      end loop;

      return Buffer (1 .. Length);
   end Units_At;

   procedure Report is
      Name_Units   : constant Harness_Utf16.Unit_Array :=
        Harness_Utf16.From_Wide (Harness_Utf16.To_Text (Harness_Launch.Probe_Variable));
      Value_Buffer : Harness_Utf16.Unit_Buffer;
      Value_Length : Natural := 0;
      Length       : constant Harness_Win32.DWORD :=
        Harness_Win32.Get_Environment_Variable_W
          (Name_Units'Address, Value_Buffer'Address, Harness_Utf16.Max_Units);
      Written      : aliased Harness_Win32.DWORD := 0;
   begin
      if Length > 0 and then Length < Harness_Utf16.Max_Units then
         Value_Length := Natural (Length);
      end if;

      declare
         Text   : constant String :=
           "CMD " & Harness_Utf16.To_Hex (Units_At (Harness_Win32.Get_Command_Line_W)) & Line_Feed
           & "ENV " & Harness_Utf16.To_Hex (Value_Buffer (1 .. Value_Length)) & Line_Feed;
         Status : constant Harness_Win32.BOOL :=
           Harness_Win32.Write_File
             (Harness_Win32.Get_Std_Handle (Harness_Win32.Std_Output_Handle),
              Text'Address,
              Harness_Win32.DWORD (Text'Length),
              Written'Address,
              System.Null_Address);
      begin
         if Status = 0 then
            Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         end if;
      end;
   end Report;

end Harness_Probe;
