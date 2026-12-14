--  Parent side of the Windows ingress harness (lot CI-W): launches this executable in child mode through
--  CreateProcessW, with a UTF-16 command line and a UTF-16 environment block, and captures its output.

with Interfaces;

package Harness_Launch is

   --  Environment variable whose value the child reports (set by the parent in the environment block).
   Probe_Variable : constant String := "ACLIDA_WIN_INGRESS_PROBE";

   Max_Output : constant := 16_384;

   --  The step of Run_Child that failed; Step_None when the child ran and its output fit in Captured.Text.
   type Failure_Step is
     (Step_None,
      Step_Pipe,             --  CreatePipe
      Step_Handle_Flags,     --  SetHandleInformation
      Step_Nul_Input,        --  CreateFileW on the NUL device
      Step_Create_Process,   --  CreateProcessW
      Step_Output_Read,      --  ReadFile, other than the normal end of the output
      Step_Output_Capacity,  --  the child wrote more than Max_Output code units (not a Win32 failure)
      Step_Wait,             --  WaitForSingleObject failed
      Step_Timeout,          --  the child outlived its wait budget; it was terminated (not a Win32 failure)
      Step_Exit_Code);       --  GetExitCodeProcess

   type Captured_Output is record
      Text        : String (1 .. Max_Output);
      Length      : Natural := 0;
      Exit_Code   : Interfaces.Unsigned_32 := 0;
      Failed_Step : Failure_Step := Step_None;
      --  GetLastError read right after the failed Win32 call; 0 for the other steps.
      Last_Error  : Interfaces.Unsigned_32 := 0;
   end record;

   --  Path of this executable as GetModuleFileNameW reports it; empty when the call failed or the path does
   --  not fit. Last_Error is GetLastError right after that call (0 when the path was read).
   function Module_Path (Last_Error : out Interfaces.Unsigned_32) return Wide_String;

   --  Full command line of a child for the given path and tail: "<Path>" --child <Tail>.
   function Child_Command_Line (Path : Wide_String; Tail : Wide_String) return Wide_String;

   --  Decimal image of a value, without leading blanks.
   function Decimal (Value : Interfaces.Unsigned_32) return String;

   --  Text of the failure recorded by the last Run_Child that returned False: the Win32 call name with its
   --  GetLastError, or the layout or capacity detail. Empty when no step failed.
   function Failure_Text (Captured : Captured_Output) return String;

   --  Value of an environment variable of the parent, as code units; empty when it is not set.
   function Read_Variable (Name : String) return Wide_String;

   --  Runs the child with Command_Line (used as is, not parsed) and an environment block holding
   --  SystemRoot, PATH (inherited from the parent) and Probe_Variable set to Environment_Value.
   --  Returns False when the child could not be launched, a Win32 call failed, or the output
   --  does not fit in Captured.Text. Captured holds the child's standard output.
   --  One budget (Child_Timeout_Ms in the body) counts from CreateProcessW and bounds the output reads
   --  and the wait for the exit: past it the child is terminated and Step_Timeout is recorded.
   --  The reads never block: they take only the bytes the pipe already holds.
   function Run_Child
     (Command_Line      : Wide_String;
      Environment_Value : Wide_String;
      Captured          : out Captured_Output) return Boolean;

end Harness_Launch;
