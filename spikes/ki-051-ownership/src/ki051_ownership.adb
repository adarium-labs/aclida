--  KI-051 spike main (SPARK Off: I/O and an exception handler). Runs the
--  proved scenario, then shows that a stale handle is a checked precondition
--  failure at run time (-gnata), not a dangling access.
with Ada.Assertions;
with Ada.Text_IO;
with String_Types; use String_Types;
with Ki051.Roots;
with Ki051.Scenario;

procedure Ki051_Ownership is

   package IO renames Ada.Text_IO;

   Verbose_Set, Force_Set, Output_Set, Rules_Ok : Boolean;

   procedure Stale_Read is
      App     : Ki051.Roots.Root_Command;
      Main    : Ki051.Roots.Command_Handle;
      Verbose : Ki051.Roots.Flag_Handle;
      Seen    : Boolean := False;
   begin
      Ki051.Roots.Initialize (App, To_String_Type ("stale"), Main);
      Ki051.Roots.Add_Flag (App, Main, To_String_Type ("verbose"), Verbose);
      Ki051.Roots.Destroy (App);
      begin
         Seen := Ki051.Roots.Get_Flag (App, Verbose);
         IO.Put_Line ("stale read: NOT rejected (value " & Boolean'Image (Seen) & ")");
      exception
         when Ada.Assertions.Assertion_Error =>
            IO.Put_Line ("stale read: rejected by the precondition (Assertion_Error)");
      end;
   end Stale_Read;

begin
   Ki051.Scenario.Run (Verbose_Set, Force_Set, Output_Set, Rules_Ok);
   IO.Put_Line
     ("scenario: verbose="
      & Boolean'Image (Verbose_Set)
      & " force="
      & Boolean'Image (Force_Set)
      & " output="
      & Boolean'Image (Output_Set)
      & " rules_hold="
      & Boolean'Image (Rules_Ok));
   Stale_Read;
end Ki051_Ownership;
