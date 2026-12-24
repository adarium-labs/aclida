-------------------------------------------------------------------------------
--  Aclida_Emergency_Exit_Tests - The exceptional exit of a run (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Scenario: --help with a section renderer that raises Primary_Failure. The
--  exception leaves Generate_Help, then Run_Core (the internal-error
--  diagnostic is written), then Run_With_Argv (the On_Finalize hooks, the
--  secondary report, the translator records), and leaves Run.
--
--  The probe argument raises Probe_Failure once per armed count when the
--  diagnostic completion consults Is_Sensitive. Its arming is set by the
--  renderer (before the primary is written) or by the On_Finalize hook (after).

with Ada.Characters.Latin_1;
with Ada.Exceptions;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Help;
with Aclida.CLI.Hooks;
with Aclida.CLI.I18n;
with Aclida.UTF_8;
with Aclida.CLI.I18n.Call_Sites;

with Aclida_Test_Terminal;

package body Aclida_Emergency_Exit_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Help renames Aclida.CLI.Help;
   package Hks renames Aclida.CLI.Hooks;
   package Occ renames Aclida_Occurrence_Test_Support;
   package Term renames Aclida_Test_Terminal;

   use AUnit.Test_Cases;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   --  The primary defect (raised by the section renderer) and the probe's
   --  own failure: both library level, so Exception_Name is the same on every
   --  run.
   Primary_Failure : exception;
   Probe_Failure   : exception;

   --  Counts and arming, reset by Reset_State.
   Probe_Remaining : Natural := 0;  --  raises still to deliver
   Probe_Raises    : Natural := 0;  --  raises delivered so far
   Renderer_Arm    : Natural := 0;  --  arming set by the renderer before it raises
   Hook_Arm        : Natural := 0;  --  arming set by the On_Finalize hook
   Raise_Primary   : Boolean := False;
   Hook_Error      : Boolean := False;  --  the hook returns Hook_Error
   Record_Pending  : Boolean := False;  --  the hook makes a translator record
   Finalize_Calls  : Natural := 0;
   Observed_Exit   : Integer := 0;

   Fail_Msgid : constant String := "emergency-probe-fail";

   --  A positional argument whose Is_Sensitive raises while armed. Aclida.CLI
   --  consults Is_Sensitive on every argument of the root for every diagnostic
   --  (Completed, Mark_Redacted_Values), so this is a public trigger.
   type Probe_Argument is new Args.Argument with null record;

   overriding
   function Is_Sensitive (Argument_Instance : access Probe_Argument) return Boolean;

   overriding
   function Is_Sensitive (Argument_Instance : access Probe_Argument) return Boolean is
      pragma Unreferenced (Argument_Instance);
   begin
      if Probe_Remaining > 0 then
         Probe_Remaining := Probe_Remaining - 1;
         Probe_Raises := Probe_Raises + 1;
         raise Probe_Failure with "probe";
      end if;
      return False;
   end Is_Sensitive;

   --  Section renderer for Section_Usage: arms the probe, then raises the
   --  primary defect (when asked to).
   function Raising_Section
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      if Raise_Primary then
         Probe_Remaining := Renderer_Arm;
         raise Primary_Failure with "primary";
      end if;
      return Term.Plain (To_String_Type ("usage" & LF));
   end Raising_Section;

   --  On_Finalize hook: observes the exit code, arms the probe, consults the
   --  translator on a msgid it fails on (the record that the drain writes), and
   --  returns Hook_Error or Hook_Continue.
   procedure Finalize_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      Ignored : String_Type;
   begin
      Finalize_Calls := Finalize_Calls + 1;
      Observed_Exit := Ctx.Get_Exit_Code (Context);
      Probe_Remaining := Hook_Arm;
      if Record_Pending then
         Ignored := Aclida.CLI.I18n.Call_Sites.Tr (To_String_Type (Fail_Msgid), "error");
      end if;
      if Hook_Error then
         Result := Hks.Hook_Types.Hook_Error;
      else
         Result := Hks.Hook_Types.Hook_Continue;
      end if;
   end Finalize_Hook;

   --  Translator that fails on one msgid only (the record of the run).
   function Failing_Translation (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Aclida.CLI.I18n.Msgid (Request) = Fail_Msgid then
         raise Constraint_Error with "translation boom";
      end if;
      return Aclida.CLI.I18n.Msgid (Request);
   end Failing_Translation;

   procedure Reset_State is
   begin
      Probe_Remaining := 0;
      Probe_Raises := 0;
      Renderer_Arm := 0;
      Hook_Arm := 0;
      Raise_Primary := False;
      Hook_Error := False;
      Record_Pending := False;
      Finalize_Calls := 0;
      Observed_Exit := 0;
   end Reset_State;

   function Emergency_App (Translate : Boolean) return Root.Root_Command_Access is
      App   : constant Root.Root_Command_Access := Occ.New_App;
      Probe : constant Args.Argument_Access := new Probe_Argument;
   begin
      Root.Clear_Translation_Function (App);
      if Translate then
         Root.Set_Translation_Function (App, Failing_Translation'Access);
      end if;
      Args.Set_Name (Probe.all, "probe");
      Root.Add_Argument (App, Probe);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Finalize_Hook'Access);
      Root.Set_Section_Renderer (App, Help.Section_Usage, Raising_Section'Access);
      return App;
   end Emergency_App;

   procedure Assert_Text (Actual : String; Expected : String; Label : String) is
   begin
      Assert (Actual = Expected, Label & ": expected [" & Expected & "] got [" & Actual & "]");
   end Assert_Text;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   --  The probe fires on the primary diagnostic: the primary is not written,
   --  the On_Finalize hook still runs once with Exit_Internal, and the caller
   --  receives the primary's name and message (llr_7_exit_codes.17).
   procedure Test_Primary_Write_Failure_Keeps_Original (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Emergency_App (Translate => False);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Raised   : Boolean := False;
   begin
      Reset_State;
      Raise_Primary := True;
      Renderer_Arm := 1;
      begin
         declare
            Code : constant Root.Exit_Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
            pragma Unreferenced (Code);
         begin
            null;
         end;
      exception
         when E : Primary_Failure =>
            Raised := True;
            Assert
              (Ada.Exceptions.Exception_Name (E) = Ada.Exceptions.Exception_Name (Primary_Failure'Identity),
               "the caller gets the primary's name");
            Assert (Ada.Exceptions.Exception_Message (E) = "primary", "the caller gets the primary's message");
      end;
      Assert (Raised, "the primary defect must leave Run");
      Assert (Probe_Raises = 1, "the probe fires once, on the primary write; raises:" & Probe_Raises'Image);
      Assert (Finalize_Calls = 1, "On_Finalize runs once; calls:" & Finalize_Calls'Image);
      Assert
        (Observed_Exit = Integer (Root.Exit_Internal), "On_Finalize sees Exit_Internal; got" & Observed_Exit'Image);
      Assert
        (To_UTF_8 (Term.Captured (Err_Sink)) = "",
         "the failed primary write leaves stderr empty; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert (To_UTF_8 (Term.Captured (Out_Sink)) = "", "nothing on stdout");
   end Test_Primary_Write_Failure_Keeps_Original;

   --  On_Finalize returns Hook_Error and arms the probe: the warning for the
   --  hook's error raises inside Run_With_Argv's finalization, the secondary
   --  report names it, and the primary is propagated (llr_7_exit_codes.17).
   procedure Test_Finalize_Failure_Reports_Secondary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Emergency_App (Translate => False);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Raised   : Boolean := False;
   begin
      Reset_State;
      Raise_Primary := True;
      Hook_Error := True;
      Hook_Arm := 1;
      begin
         declare
            Code : constant Root.Exit_Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
            pragma Unreferenced (Code);
         begin
            null;
         end;
      exception
         when E : Primary_Failure =>
            Raised := True;
            Assert (Ada.Exceptions.Exception_Message (E) = "primary", "the caller gets the primary's message");
      end;
      Assert (Raised, "the primary defect must leave Run");
      Assert (Probe_Raises = 1, "the probe fires once, on the warning; raises:" & Probe_Raises'Image);
      Assert (Finalize_Calls = 1, "On_Finalize runs once; calls:" & Finalize_Calls'Image);
      Assert_Text
        (To_UTF_8 (Term.Captured (Err_Sink)),
         "error: "
         & Ada.Exceptions.Exception_Name (Primary_Failure'Identity)
         & ": primary"
         & LF
         & "error: On_Finalize hook failed: "
         & Ada.Exceptions.Exception_Name (Probe_Failure'Identity)
         & ": probe"
         & LF,
         "the primary, then the secondary report naming the finalization failure");
   end Test_Finalize_Failure_Reports_Secondary;

   --  The secondary report itself fails once more: it is abandoned, the
   --  primary is written first and propagated (llr_7_exit_codes.17).
   procedure Test_Secondary_Report_Failure_Is_Abandoned (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Emergency_App (Translate => False);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Raised   : Boolean := False;
   begin
      Reset_State;
      Raise_Primary := True;
      Hook_Error := True;
      Hook_Arm := 2;
      begin
         declare
            Code : constant Root.Exit_Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
            pragma Unreferenced (Code);
         begin
            null;
         end;
      exception
         when E : Primary_Failure =>
            Raised := True;
            Assert (Ada.Exceptions.Exception_Message (E) = "primary", "the caller gets the primary's message");
      end;
      Assert (Raised, "the primary defect must leave Run");
      Assert (Probe_Raises = 2, "the probe fires twice, on the warning and its report; raises:" & Probe_Raises'Image);
      Assert_Text
        (To_UTF_8 (Term.Captured (Err_Sink)),
         "error: " & Ada.Exceptions.Exception_Name (Primary_Failure'Identity) & ": primary" & LF,
         "the primary is written; the abandoned secondary report leaves no line");
   end Test_Secondary_Report_Failure_Is_Abandoned;

   --  A translator record is drained while the primary propagates; the drain
   --  raises, and the primary still leaves the run (llr_7_exit_codes.20).
   procedure Test_Drain_Failure_Keeps_Primary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Emergency_App (Translate => True);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Raised   : Boolean := False;
   begin
      Reset_State;
      Raise_Primary := True;
      Record_Pending := True;
      Hook_Arm := 1;
      begin
         declare
            Code : constant Root.Exit_Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
            pragma Unreferenced (Code);
         begin
            null;
         end;
      exception
         when E : Primary_Failure =>
            Raised := True;
            Assert (Ada.Exceptions.Exception_Message (E) = "primary", "the caller gets the primary's message");
      end;
      Assert (Raised, "the primary defect must leave Run");
      Assert (Probe_Raises = 1, "the probe fires once, on the drain; raises:" & Probe_Raises'Image);
      Assert_Text
        (To_UTF_8 (Term.Captured (Err_Sink)),
         "error: " & Ada.Exceptions.Exception_Name (Primary_Failure'Identity) & ": primary" & LF,
         "the drain that raised writes nothing; the primary is written");
   end Test_Drain_Failure_Keeps_Primary;

   --  No defect on the exceptional path: the translator record is drained
   --  after the primary, as before (llr_7_exit_codes.20).
   procedure Test_Drain_Without_Failure_Writes_Record (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Emergency_App (Translate => True);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Raised   : Boolean := False;
   begin
      Reset_State;
      Raise_Primary := True;
      Record_Pending := True;
      begin
         declare
            Code : constant Root.Exit_Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
            pragma Unreferenced (Code);
         begin
            null;
         end;
      exception
         when E : Primary_Failure =>
            Raised := True;
            Assert (Ada.Exceptions.Exception_Message (E) = "primary", "the caller gets the primary's message");
      end;
      Assert (Raised, "the primary defect must leave Run");
      Assert (Probe_Raises = 0, "the probe is not armed");
      Assert_Text
        (To_UTF_8 (Term.Captured (Err_Sink)),
         "error: "
         & Ada.Exceptions.Exception_Name (Primary_Failure'Identity)
         & ": primary"
         & LF
         & "error: CONSTRAINT_ERROR: translation boom"
         & LF,
         "the record is written after the primary");
   end Test_Drain_Without_Failure_Writes_Record;

   --  Normal return: no handler on the translator-record drain, so a failure
   --  of the drain propagates out of Run (llr_7_exit_codes.20).
   procedure Test_Normal_Return_Drain_Failure_Propagates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Emergency_App (Translate => True);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Raised   : Boolean := False;
   begin
      Reset_State;
      Record_Pending := True;
      Hook_Arm := 1;
      begin
         declare
            Code : constant Root.Exit_Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
            pragma Unreferenced (Code);
         begin
            null;
         end;
      exception
         when E : Probe_Failure =>
            Raised := True;
            Assert (Ada.Exceptions.Exception_Message (E) = "probe", "the caller gets the drain's failure");
      end;
      Assert (Raised, "a drain failure on the normal return must leave Run");
      Assert (Probe_Raises = 1, "the probe fires once, on the drain; raises:" & Probe_Raises'Image);
   end Test_Normal_Return_Drain_Failure_Propagates;

   function Suite_Name return String
   is ("Emergency exit: a defect's report, finalization and drain (llr_7_exit_codes.17, .20)");

   type Emergency_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Emergency_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Emergency_Test);

   overriding
   function Name (T : Emergency_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format (Suite_Name);
   end Name;

   overriding
   procedure Register_Tests (T : in out Emergency_Test) is
   begin
      Add_Routine
        (T,
         (Test_Primary_Write_Failure_Keeps_Original'Access,
          AUnit.Format ("llr_7_exit_codes.17: the primary write fails, the original leaves the run")));
      Add_Routine
        (T,
         (Test_Finalize_Failure_Reports_Secondary'Access,
          AUnit.Format ("llr_7_exit_codes.17: a failing finalization is reported after the primary")));
      Add_Routine
        (T,
         (Test_Secondary_Report_Failure_Is_Abandoned'Access,
          AUnit.Format ("llr_7_exit_codes.17: a failing secondary report is abandoned, the primary wins")));
      Add_Routine
        (T,
         (Test_Drain_Failure_Keeps_Primary'Access,
          AUnit.Format ("llr_7_exit_codes.20: a failing record drain does not replace the primary")));
      Add_Routine
        (T,
         (Test_Drain_Without_Failure_Writes_Record'Access,
          AUnit.Format ("llr_7_exit_codes.20: the translator record is written after the primary")));
      Add_Routine
        (T,
         (Test_Normal_Return_Drain_Failure_Propagates'Access,
          AUnit.Format ("llr_7_exit_codes.20: a failing record drain on a normal return propagates")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Emergency_Test));
      return Result;
   end Suite;

end Aclida_Emergency_Exit_Tests;
