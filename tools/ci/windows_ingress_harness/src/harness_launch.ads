--  Parent side of the Windows ingress harness (lot CI-W): launches this executable in child mode through
--  CreateProcessW, with a UTF-16 command line and a UTF-16 environment block, and captures its output.

with Interfaces;

package Harness_Launch is

   --  Environment variable whose value the child reports (set by the parent in the environment block).
   Probe_Variable : constant String := "ACLIDA_WIN_INGRESS_PROBE";

   Max_Output : constant := 16_384;

   type Captured_Output is record
      Text      : String (1 .. Max_Output);
      Length    : Natural := 0;
      Exit_Code : Interfaces.Unsigned_32 := 0;
   end record;

   --  Full command line of a child for the given tail: "<this executable>" --child <tail>.
   function Child_Command_Line (Tail : Wide_String) return Wide_String;

   --  Value of an environment variable of the parent, as code units; empty when it is not set.
   function Read_Variable (Name : String) return Wide_String;

   --  Runs the child with Command_Line (used as is, not parsed) and an environment block holding
   --  SystemRoot, PATH (inherited from the parent) and Probe_Variable set to Environment_Value.
   --  Returns False when the child could not be launched, a Win32 call failed, or the output
   --  does not fit in Captured.Text. Captured holds the child's standard output.
   function Run_Child
     (Command_Line      : Wide_String;
      Environment_Value : Wide_String;
      Captured          : out Captured_Output) return Boolean;

end Harness_Launch;
