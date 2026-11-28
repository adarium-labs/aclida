with Ada.Assertions;
with Ada.Text_IO;
with String_Types; use String_Types;
with K2.Arenas; use K2.Arenas;
with K2.Roots;

package body K2.Report
  with SPARK_Mode => Off
is

   package IO renames Ada.Text_IO;

   procedure Show (R : K2.Scenario.Results) is
   begin
      IO.Put_Line
        ("scenario: serve_status="
         & R.Serve_Status'Image
         & " port="
         & R.Port'Image
         & " verbose="
         & R.Verbose'Image
         & " bad_port_status="
         & R.Bad_Status'Image
         & " after_late_declaration="
         & R.After_Add'Image
         & " arena_capacity="
         & R.Capacity'Image
         & " (MAX_ARGUMENTS="
         & MAX_ARGUMENTS'Image
         & ")");
      IO.Put_Line
        ("sizes (bits): Root_Command="
         & K2.Roots.Root_Command'Size'Image
         & " Arena="
         & Arena'Size'Image);
   end Show;

   procedure Runtime_Probes is
      App     : K2.Roots.Root_Command;
      Main    : K2.Roots.Command_Handle;
      Old     : Flag_Handle;
      Fresh   : Flag_Handle;
      Seen    : Boolean := False;
   begin
      K2.Roots.Initialize (App, To_String_Type ("probe"), Main);
      K2.Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Old);
      K2.Roots.Destroy (App);
      begin
         Seen := K2.Roots.Get_Flag (App, Old);
         IO.Put_Line ("stale read after Destroy: NOT rejected (" & Seen'Image & ")");
      exception
         when Ada.Assertions.Assertion_Error =>
            IO.Put_Line ("stale read after Destroy: rejected by the precondition (Assertion_Error)");
      end;
      K2.Roots.Initialize (App, To_String_Type ("probe"), Main);
      K2.Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Fresh);
      begin
         Seen := K2.Roots.Get_Flag (App, Old);
         IO.Put_Line ("old handle after re-Initialize (same slot 1): NOT rejected (" & Seen'Image & ")");
      exception
         when Ada.Assertions.Assertion_Error =>
            IO.Put_Line
              ("old handle after re-Initialize (same slot 1): rejected by the precondition (Assertion_Error)");
      end;
      Seen := K2.Roots.Get_Flag (App, Fresh);
      IO.Put_Line ("fresh handle after re-Initialize: accepted (" & Seen'Image & ")");
      K2.Roots.Destroy (App);
   end Runtime_Probes;

end K2.Report;
