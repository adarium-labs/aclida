with Harness_Utf16;
with Harness_Win32;
with System;

package body Harness_Launch is

   use type Interfaces.Integer_32;
   use type Interfaces.Unsigned_32;

   Quote      : constant Wide_Character := '"';
   Nul        : constant Wide_Character := Wide_Character'Val (0);
   Chunk_Size : constant := 4_096;

   function To_Text (Text : String) return Wide_String renames Harness_Utf16.To_Text;

   function Module_Path return Wide_String is
      Buffer : Harness_Utf16.Unit_Buffer;
      Length : constant Harness_Win32.DWORD :=
        Harness_Win32.Get_Module_File_Name_W
          (System.Null_Address, Buffer'Address, Harness_Utf16.Max_Units);
   begin
      if Length = 0 or else Length >= Harness_Utf16.Max_Units then
         return To_Text ("");
      end if;

      return Harness_Utf16.To_Wide (Buffer (1 .. Positive (Length)));
   end Module_Path;

   function Child_Command_Line (Tail : Wide_String) return Wide_String is
   begin
      return Quote & Module_Path & Quote & To_Text (" --child ") & Tail;
   end Child_Command_Line;

   function Read_Variable (Name : String) return Wide_String is
      Name_Units : constant Harness_Utf16.Unit_Array :=
        Harness_Utf16.From_Wide (To_Text (Name));
      Buffer     : Harness_Utf16.Unit_Buffer;
      Length     : constant Harness_Win32.DWORD :=
        Harness_Win32.Get_Environment_Variable_W
          (Name_Units'Address, Buffer'Address, Harness_Utf16.Max_Units);
   begin
      if Length = 0 or else Length >= Harness_Utf16.Max_Units then
         return To_Text ("");
      end if;

      return Harness_Utf16.To_Wide (Buffer (1 .. Positive (Length)));
   end Read_Variable;

   procedure Close (Object : Harness_Win32.Handle) is
      Status : constant Harness_Win32.BOOL := Harness_Win32.Close_Handle (Object);
      pragma Unreferenced (Status);
   begin
      null;
   end Close;

   function Run_Child
     (Command_Line      : Wide_String;
      Environment_Value : Wide_String;
      Captured          : out Captured_Output) return Boolean
   is
      --  CreateProcessW may write into its command-line buffer, so the buffer is a variable.
      Line : Harness_Utf16.Unit_Array := Harness_Utf16.From_Wide (Command_Line);

      --  Each entry ends with Nul; From_Wide adds the last NUL, so the block ends with two.
      Environment_Text : constant Wide_String :=
        To_Text ("SystemRoot=") & Read_Variable ("SystemRoot") & Nul
        & To_Text ("PATH=") & Read_Variable ("PATH") & Nul
        & To_Text (Probe_Variable & "=") & Environment_Value & Nul;
      Environment      : constant Harness_Utf16.Unit_Array :=
        Harness_Utf16.From_Wide (Environment_Text);

      Read_End    : aliased Harness_Win32.Handle := System.Null_Address;
      Write_End   : aliased Harness_Win32.Handle := System.Null_Address;
      Attributes  : aliased Harness_Win32.Security_Attributes;
      Startup     : aliased Harness_Win32.Startup_Information;
      Process     : aliased Harness_Win32.Process_Information;
      Exit_Code   : aliased Harness_Win32.DWORD := 0;
      Bytes_Read  : aliased Harness_Win32.DWORD := 0;
      Chunk       : String (1 .. Chunk_Size);
      Count       : Natural;
      Succeeded   : Boolean := True;
   begin
      Captured.Length := 0;
      Captured.Exit_Code := 0;

      --  The record layouts are the x64 ones; refuse to call Win32 with another layout.
      if Harness_Win32.Startup_Information'Size /= 104 * 8
        or else Harness_Win32.Process_Information'Size /= 24 * 8
        or else Harness_Win32.Security_Attributes'Size /= 24 * 8
      then
         return False;
      end if;

      Attributes.Length := Harness_Win32.DWORD (Harness_Win32.Security_Attributes'Size / 8);
      Attributes.Inherit_Handle := Harness_Win32.True_Value;

      if Harness_Win32.Create_Pipe
           (Read_End'Address, Write_End'Address, Attributes'Address, 0) = 0
      then
         return False;
      end if;

      --  The read end stays with the parent: only the write end is inherited by the child.
      if Harness_Win32.Set_Handle_Information
           (Read_End, Harness_Win32.Handle_Flag_Inherit, 0) = 0
      then
         Close (Read_End);
         Close (Write_End);
         return False;
      end if;

      Startup.Structure_Size := Harness_Win32.DWORD (Harness_Win32.Startup_Information'Size / 8);
      Startup.Flags := Harness_Win32.Startf_Use_Std_Handles;
      Startup.Std_Output := Write_End;
      Startup.Std_Error := Write_End;

      if Harness_Win32.Create_Process_W
           (Application_Name   => System.Null_Address,
            Command_Line       => Line'Address,
            Process_Attributes => System.Null_Address,
            Thread_Attributes  => System.Null_Address,
            Inherit_Handles    => Harness_Win32.True_Value,
            Creation_Flags     => Harness_Win32.Create_Unicode_Environment,
            Environment        => Environment'Address,
            Current_Directory  => System.Null_Address,
            Startup_Info       => Startup'Address,
            Process_Info       => Process'Address) = 0
      then
         Close (Read_End);
         Close (Write_End);
         return False;
      end if;

      --  Drop the parent's copy of the write end, so the read end sees end-of-file when the child exits.
      Close (Write_End);

      Reading :
      loop
         Bytes_Read := 0;

         if Harness_Win32.Read_File
              (Read_End, Chunk'Address, Chunk_Size, Bytes_Read'Address, System.Null_Address) = 0
         then
            --  A closed write end is the normal end of the output.
            Succeeded := Harness_Win32.Get_Last_Error = Harness_Win32.Error_Broken_Pipe;
            exit Reading;
         end if;

         exit Reading when Bytes_Read = 0;

         Count := Natural (Bytes_Read);
         if Captured.Length + Count > Max_Output then
            Succeeded := False;
            exit Reading;
         end if;

         Captured.Text (Captured.Length + 1 .. Captured.Length + Count) := Chunk (1 .. Count);
         Captured.Length := Captured.Length + Count;
      end loop Reading;

      if Harness_Win32.Wait_For_Single_Object (Process.Process, Harness_Win32.Infinite_Wait) /= 0 then
         Succeeded := False;
      end if;

      if Harness_Win32.Get_Exit_Code_Process (Process.Process, Exit_Code'Address) = 0 then
         Succeeded := False;
      end if;

      Captured.Exit_Code := Exit_Code;

      Close (Process.Process);
      Close (Process.Thread);
      Close (Read_End);

      return Succeeded;
   end Run_Child;

end Harness_Launch;
