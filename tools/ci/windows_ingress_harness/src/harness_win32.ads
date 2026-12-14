--  Minimal Win32 bindings for the UTF-16 transport harness (lot CI-W).
--
--  Only the calls the harness makes are declared. Every subprogram is a foreign import, so the package
--  is kept outside SPARK (SPARK_Mode Off). Stdcall is the Win32 convention; on the x86-64 ABI it is the
--  C calling sequence, so the harness targets x86-64 only. The record layouts are the x64 layouts of the
--  C structures: representation clauses fix every offset and size, so a mismatch is a compile-time error.

with Interfaces;
with System;

package Harness_Win32
  with SPARK_Mode => Off
is

   subtype DWORD is Interfaces.Unsigned_32;
   subtype BOOL is Interfaces.Integer_32;
   subtype WORD is Interfaces.Unsigned_16;
   subtype Handle is System.Address;

   True_Value : constant BOOL := 1;

   Std_Output_Handle          : constant DWORD := 16#FFFF_FFF5#;  --  STD_OUTPUT_HANDLE, (DWORD) -11
   Create_Unicode_Environment : constant DWORD := 16#0000_0400#;
   Startf_Use_Std_Handles     : constant DWORD := 16#0000_0100#;
   Handle_Flag_Inherit        : constant DWORD := 16#0000_0001#;
   Infinite_Wait              : constant DWORD := 16#FFFF_FFFF#;
   Wait_Object_0              : constant DWORD := 0;              --  WAIT_OBJECT_0
   Wait_Timeout               : constant DWORD := 258;            --  WAIT_TIMEOUT
   Error_Broken_Pipe          : constant DWORD := 109;
   Generic_Read               : constant DWORD := 16#8000_0000#;  --  GENERIC_READ
   File_Share_Read            : constant DWORD := 16#0000_0001#;  --  FILE_SHARE_READ
   File_Share_Write           : constant DWORD := 16#0000_0002#;  --  FILE_SHARE_WRITE
   Open_Existing              : constant DWORD := 3;              --  OPEN_EXISTING
   File_Attribute_Normal      : constant DWORD := 16#0000_0080#;  --  FILE_ATTRIBUTE_NORMAL

   --  SECURITY_ATTRIBUTES: 24 bytes on x64.
   type Security_Attributes is record
      Length              : DWORD := 0;
      Security_Descriptor : System.Address := System.Null_Address;
      Inherit_Handle      : BOOL := 0;
   end record
     with Convention => C;

   --  Explicit x64 offsets: without them GNAT may reorder the components and the size is not 24 bytes.
   for Security_Attributes use record
      Length              at 0  range 0 .. 31;
      Security_Descriptor at 8  range 0 .. 63;
      Inherit_Handle      at 16 range 0 .. 31;
   end record;
   for Security_Attributes'Size use 24 * 8;

   --  STARTUPINFOW: 104 bytes on x64.
   type Startup_Information is record
      Structure_Size   : DWORD := 0;
      Reserved         : System.Address := System.Null_Address;
      Desktop          : System.Address := System.Null_Address;
      Title            : System.Address := System.Null_Address;
      X_Position       : DWORD := 0;
      Y_Position       : DWORD := 0;
      X_Size           : DWORD := 0;
      Y_Size           : DWORD := 0;
      X_Count_Chars    : DWORD := 0;
      Y_Count_Chars    : DWORD := 0;
      Fill_Attribute   : DWORD := 0;
      Flags            : DWORD := 0;
      Show_Window      : WORD := 0;
      Reserved_Data_Size : WORD := 0;
      Reserved_Data    : System.Address := System.Null_Address;
      Std_Input        : Handle := System.Null_Address;
      Std_Output       : Handle := System.Null_Address;
      Std_Error        : Handle := System.Null_Address;
   end record
     with Convention => C;

   for Startup_Information use record
      Structure_Size     at 0  range 0 .. 31;
      Reserved           at 8  range 0 .. 63;
      Desktop            at 16 range 0 .. 63;
      Title              at 24 range 0 .. 63;
      X_Position         at 32 range 0 .. 31;
      Y_Position         at 36 range 0 .. 31;
      X_Size             at 40 range 0 .. 31;
      Y_Size             at 44 range 0 .. 31;
      X_Count_Chars      at 48 range 0 .. 31;
      Y_Count_Chars      at 52 range 0 .. 31;
      Fill_Attribute     at 56 range 0 .. 31;
      Flags              at 60 range 0 .. 31;
      Show_Window        at 64 range 0 .. 15;
      Reserved_Data_Size at 66 range 0 .. 15;
      Reserved_Data      at 72 range 0 .. 63;
      Std_Input          at 80 range 0 .. 63;
      Std_Output         at 88 range 0 .. 63;
      Std_Error          at 96 range 0 .. 63;
   end record;
   for Startup_Information'Size use 104 * 8;

   --  PROCESS_INFORMATION: 24 bytes on x64.
   type Process_Information is record
      Process    : Handle := System.Null_Address;
      Thread     : Handle := System.Null_Address;
      Process_Id : DWORD := 0;
      Thread_Id  : DWORD := 0;
   end record
     with Convention => C;

   for Process_Information use record
      Process    at 0  range 0 .. 63;
      Thread     at 8  range 0 .. 63;
      Process_Id at 16 range 0 .. 31;
      Thread_Id  at 20 range 0 .. 31;
   end record;
   for Process_Information'Size use 24 * 8;

   function Get_Command_Line_W return System.Address;
   pragma Import (Stdcall, Get_Command_Line_W, "GetCommandLineW");

   function Get_Environment_Variable_W
     (Name   : System.Address;
      Buffer : System.Address;
      Size   : DWORD) return DWORD;
   pragma Import (Stdcall, Get_Environment_Variable_W, "GetEnvironmentVariableW");

   function Get_Module_File_Name_W
     (Module : System.Address;
      Buffer : System.Address;
      Size   : DWORD) return DWORD;
   pragma Import (Stdcall, Get_Module_File_Name_W, "GetModuleFileNameW");

   function Get_Std_Handle (Kind : DWORD) return Handle;
   pragma Import (Stdcall, Get_Std_Handle, "GetStdHandle");

   --  Returns INVALID_HANDLE_VALUE on failure; the caller tests it.
   function Create_File_W
     (File_Name           : System.Address;
      Desired_Access      : DWORD;
      Share_Mode          : DWORD;
      Security_Attributes : System.Address;
      Creation_Disposition : DWORD;
      Flags_And_Attributes : DWORD;
      Template_File       : System.Address) return Handle;
   pragma Import (Stdcall, Create_File_W, "CreateFileW");

   function Create_Pipe
     (Read_End   : System.Address;
      Write_End  : System.Address;
      Attributes : System.Address;
      Size       : DWORD) return BOOL;
   pragma Import (Stdcall, Create_Pipe, "CreatePipe");

   function Set_Handle_Information
     (Object : Handle;
      Mask   : DWORD;
      Flags  : DWORD) return BOOL;
   pragma Import (Stdcall, Set_Handle_Information, "SetHandleInformation");

   function Create_Process_W
     (Application_Name    : System.Address;
      Command_Line        : System.Address;
      Process_Attributes  : System.Address;
      Thread_Attributes   : System.Address;
      Inherit_Handles     : BOOL;
      Creation_Flags      : DWORD;
      Environment         : System.Address;
      Current_Directory   : System.Address;
      Startup_Info        : System.Address;
      Process_Info        : System.Address) return BOOL;
   pragma Import (Stdcall, Create_Process_W, "CreateProcessW");

   function Read_File
     (File        : Handle;
      Buffer      : System.Address;
      Count       : DWORD;
      Bytes_Read  : System.Address;
      Overlapped  : System.Address) return BOOL;
   pragma Import (Stdcall, Read_File, "ReadFile");

   function Write_File
     (File          : Handle;
      Buffer        : System.Address;
      Count         : DWORD;
      Bytes_Written : System.Address;
      Overlapped    : System.Address) return BOOL;
   pragma Import (Stdcall, Write_File, "WriteFile");

   function Wait_For_Single_Object (Object : Handle; Milliseconds : DWORD) return DWORD;
   pragma Import (Stdcall, Wait_For_Single_Object, "WaitForSingleObject");

   function Terminate_Process (Process : Handle; Exit_Code : DWORD) return BOOL;
   pragma Import (Stdcall, Terminate_Process, "TerminateProcess");

   function Get_Exit_Code_Process (Process : Handle; Exit_Code : System.Address) return BOOL;
   pragma Import (Stdcall, Get_Exit_Code_Process, "GetExitCodeProcess");

   function Close_Handle (Object : Handle) return BOOL;
   pragma Import (Stdcall, Close_Handle, "CloseHandle");

   --  Non-blocking probe of a pipe: reports the bytes available without reading them.
   function Peek_Named_Pipe
     (Pipe            : Handle;
      Buffer          : System.Address;
      Buffer_Size     : DWORD;
      Bytes_Read      : System.Address;
      Total_Available : System.Address;
      Bytes_Left      : System.Address) return BOOL;
   pragma Import (Stdcall, Peek_Named_Pipe, "PeekNamedPipe");

   --  Milliseconds since system start, in 64 bits: a monotonic clock for the child's budget.
   function Get_Tick_Count_64 return Interfaces.Unsigned_64;
   pragma Import (Stdcall, Get_Tick_Count_64, "GetTickCount64");

   function Get_Last_Error return DWORD;
   pragma Import (Stdcall, Get_Last_Error, "GetLastError");

end Harness_Win32;
