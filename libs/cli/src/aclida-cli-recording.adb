-------------------------------------------------------------------------------
--  Aclida.CLI.Recording - Run State of the Recorded Failures (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-DIAG-009)

package body Aclida.CLI.Recording is

   package Diag renames Aclida.CLI.Diagnostics;

   Last_Sequence : Diag.Sequence_Number := 0;

   Reported_List : Diag.Diagnostic_List := Diag.Empty_List;

   Installed_Setter : Sequence_Setter := null;

   function Take_Sequence return Diag.Sequence_Number is
   begin
      Last_Sequence := Diag.Successor (Last_Sequence);
      return Last_Sequence;
   end Take_Sequence;

   function Reported return Diag.Diagnostic_List
   is (Reported_List);

   procedure Record_Reported (D : Diag.Diagnostic) is
   begin
      Diag.Append_New (Reported_List, D);
   end Record_Reported;

   procedure Clear_Reported is
   begin
      Diag.Clear (Reported_List);
   end Clear_Reported;

   procedure Restore (Saved : Diag.Diagnostic_List) is
   begin
      Reported_List := Saved;
   end Restore;

   procedure Start_Run is
   begin
      Diag.Clear (Reported_List);
      Last_Sequence := 0;
   end Start_Run;

   procedure Install_Sequence_Setter (Setter : Sequence_Setter) is
   begin
      Installed_Setter := Setter;
   end Install_Sequence_Setter;

   procedure Set_Sequence (D : in out Diag.Diagnostic; Number : Diag.Sequence_Number) is
   begin
      --  Structural-coverage exemption.  The installed setter is always set: the body of
      --  Diagnostics installs Apply_Sequence when it is elaborated (pragma Elaborate on
      --  Recording), and no Set_Sequence call runs during elaboration, so the null guard
      --  is defensive.
      pragma
        Annotate
          (Xcov,
           Exempt_On,
           "installed setter is always set: Diagnostics' body installs Apply_Sequence when it is "
             & "elaborated (pragma Elaborate on Recording) and no Set_Sequence call runs during "
             & "elaboration, so the null guard is defensive");
      if Installed_Setter /= null then
         Installed_Setter.all (D, Number);
      end if;
      pragma Annotate (Xcov, Exempt_Off);
   end Set_Sequence;

end Aclida.CLI.Recording;
