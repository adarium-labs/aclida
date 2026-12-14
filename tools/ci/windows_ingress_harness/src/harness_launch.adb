with Ada.Strings;
with Ada.Strings.Fixed;
with Harness_Utf16;
with Harness_Win32;
with System;
with System.Storage_Elements;

package body Harness_Launch is

   use type System.Address;
   use type Interfaces.Integer_32;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Unsigned_64;

   Quote      : constant Wide_Character := '"';
   Nul        : constant Wide_Character := Wide_Character'Val (0);
   Chunk_Size : constant := 4_096;

   --  One budget, counted from CreateProcessW (O-CIW-8, O-U3w-21): the reads of the child's output and its
   --  wait for the exit both end at this deadline, so a child that never exits, or whose output pipe stays
   --  open without data, cannot hold the job. Past it the child is terminated, and the termination is awaited
   --  for at most Cleanup_Timeout_Ms before the run fails with Step_Timeout.
   Child_Timeout_Ms   : constant Harness_Win32.DWORD := 120_000;
   Cleanup_Timeout_Ms : constant Harness_Win32.DWORD := 5_000;
   Poll_Step_Ms       : constant Harness_Win32.DWORD := 50;
   Timeout_Exit       : constant Harness_Win32.DWORD := 1;

   function To_Text (Text : String) return Wide_String renames Harness_Utf16.To_Text;

   --  CreateFileW reports failure with INVALID_HANDLE_VALUE (all bits set), not NULL.
   function Is_Open (Object : Harness_Win32.Handle) return Boolean is
     (Object /= System.Null_Address
      and then Interfaces.Unsigned_64 (System.Storage_Elements.To_Integer (Object)) /= 16#FFFF_FFFF_FFFF_FFFF#);

   function Module_Path (Last_Error : out Interfaces.Unsigned_32) return Wide_String is
      Buffer : Harness_Utf16.Unit_Buffer;
      Length : constant Harness_Win32.DWORD :=
        Harness_Win32.Get_Module_File_Name_W
          (System.Null_Address, Buffer'Address, Harness_Utf16.Max_Units);
   begin
      if Length = 0 or else Length >= Harness_Utf16.Max_Units then
         Last_Error := Harness_Win32.Get_Last_Error;
         return To_Text ("");
      end if;

      Last_Error := 0;
      return Harness_Utf16.To_Wide (Buffer (1 .. Positive (Length)));
   end Module_Path;

   function Child_Command_Line (Path : Wide_String; Tail : Wide_String) return Wide_String is
   begin
      return Quote & Path & Quote & To_Text (" --child ") & Tail;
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

--  Decimal image of a value, without leading blanks.
   function Decimal (Value : Interfaces.Unsigned_32) return String is
     (Ada.Strings.Fixed.Trim (Interfaces.Unsigned_32'Image (Value), Ada.Strings.Left));

   function Failure_Text (Captured : Captured_Output) return String is
      Error_Suffix : constant String := ", GetLastError=" & Decimal (Captured.Last_Error);
   begin
      case Captured.Failed_Step is
         when Step_None =>
            return "";
         when Step_Pipe =>
            return "CreatePipe failed" & Error_Suffix;
         when Step_Handle_Flags =>
            return "SetHandleInformation failed" & Error_Suffix;
         when Step_Nul_Input =>
            return "CreateFileW(NUL) failed" & Error_Suffix;
         when Step_Create_Process =>
            return "CreateProcessW failed" & Error_Suffix;
         when Step_Output_Read =>
            return "ReadFile failed" & Error_Suffix;
         when Step_Output_Capacity =>
            return "child output above " & Decimal (Interfaces.Unsigned_32 (Max_Output)) & " code units";
         when Step_Wait =>
            return "WaitForSingleObject failed" & Error_Suffix;
         when Step_Timeout =>
            if Captured.Last_Error = 0 then
               return "child still running after " & Decimal (Child_Timeout_Ms) & " ms: terminated";
            end if;
            return "child still running after " & Decimal (Child_Timeout_Ms)
              & " ms; TerminateProcess failed" & Error_Suffix;
         when Step_Exit_Code =>
            return "GetExitCodeProcess failed" & Error_Suffix;
      end case;
   end Failure_Text;

   --  Milliseconds left before Deadline (GetTickCount64 ticks); 0 once it has passed.
   function Remaining_Ms (Deadline : Interfaces.Unsigned_64) return Harness_Win32.DWORD is
      Now : constant Interfaces.Unsigned_64 := Harness_Win32.Get_Tick_Count_64;
   begin
      if Now >= Deadline then
         return 0;
      end if;
      return Harness_Win32.DWORD (Deadline - Now);
   end Remaining_Ms;

   --  Wait of one poll: at most Poll_Step_Ms, and never past Deadline.
   function Poll_Wait_Ms (Deadline : Interfaces.Unsigned_64) return Harness_Win32.DWORD is
   begin
      return Harness_Win32.DWORD'Min (Remaining_Ms (Deadline), Poll_Step_Ms);
   end Poll_Wait_Ms;

   function Run_Child
     (Command_Line      : Wide_String;
      Environment_Value : Wide_String;
      Captured          : out Captured_Output) return Boolean
   is
      --  CreateProcessW may write into its command-line buffer, so the buffer is a variable.
      Line : Harness_Utf16.Unit_Array := Harness_Utf16.From_Wide (Command_Line);

      --  Each entry ends with Nul; From_Wide adds the last NUL, so the block ends with two.
      --  Win32 requires the block sorted alphabetically by name, case-insensitively, in Unicode order,
      --  without regard to locale (Changing Environment Variables). Sorted by upper-cased name:
      --  ACLIDA_WIN_INGRESS_PROBE < PATH < SYSTEMROOT. Keep this order if a name changes.
      Environment_Text : constant Wide_String :=
        To_Text (Probe_Variable & "=") & Environment_Value & Nul
        & To_Text ("PATH=") & Read_Variable ("PATH") & Nul
        & To_Text ("SystemRoot=") & Read_Variable ("SystemRoot") & Nul;
      Environment      : constant Harness_Utf16.Unit_Array :=
        Harness_Utf16.From_Wide (Environment_Text);

      --  The NUL device as the child's standard input (inheritable, opened for reading).
      Device_Name : constant Harness_Utf16.Unit_Array := Harness_Utf16.From_Wide (To_Text ("NUL"));

      Read_End   : aliased Harness_Win32.Handle := System.Null_Address;
      Write_End  : aliased Harness_Win32.Handle := System.Null_Address;
      Input_End  : Harness_Win32.Handle := System.Null_Address;
      Attributes : aliased Harness_Win32.Security_Attributes;
      Startup    : aliased Harness_Win32.Startup_Information;
      Process    : aliased Harness_Win32.Process_Information;
      Exit_Code  : aliased Harness_Win32.DWORD := 0;
      Bytes_Read : aliased Harness_Win32.DWORD := 0;
      Wait_Code  : Harness_Win32.DWORD := 0;
      Terminated : Harness_Win32.BOOL := 0;
      Chunk      : String (1 .. Chunk_Size);
      Count      : Natural;
      Error      : Harness_Win32.DWORD := 0;
      Succeeded  : Boolean := True;
      Overflow   : Boolean := False;
      Deadline       : Interfaces.Unsigned_64 := 0;
      Got_Bytes      : Boolean := False;
      Pipe_Closed    : Boolean := False;
      Process_Exited : Boolean := False;
      Timed_Out      : Boolean := False;
      Stop           : Boolean := False;   --  a Win32 call failed: the child is terminated, the run fails

      --  Records the first failed step with the GetLastError read right after its call (0 for other steps).
      procedure Fail (Step : Failure_Step; Error_Code : Harness_Win32.DWORD) is
      begin
         if Captured.Failed_Step = Step_None then
            Captured.Failed_Step := Step;
            Captured.Last_Error := Error_Code;
         end if;
      end Fail;

      --  Reads at most one chunk of the bytes the pipe already holds, so ReadFile never blocks. Had_Data
      --  when bytes were stored; Pipe_Closed at the broken pipe (the normal end of the output); Stop on
      --  any other failure, which Fail records.
      procedure Poll_Pipe (Had_Data : out Boolean) is
         Available : aliased Harness_Win32.DWORD := 0;
         Request   : Harness_Win32.DWORD;
      begin
         Had_Data := False;
         if Pipe_Closed then
            return;
         end if;

         if Harness_Win32.Peek_Named_Pipe
              (Read_End, System.Null_Address, 0, System.Null_Address, Available'Address, System.Null_Address) = 0
         then
            Error := Harness_Win32.Get_Last_Error;
            if Error = Harness_Win32.Error_Broken_Pipe then
               Pipe_Closed := True;
            else
               Fail (Step_Output_Read, Error);
               Stop := True;
            end if;
            return;
         end if;

         if Available = 0 then
            return;
         end if;

         Request := Harness_Win32.DWORD'Min (Available, Harness_Win32.DWORD (Chunk_Size));
         Bytes_Read := 0;
         if Harness_Win32.Read_File
              (Read_End, Chunk'Address, Request, Bytes_Read'Address, System.Null_Address) = 0
         then
            Error := Harness_Win32.Get_Last_Error;
            if Error = Harness_Win32.Error_Broken_Pipe then
               Pipe_Closed := True;
            else
               Fail (Step_Output_Read, Error);
               Stop := True;
            end if;
            return;
         end if;

         Count    := Natural (Bytes_Read);
         Had_Data := Count > 0;
         if Overflow or else Captured.Length + Count > Max_Output then
            --  Keep draining without storing: a child blocked on a full pipe would never exit.
            Overflow := True;
         else
            Captured.Text (Captured.Length + 1 .. Captured.Length + Count) := Chunk (1 .. Count);
            Captured.Length := Captured.Length + Count;
         end if;
      end Poll_Pipe;

   begin
      Captured.Length := 0;
      Captured.Exit_Code := 0;
      Captured.Failed_Step := Step_None;
      Captured.Last_Error := 0;

      Attributes.Length := Harness_Win32.DWORD (Harness_Win32.Security_Attributes'Size / 8);
      Attributes.Inherit_Handle := Harness_Win32.True_Value;

      if Harness_Win32.Create_Pipe
           (Read_End'Address, Write_End'Address, Attributes'Address, 0) = 0
      then
         Fail (Step_Pipe, Harness_Win32.Get_Last_Error);
         return False;
      end if;

      --  The read end stays with the parent: only the write end is inherited by the child.
      if Harness_Win32.Set_Handle_Information
           (Read_End, Harness_Win32.Handle_Flag_Inherit, 0) = 0
      then
         Fail (Step_Handle_Flags, Harness_Win32.Get_Last_Error);
         Close (Read_End);
         Close (Write_End);
         return False;
      end if;

      --  STARTF_USESTDHANDLES makes every standard handle the child gets come from Startup, so standard
      --  input must be a valid inheritable handle too: a NULL handle is not one. Attributes is inheritable.
      Input_End := Harness_Win32.Create_File_W
        (Device_Name'Address,
         Harness_Win32.Generic_Read,
         Harness_Win32.File_Share_Read or Harness_Win32.File_Share_Write,
         Attributes'Address,
         Harness_Win32.Open_Existing,
         Harness_Win32.File_Attribute_Normal,
         System.Null_Address);

      if not Is_Open (Input_End) then
         Fail (Step_Nul_Input, Harness_Win32.Get_Last_Error);
         Close (Read_End);
         Close (Write_End);
         return False;
      end if;

      Startup.Structure_Size := Harness_Win32.DWORD (Harness_Win32.Startup_Information'Size / 8);
      Startup.Flags := Harness_Win32.Startf_Use_Std_Handles;
      Startup.Std_Input := Input_End;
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
         Fail (Step_Create_Process, Harness_Win32.Get_Last_Error);
         Close (Input_End);
         Close (Read_End);
         Close (Write_End);
         return False;
      end if;

      --  Drop the parent's copies of the child's ends, so the read end sees end-of-file when the child exits.
      Close (Input_End);
      Close (Write_End);

      --  The child's one budget, started right after CreateProcessW: its output reads and its wait for the exit
      --  both end at this deadline (O-U3w-21).
      Deadline := Harness_Win32.Get_Tick_Count_64 + Interfaces.Unsigned_64 (Child_Timeout_Ms);

      Pumping :
      loop
         if Remaining_Ms (Deadline) = 0 then
            Timed_Out := True;
            exit Pumping;
         end if;

         Poll_Pipe (Got_Bytes);
         exit Pumping when Stop;

         if not Got_Bytes then
            --  Nothing left in the pipe. The child having exited ends the run; a pipe still held open by a
            --  descendant does not keep it waiting past the deadline.
            exit Pumping when Process_Exited;

            Wait_Code := Harness_Win32.Wait_For_Single_Object (Process.Process, Poll_Wait_Ms (Deadline));
            if Wait_Code = Harness_Win32.Wait_Object_0 then
               Process_Exited := True;
            elsif Wait_Code /= Harness_Win32.Wait_Timeout then
               Fail (Step_Wait, Harness_Win32.Get_Last_Error);
               Stop := True;
               exit Pumping;
            end if;
         end if;
      end loop Pumping;

      if Timed_Out or Stop then
         --  TerminateProcess is asynchronous: the exit is awaited before the handles are closed.
         Terminated := Harness_Win32.Terminate_Process (Process.Process, Timeout_Exit);
         if Timed_Out then
            if Terminated = 0 then
               Fail (Step_Timeout, Harness_Win32.Get_Last_Error);
            else
               Fail (Step_Timeout, 0);
            end if;
         end if;

         if Harness_Win32.Wait_For_Single_Object (Process.Process, Cleanup_Timeout_Ms)
           /= Harness_Win32.Wait_Object_0
         then
            Fail (Step_Timeout, 0);
         end if;
      end if;

      if Overflow then
         Fail (Step_Output_Capacity, 0);
      end if;

      Succeeded := not (Timed_Out or Stop or Overflow);

      if Harness_Win32.Get_Exit_Code_Process (Process.Process, Exit_Code'Address) = 0 then
         Fail (Step_Exit_Code, Harness_Win32.Get_Last_Error);
         Succeeded := False;
      end if;

      Captured.Exit_Code := Exit_Code;

      Close (Process.Process);
      Close (Process.Thread);
      Close (Read_End);

      return Succeeded;
   end Run_Child;

end Harness_Launch;
