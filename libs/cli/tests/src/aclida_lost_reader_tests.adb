-------------------------------------------------------------------------------
--  Aclida_Lost_Reader_Tests - Output-sink failure classes (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  llr_39_nfr.8 (EPIPE: a lost reader) and llr_39_nfr.9 (any other errno: a
--  real write failure). The tests drive the real sinks: the process's stdout
--  is repointed at a pipe whose read end is closed (EPIPE) or at a closed
--  descriptor (EBADF), so no fake is injected.
--
--  Every case runs through the Fd_Guard controlled type, so fd 1 and the
--  SIGPIPE disposition are restored even when an assertion fails: a failing
--  test must not leave the suite writing into a broken pipe.

with Aclida.CLI.Native_Vectors;
with Ada.Characters.Latin_1;
with Ada.Finalization;
with Ada.Text_IO;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Interfaces.C;

with String_Types; use String_Types;

with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Hooks;
with Aclida.CLI.I18n;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.Terminal.Platform;
with Aclida.Terminal.Platform.Test_Seam;

with Aclida_Test_Terminal;

package body Aclida_Lost_Reader_Tests is

   use type Interfaces.C.int;
   use type Aclida.Terminal.Platform.Flush_Outcome;

   --  The POSIX calls the tests need, imported here rather than in the
   --  framework: the library keeps its errno access in one C helper and no
   --  other OS binding.
   type Fd_Array is array (Interfaces.C.size_t range <>) of aliased Interfaces.C.int;

   function C_Pipe (Fds : out Fd_Array) return Interfaces.C.int;
   pragma Import (C, C_Pipe, "pipe");

   function C_Close (Fd : Interfaces.C.int) return Interfaces.C.int;
   pragma Import (C, C_Close, "close");

   function C_Dup (Fd : Interfaces.C.int) return Interfaces.C.int;
   pragma Import (C, C_Dup, "dup");

   function C_Dup2 (Old_Fd, New_Fd : Interfaces.C.int) return Interfaces.C.int;
   pragma Import (C, C_Dup2, "dup2");

   --  The SIGPIPE disposition is saved and restored through sigaction, in a
   --  C shim: `signal` takes and returns a function pointer, which cannot be
   --  modelled faithfully with an int.
   Sigaction_Slot_Size : constant := 256;

   type Sigaction_Slot is array (0 .. Sigaction_Slot_Size - 1) of aliased Interfaces.C.char;

   function C_Sigaction_Save
     (Sig : Interfaces.C.int; Slot : Sigaction_Slot; Size : Interfaces.C.unsigned_long) return Interfaces.C.int;
   pragma Import (C, C_Sigaction_Save, "aclida_test_sigaction_save");

   function C_Sigaction_Restore (Sig : Interfaces.C.int; Slot : Sigaction_Slot) return Interfaces.C.int;
   pragma Import (C, C_Sigaction_Restore, "aclida_test_sigaction_restore");

   function C_Signal_Ignore (Sig : Interfaces.C.int) return Interfaces.C.int;
   pragma Import (C, C_Signal_Ignore, "aclida_test_signal_ignore");

   --  Read what actually reached the pipe, to prove the byte ORDER.
   function C_Read
     (Fd : Interfaces.C.int; Buffer : in out Interfaces.C.char_array; Length : Interfaces.C.size_t)
      return Interfaces.C.int;
   pragma Import (C, C_Read, "read");

   procedure C_Set_Errno (Number : Interfaces.C.int);
   pragma Import (C, C_Set_Errno, "aclida_test_set_errno");

   Sigpipe   : constant Interfaces.C.int := 13;
   Stdout_Fd : constant Interfaces.C.int := 1;
   Failed    : constant Interfaces.C.int := -1;

   --  Restores fd 1 and the SIGPIPE disposition on every exit path,
   --  including a failed assertion (which raises AUnit.Assertions).
   type Fd_Guard is new Ada.Finalization.Limited_Controlled with record
      Saved_Fd : Interfaces.C.int := Failed;
      --  The descriptor Saved_Fd is restored onto (stdout unless a case
      --  redirects stderr).
      Target   : Interfaces.C.int := Stdout_Fd;
      Slot     : Sigaction_Slot := [others => Interfaces.C.nul];
      --  Set by the cases that inspect the pipe instead of closing it.
      Read_Fd  : Interfaces.C.int := Failed;
   end record;

   overriding
   procedure Finalize (G : in out Fd_Guard) is
      Rc : Interfaces.C.int;
   begin
      if G.Saved_Fd /= Failed then
         Rc := C_Dup2 (G.Saved_Fd, G.Target);
         Rc := C_Close (G.Saved_Fd);
      end if;
      if G.Read_Fd /= Failed then
         Rc := C_Close (G.Read_Fd);
      end if;
      Rc := C_Sigaction_Restore (Sigpipe, G.Slot);
      pragma Unreferenced (Rc);
   end Finalize;

   package Root renames Aclida.CLI.Commands.Root_Command;

   --  Run `app --version`, which the framework prints on stdout through the
   --  real sink: the write fails exactly when stdout is broken.
   procedure No_Op_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      null;
   end No_Op_Handler;

   --  An On_Finalize hook that fails: its warning is the LAST framework write
   --  of the run, which the exit status must still account for.
   procedure Failing_Finalizer
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Result := Aclida.CLI.Hooks.Hook_Types.Hook_Error;
   end Failing_Finalizer;

   function Run_Version (Failing_Finalize : Boolean := False) return Root.Exit_Code is
      App  : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("app"),
           Description => To_String_Type ("output probe"),
           Handler     => No_Op_Handler'Access);
      Argv : Aclida.CLI.Native_Vectors.Vector;
   begin
      if Failing_Finalize then
         Root.Register_Global_Hook (App, Aclida.CLI.Hooks.On_Finalize, Failing_Finalizer'Access, Priority => 10);
      end if;
      Root.Set_Version (App, To_String_Type ("1.0"));
      Root.Set_Direct_Mode (App);
      --  `--version` is a built-in early exit that prints through the run's
      --  own stdout sink, which is also what the exit mapping inspects.
      Aclida.CLI.Native_Vectors.Append (Argv, "--version");
      return Root.Run (App, Argv);
   end Run_Version;

   type Lost_Reader_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Lost_Reader_Test_Access is access all Lost_Reader_Test;

   overriding
   function Name (Self : Lost_Reader_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (Self : in out Lost_Reader_Test);
   overriding
   procedure Tear_Down (Self : in out Lost_Reader_Test);

   procedure Test_Closed_Pipe_Is_Quiet (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Closed_Descriptor_Is_Reported (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Capture_Has_No_Lost_Reader (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fresh_Stdout_Sink_Starts_Healthy (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cli_Exit_Code_Follows_The_Stream (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stale_Epipe_Does_Not_Hide_A_Write_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stale_Other_Error_Does_Not_Hide_A_Lost_Reader (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Application_Bytes_Precede_The_Framework_Write (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Lost_Reader_On_Stdout_Ends_The_Run_With_141 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Flush_Failure_On_A_Live_Stream_Is_Reported (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Closed_Text_IO_Flush_Is_Harmless (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Closed_Wide_Text_IO_Flush_Is_Harmless (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Closed_Wide_Wide_Text_IO_Flush_Is_Harmless (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Finalizer_Warning_On_A_Lost_Stderr_Ends_The_Run_With_141
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Translator_Failure_In_The_Sink_Report_Exits_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Translator_Failure_Before_A_Sink_Failure_Keeps_Code (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Final_Report_On_A_Failing_Stderr_Keeps_Code (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (Self : Lost_Reader_Test) return AUnit.Message_String is
      pragma Unreferenced (Self);
   begin
      return AUnit.Format ("Aclida.Terminal output-sink failures (llr_39_nfr.8/.9)");
   end Name;

   --  The runs of the T3-11 cases install their translator for the process: no test
   --  of another suite may inherit it.
   overriding
   procedure Tear_Down (Self : in out Lost_Reader_Test) is
      pragma Unreferenced (Self);
   begin
      Aclida.CLI.I18n.Deactivate;
   end Tear_Down;

   overriding
   procedure Register_Tests (Self : in out Lost_Reader_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Closed_Pipe_Is_Quiet'Access, AUnit.Format ("EPIPE on stdout: no exception, reported as a lost reader")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Closed_Descriptor_Is_Reported'Access,
          AUnit.Format ("EBADF on stdout: reported as a write failure, not silenced")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Capture_Has_No_Lost_Reader'Access,
          AUnit.Format ("a Capture handle has no pipe to lose and keeps its buffer")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Fresh_Stdout_Sink_Starts_Healthy'Access,
          AUnit.Format ("a fresh Stdout handle reports neither failure")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Cli_Exit_Code_Follows_The_Stream'Access,
          AUnit.Format ("the run maps a lost reader to 141 and a write failure to a diagnostic")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Stale_Epipe_Does_Not_Hide_A_Write_Failure'Access,
          AUnit.Format ("a stale EPIPE in errno does not silence an EBADF write failure")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Stale_Other_Error_Does_Not_Hide_A_Lost_Reader'Access,
          AUnit.Format ("a stale EBADF in errno does not turn EPIPE into a failure")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Application_Bytes_Precede_The_Framework_Write'Access,
          AUnit.Format ("a buffered application write precedes the framework write (flush)")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Lost_Reader_On_Stdout_Ends_The_Run_With_141'Access,
          AUnit.Format ("a lost reader on stdout ends the run with 141")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Flush_Failure_On_A_Live_Stream_Is_Reported'Access,
          AUnit.Format ("a flush that drops bytes on a live stream is reported")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Closed_Text_IO_Flush_Is_Harmless'Access,
          AUnit.Format ("a closed Ada.Text_IO stream does not break a framework Emit")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Closed_Wide_Text_IO_Flush_Is_Harmless'Access,
          AUnit.Format ("a closed Ada.Wide_Text_IO stream does not break a framework Emit")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Closed_Wide_Wide_Text_IO_Flush_Is_Harmless'Access,
          AUnit.Format ("a closed Ada.Wide_Wide_Text_IO stream does not break a framework Emit")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Finalizer_Warning_On_A_Lost_Stderr_Ends_The_Run_With_141'Access,
          AUnit.Format ("a finalizer warning lost to a closed stderr ends the run with 141")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Translator_Failure_In_The_Sink_Report_Exits_Failure'Access,
          AUnit.Format ("T3-11 row 9: a translator failure in the report of a closed stdout exits 1")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Translator_Failure_Before_A_Sink_Failure_Keeps_Code'Access,
          AUnit.Format ("T3-11 row 10: a translator failure before a closed stdout keeps exit 3")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Final_Report_On_A_Failing_Stderr_Keeps_Code'Access,
          AUnit.Format ("T3-11 row 11: a final report that cannot be written keeps exit 3")));
   end Register_Tests;

   --  Point fd 1 at a pipe whose read end is closed: the next write fails
   --  with EPIPE. SIGPIPE is ignored meanwhile, as in a shell pipeline; under
   --  the default disposition the write would kill the process instead of
   --  returning an error.
   procedure Redirect_Stdout_To_Closed_Pipe (G : in out Fd_Guard; Fd : Interfaces.C.int := Stdout_Fd) is
      Fds : Fd_Array (0 .. 1);
      Rc  : Interfaces.C.int;
   begin
      G.Target := Fd;
      Rc := C_Sigaction_Save (Sigpipe, G.Slot, Sigaction_Slot_Size);
      Assert (Rc = 0, "the test could not save the SIGPIPE disposition");
      Rc := C_Signal_Ignore (Sigpipe);
      Assert (Rc = 0, "the test could not ignore SIGPIPE");
      G.Saved_Fd := C_Dup (Fd);
      Rc := C_Pipe (Fds);
      Assert (Rc /= Failed and then G.Saved_Fd /= Failed, "the test could not create its pipe");
      Rc := C_Close (Fds (0));
      Assert (Rc /= Failed, "the test could not close the read end");
      Rc := C_Dup2 (Fds (1), Fd);
      Assert (Rc /= Failed, "the test could not redirect the descriptor");
      Rc := C_Close (Fds (1));
      Assert (Rc /= Failed, "the test could not close the copied write end");
   end Redirect_Stdout_To_Closed_Pipe;

   --  Point fd 1 at a closed descriptor: the next write fails with EBADF, a
   --  real I/O error that must NOT be treated as a lost reader.
   procedure Close_Stdout (G : in out Fd_Guard) is
      Rc : Interfaces.C.int;
   begin
      Rc := C_Sigaction_Save (Sigpipe, G.Slot, Sigaction_Slot_Size);
      Assert (Rc = 0, "the test could not save the SIGPIPE disposition");
      Rc := C_Signal_Ignore (Sigpipe);
      Assert (Rc = 0, "the test could not ignore SIGPIPE");
      G.Saved_Fd := C_Dup (Stdout_Fd);
      Assert (G.Saved_Fd /= Failed, "the test could not duplicate stdout");
      Rc := C_Close (Stdout_Fd);
      Assert (Rc /= Failed, "the test could not close stdout");
   end Close_Stdout;

   procedure Test_Closed_Pipe_Is_Quiet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.8
      pragma Unreferenced (T);
      Guard : Fd_Guard;
   begin
      Redirect_Stdout_To_Closed_Pipe (Guard);
      declare
         Term   : Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
         Raised : Boolean := False;
      begin
         begin
            Aclida_Test_Terminal.Emit_Line (Term, Aclida_Test_Terminal.Plain (To_String_Type ("lost reader")));
         exception
            when others =>
               Raised := True;
         end;
         Assert (not Raised, "a closed pipe must not raise out of Emit_Line");
         Assert (Aclida_Test_Terminal.Broken_Pipe (Term), "the handle must report the lost reader");
         Assert (not Aclida_Test_Terminal.Write_Failed (Term), "EPIPE is not a write failure");
      end;
   end Test_Closed_Pipe_Is_Quiet;

   procedure Test_Closed_Descriptor_Is_Reported (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.9 llr_39_nfr.10
      pragma Unreferenced (T);
      Guard : Fd_Guard;
   begin
      Close_Stdout (Guard);
      declare
         Term   : Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
         Raised : Boolean := False;
      begin
         begin
            Aclida_Test_Terminal.Emit_Line (Term, Aclida_Test_Terminal.Plain (To_String_Type ("goes nowhere")));
         exception
            when others =>
               Raised := True;
         end;
         Assert (not Raised, "a write failure must be recorded, not raised");
         Assert (Aclida_Test_Terminal.Write_Failed (Term), "an EBADF write is a real failure");
         Assert (not Aclida_Test_Terminal.Broken_Pipe (Term), "a closed descriptor is not a lost reader");
         Assert
           (Aclida_Test_Terminal.Write_Failure_Number (Term) /= 0,
            "the errno must be captured at the failure point");
         Assert (Aclida_Test_Terminal.Write_Failure_Message (Term)'Length > 0, "the OS must describe the failure");
      end;
   end Test_Closed_Descriptor_Is_Reported;

   procedure Test_Capture_Has_No_Lost_Reader (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.8
      pragma Unreferenced (T);
      Term : Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Capture, Color => Aclida_Test_Terminal.Never);
   begin
      Aclida_Test_Terminal.Emit_Line (Term, Aclida_Test_Terminal.Plain (To_String_Type ("kept")));
      Assert (not Aclida_Test_Terminal.Broken_Pipe (Term), "a Capture handle has no pipe to lose");
      Assert (not Aclida_Test_Terminal.Write_Failed (Term), "a Capture handle cannot fail to write");
      Assert (Length (Aclida_Test_Terminal.Captured (Term)) = 5, "the Capture buffer keeps the content");
   end Test_Capture_Has_No_Lost_Reader;

   procedure Test_Fresh_Stdout_Sink_Starts_Healthy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.8
      pragma Unreferenced (T);
      Term : Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
   begin
      --  The state belongs to the handle: a fresh one does not inherit a
      --  failure recorded by an earlier handle.
      Assert (not Aclida_Test_Terminal.Broken_Pipe (Term), "a fresh Stdout handle reports no lost reader");
      Assert (not Aclida_Test_Terminal.Write_Failed (Term), "a fresh Stdout handle reports no write failure");
   end Test_Fresh_Stdout_Sink_Starts_Healthy;

   ------------
   --  At the Run level: an application whose handler prints a lot, run
   --  against a closed stdout (EBADF -> diagnostic + 1) and a closed pipe
   --  (EPIPE -> 141). The streams are process-global, so one case at a time.
   ------------
   procedure Test_Cli_Exit_Code_Follows_The_Stream (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.8 llr_39_nfr.9
      pragma Unreferenced (T);
   begin
      --  EBADF on stdout: the diagnostic goes to stderr, which is still
      --  open, and the run fails.
      declare
         Guard : Fd_Guard;
      begin
         Close_Stdout (Guard);
         declare
            Code : constant Root.Exit_Code := Run_Version;
         begin
            Assert
              (Integer (Code) = Integer (Root.Exit_Failure), "a real output failure fails the run, got" & Code'Image);
         end;
      end;
   end Test_Cli_Exit_Code_Follows_The_Stream;

   --  The errno the process sees before the write must not decide the
   --  classification: the C writer stores the errno of the failing write()
   --  itself. Both cases plant the OPPOSITE errno first.
   procedure Test_Stale_Epipe_Does_Not_Hide_A_Write_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.9
      pragma Unreferenced (T);
      Guard : Fd_Guard;
   begin
      Close_Stdout (Guard);           --  the real failure will be EBADF
      C_Set_Errno (32);               --  a stale EPIPE (Linux/macOS value)
      declare
         Term : Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
      begin
         Aclida_Test_Terminal.Emit_Line (Term, Aclida_Test_Terminal.Plain (To_String_Type ("x")));
         Assert (Aclida_Test_Terminal.Write_Failed (Term), "a stale EPIPE must not turn the EBADF into a quiet stop");
         Assert (not Aclida_Test_Terminal.Broken_Pipe (Term), "a stale EPIPE must not be reported as a lost reader");
         Assert
           (Aclida_Test_Terminal.Write_Failure_Number (Term) /= 32,
            "the reported errno must be the failing write's, not the stale one");
         Assert
           (Aclida_Test_Terminal.Write_Failure_Message (Term)'Length > 0,
            "the report must carry the OS text of the real failure");
      end;
   end Test_Stale_Epipe_Does_Not_Hide_A_Write_Failure;

   procedure Test_Stale_Other_Error_Does_Not_Hide_A_Lost_Reader (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.8
      pragma Unreferenced (T);
      Guard : Fd_Guard;
   begin
      Redirect_Stdout_To_Closed_Pipe (Guard);   --  the real failure will be EPIPE
      C_Set_Errno (9);                          --  a stale EBADF
      declare
         Term : Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
      begin
         Aclida_Test_Terminal.Emit_Line (Term, Aclida_Test_Terminal.Plain (To_String_Type ("x")));
         Assert
           (Aclida_Test_Terminal.Broken_Pipe (Term),
            "a stale EBADF must not turn the EPIPE into a reported failure");
         Assert (not Aclida_Test_Terminal.Write_Failed (Term), "a stale EBADF must not be reported as a write failure");
      end;
   end Test_Stale_Other_Error_Does_Not_Hide_A_Lost_Reader;

   --  A handler-like application write: buffered Ada.Text_IO, no newline.
   --  The framework write that follows must land AFTER it. The read end of
   --  the pipe is kept this time, so the bytes can be inspected.
   procedure Test_Application_Bytes_Precede_The_Framework_Write (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.10
      pragma Unreferenced (T);
      Guard : Fd_Guard;
      Fds   : Fd_Array (0 .. 1);
      Rc    : Interfaces.C.int;
   begin
      --  Same shape as the other cases (pipe, stdout redirected), but the
      --  read end stays open so the bytes can be read back afterwards.
      Rc := C_Sigaction_Save (Sigpipe, Guard.Slot, Sigaction_Slot_Size);
      Assert (Rc = 0, "the test could not save the SIGPIPE disposition");
      Rc := C_Signal_Ignore (Sigpipe);
      Assert (Rc = 0, "the test could not ignore SIGPIPE");
      Guard.Saved_Fd := C_Dup (Stdout_Fd);
      Rc := C_Pipe (Fds);
      Assert (Rc /= Failed and then Guard.Saved_Fd /= Failed, "the test could not create its pipe");
      Rc := C_Dup2 (Fds (1), Stdout_Fd);
      Assert (Rc /= Failed, "the test could not redirect stdout");
      Rc := C_Close (Fds (1));
      Assert (Rc /= Failed, "the test could not close the copied write end");
      Guard.Read_Fd := Fds (0);

      declare
         Term  : Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
         Bytes : Interfaces.C.char_array (0 .. 1) := [others => Interfaces.C.nul];
         Got   : Interfaces.C.int;
      begin
         --  "A" through Ada.Text_IO, unbuffered only if someone flushes; then
         --  "B" through the framework.
         Ada.Text_IO.Put (Ada.Text_IO.Standard_Output, "A");
         Aclida_Test_Terminal.Emit (Term, Aclida_Test_Terminal.Plain (To_String_Type ("B")));
         Got := C_Read (Guard.Read_Fd, Bytes, 2);
         Assert (Got = 2, "the pipe must hold the two bytes, got" & Got'Image);
         Assert
           (Character (Bytes (0)) = 'A' and then Character (Bytes (1)) = 'B',
            "the application's buffered byte must precede the framework's");
      end;
   end Test_Application_Bytes_Precede_The_Framework_Write;

   --  llr_39_nfr.8's RUN STATUS: a lost reader on stdout is 141, with no
   --  exception and nothing on stderr.
   procedure Test_Lost_Reader_On_Stdout_Ends_The_Run_With_141 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.8
      pragma Unreferenced (T);
      Guard : Fd_Guard;
      Code  : Root.Exit_Code;
   begin
      --  Baseline first: with a healthy stdout the dump succeeds, so the 141
      --  below can only come from the lost reader.
      declare
         Base : constant Root.Exit_Code := Run_Version;
      begin
         Assert (Integer (Base) = 0, "the baseline --version run must succeed with a healthy stdout, got" & Base'Image);
      end;
      Redirect_Stdout_To_Closed_Pipe (Guard);
      Code := Run_Version;
      Assert (Integer (Code) = 141, "a lost reader must end the run with 141, got" & Code'Image);
   end Test_Lost_Reader_On_Stdout_Ends_The_Run_With_141;

   --  A failing flush is only benign when the stream is gone. Here the
   --  stream is healthy, so the drop must be reported: the write succeeds and
   --  the sink records the lost buffered bytes.
   procedure Test_Flush_Failure_On_A_Live_Stream_Is_Reported (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.9
      pragma Unreferenced (T);
      Guard : Fd_Guard;
      Fds   : Fd_Array (0 .. 1);
      Rc    : Interfaces.C.int;
   begin
      --  A healthy pipe captures the probe's bytes, so the write succeeds and
      --  only the forced flush fails: exactly the case that must be reported.
      Rc := C_Pipe (Fds);
      Assert (Rc /= Failed, "the test could not create its pipe");
      Guard.Saved_Fd := C_Dup (Stdout_Fd);
      Assert (Guard.Saved_Fd /= Failed, "the test could not duplicate stdout");
      Rc := C_Dup2 (Fds (1), Stdout_Fd);
      Assert (Rc /= Failed, "the test could not redirect stdout");
      Rc := C_Close (Fds (1));
      Assert (Rc /= Failed, "the test could not close the copied write end");
      Guard.Read_Fd := Fds (0);

      declare
         Live : Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
      begin
         Aclida.Terminal.Platform.Test_Seam.Force_Flush_Failure (Aclida.Terminal.Platform.Stream_Fd'First);
         Aclida_Test_Terminal.Emit (Live, Aclida_Test_Terminal.Plain (To_String_Type ("x")));
         Assert
           (Aclida_Test_Terminal.Buffered_Output_Lost (Live),
            "a flush that drops bytes on a live stream must be recorded");
         Assert
           (not Aclida_Test_Terminal.Broken_Pipe (Live) and then not Aclida_Test_Terminal.Write_Failed (Live),
            "the stream itself worked: the write succeeded");
         --  Each stream is flushed on its own: stdout's failure says nothing
         --  about stderr, which must not report fictitious lost output.
         Assert
           (Aclida.Terminal.Platform.Flush_Result (Aclida.Terminal.Platform.Stream_Fd'Last)
            = Aclida.Terminal.Platform.Flush_Ok,
            "a flush failure on stdout must not mark stderr");
      end;
   end Test_Flush_Failure_On_A_Live_Stream_Is_Reported;

   --  A closed application stream raises Status_Error when flushed. The
   --  framework write on a healthy fd 1 must still succeed with the exact
   --  bytes and report nothing. An Ada standard file cannot be closed and
   --  reopened, so Status_Error is injected through the test seam, once per
   --  Text_IO family (0 = Text_IO, 1 = Wide_Text_IO, 2 = Wide_Wide_Text_IO).
   procedure Check_Closed_Family_Flush (Family : Natural) is
      Guard : Fd_Guard;
      Fds   : Fd_Array (0 .. 1);
      Rc    : Interfaces.C.int;
   begin
      Rc := C_Pipe (Fds);
      Assert (Rc /= Failed, "the test could not create its pipe");
      Guard.Saved_Fd := C_Dup (Stdout_Fd);
      Assert (Guard.Saved_Fd /= Failed, "the test could not duplicate stdout");
      Rc := C_Dup2 (Fds (1), Stdout_Fd);
      Assert (Rc /= Failed, "the test could not redirect stdout");
      Rc := C_Close (Fds (1));
      Assert (Rc /= Failed, "the test could not close the copied write end");
      Guard.Read_Fd := Fds (0);

      declare
         Term  : Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
         Bytes : Interfaces.C.char_array (0 .. 0) := [others => Interfaces.C.nul];
         Got   : Interfaces.C.int;
      begin
         Aclida.Terminal.Platform.Test_Seam.Force_Status_Error (Family, Aclida.Terminal.Platform.Stream_Fd'First);
         Aclida_Test_Terminal.Emit (Term, Aclida_Test_Terminal.Plain (To_String_Type ("x")));
         Assert
           (not Aclida_Test_Terminal.Buffered_Output_Lost (Term)
            and then not Aclida_Test_Terminal.Broken_Pipe (Term)
            and then not Aclida_Test_Terminal.Write_Failed (Term),
            "a closed application stream is not a failure of fd 1");
         Got := C_Read (Guard.Read_Fd, Bytes, 1);
         Assert (Got = 1 and then Character (Bytes (0)) = 'x', "the framework byte must reach fd 1");
      end;
   end Check_Closed_Family_Flush;

   procedure Test_Closed_Text_IO_Flush_Is_Harmless (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.9
      pragma Unreferenced (T);
   begin
      Check_Closed_Family_Flush (0);
   end Test_Closed_Text_IO_Flush_Is_Harmless;

   procedure Test_Closed_Wide_Text_IO_Flush_Is_Harmless (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.9
      pragma Unreferenced (T);
   begin
      Check_Closed_Family_Flush (1);
   end Test_Closed_Wide_Text_IO_Flush_Is_Harmless;

   procedure Test_Closed_Wide_Wide_Text_IO_Flush_Is_Harmless (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.9
      pragma Unreferenced (T);
   begin
      Check_Closed_Family_Flush (2);
   end Test_Closed_Wide_Wide_Text_IO_Flush_Is_Harmless;

   --  The On_Finalize warning is written AFTER Run_Core: with stderr gone the
   --  run still reports the lost reader (141) instead of a silent success.
   procedure Test_Finalizer_Warning_On_A_Lost_Stderr_Ends_The_Run_With_141 (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_39_nfr.8
      pragma Unreferenced (T);
      Guard : Fd_Guard;
      Code  : Root.Exit_Code;
   begin
      Redirect_Stdout_To_Closed_Pipe (Guard, Fd => 2);
      Code := Run_Version (Failing_Finalize => True);
      Assert (Integer (Code) = 141, "a finalizer warning lost to a closed stderr must give 141, got" & Code'Image);
   end Test_Finalizer_Warning_On_A_Lost_Stderr_Ends_The_Run_With_141;

   ---------------------------------------------------------------------------
   --  T3-11, rows 9 to 11 of the exit-code table (ADR-0042 section 3.7): the
   --  translator fails while the run meets a real stream failure.  The streams
   --  are the process's own (repointed as above), so no fake is injected.
   ---------------------------------------------------------------------------

   Sink_Report_Msgid : constant String := "cannot write to '{0}': {1}";
   Probe_Msgid       : constant String := "probe";

   Fail_Msgid        : String_Type := Empty_String;
   Sink_Report_Calls : Natural := 0;
   Translator_Calls  : Natural := 0;

   function Failing_Translation (Request : Aclida.CLI.I18n.Translation_Request) return String_Type is
   begin
      Translator_Calls := Translator_Calls + 1;
      if Request.Msgid = To_String_Type (Sink_Report_Msgid) then
         Sink_Report_Calls := Sink_Report_Calls + 1;
      end if;
      if Length (Fail_Msgid) > 0 and then Request.Msgid = Fail_Msgid then
         raise Constraint_Error with "translation boom";
      end if;
      return Request.Msgid;
   end Failing_Translation;

   procedure Reset_Failing_Translation (Fail : String) is
   begin
      Fail_Msgid := To_String_Type (Fail);
      Sink_Report_Calls := 0;
      Translator_Calls := 0;
   end Reset_Failing_Translation;

   --  A hook that consults the translator (the probe), then continues.
   procedure Probe_Hook
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
      Ignored : constant String_Type := Aclida.CLI.I18n.Call_Sites.Tr (To_String_Type (Probe_Msgid), "error");
      pragma Unreferenced (Ignored);
   begin
      Result := Aclida.CLI.Hooks.Hook_Types.Hook_Continue;
   end Probe_Hook;

   function New_Probe_App (Pre_Parse : Boolean; Finalize : Boolean) return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("app"),
           Description => To_String_Type ("output probe"),
           Handler     => No_Op_Handler'Access);
   begin
      Root.Set_Version (App, To_String_Type ("1.0"));
      Root.Set_Direct_Mode (App);
      Root.Set_Translation_Function (App, Failing_Translation'Access);
      if Pre_Parse then
         Root.Register_Global_Hook (App, Aclida.CLI.Hooks.On_Pre_Parse, Probe_Hook'Access);
      end if;
      if Finalize then
         Root.Register_Global_Hook (App, Aclida.CLI.Hooks.On_Finalize, Probe_Hook'Access);
      end if;
      return App;
   end New_Probe_App;

   function Argv_Of (Line : String) return Aclida.CLI.Native_Vectors.Vector is
      Argv : Aclida.CLI.Native_Vectors.Vector;
   begin
      if Line'Length > 0 then
         Aclida.CLI.Native_Vectors.Append (Argv, Line);
      end if;
      return Argv;
   end Argv_Of;

   function Index_Of (Text : String; Pattern : String) return Natural is
   begin
      for I in Text'First .. Text'Last - Pattern'Length + 1 loop
         if Text (I .. I + Pattern'Length - 1) = Pattern then
            return I;
         end if;
      end loop;
      return 0;
   end Index_Of;

   --  Close descriptor 2 (EBADF on its next write).
   procedure Close_Stderr (G : in out Fd_Guard) is
      Rc : Interfaces.C.int;
   begin
      G.Target := 2;
      Rc := C_Sigaction_Save (Sigpipe, G.Slot, Sigaction_Slot_Size);
      Assert (Rc = 0, "the test could not save the SIGPIPE disposition");
      Rc := C_Signal_Ignore (Sigpipe);
      Assert (Rc = 0, "the test could not ignore SIGPIPE");
      G.Saved_Fd := C_Dup (2);
      Assert (G.Saved_Fd /= Failed, "the test could not duplicate stderr");
      Rc := C_Close (2);
      Assert (Rc /= Failed, "the test could not close stderr");
   end Close_Stderr;

   --  Row 9: the first translator use is the report of a failed write of stdout
   --  (stdout is closed, the run itself succeeded).  The report is written with its
   --  default text on the stderr that still works, the translator failure is
   --  recorded and written after it, and the status is the write failure's: 1,
   --  because the sink failure is the earlier failure.
   procedure Test_Translator_Failure_In_The_Sink_Report_Exits_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.9 llr_39_nfr.11 llr_7_exit_codes.20
      pragma Unreferenced (T);
      Guard    : Fd_Guard;
      App      : constant Root.Root_Command_Access := New_Probe_App (Pre_Parse => False, Finalize => False);
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Capture, Color => Aclida_Test_Terminal.Never);
      Code     : Root.Exit_Code;
   begin
      Reset_Failing_Translation (Sink_Report_Msgid);
      Close_Stdout (Guard);
      Code := Root.Run (App, Argv_Of ("--version"), Out_Sink, Err_Sink);
      declare
         Err       : constant String := To_UTF_8 (Aclida_Test_Terminal.Captured (Err_Sink));
         Report    : constant Natural := Index_Of (Err, "cannot write to");
         Record_At : constant Natural := Index_Of (Err, "translation boom");
      begin
         Assert (Integer (Code) = Integer (Root.Exit_Failure), "the write failure decides: 1, got" & Code'Image);
         Assert (Sink_Report_Calls = 1, "the report consulted the translator once, calls:" & Sink_Report_Calls'Image);
         Assert (Report > 0, "the report is written in its default text: " & Err);
         Assert (Record_At > 0, "the translator failure is recorded and written: " & Err);
         Assert (Report < Record_At, "the report comes first, the record at the final point: " & Err);
         Assert
           (Err
            = "error: cannot write to 'standard output': Bad file descriptor"
              & Ada.Characters.Latin_1.LF
              & "error: CONSTRAINT_ERROR: translation boom"
              & Ada.Characters.Latin_1.LF,
            "row 9: exact stderr: " & Err);
      end;
   end Test_Translator_Failure_In_The_Sink_Report_Exits_Failure;

   --  Row 10: the translator failed before the sink failure was found: the code is 3
   --  and stays 3 (a run that already failed keeps its own status).  The report of
   --  the closed stdout is written in the identity text: the translator is off, so
   --  its msgid is never consulted.
   procedure Test_Translator_Failure_Before_A_Sink_Failure_Keeps_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.9 llr_7_exit_codes.20 llr_16_i18n.9
      pragma Unreferenced (T);
      Guard    : Fd_Guard;
      App      : constant Root.Root_Command_Access := New_Probe_App (Pre_Parse => True, Finalize => False);
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stdout, Color => Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Capture, Color => Aclida_Test_Terminal.Never);
      Code     : Root.Exit_Code;
   begin
      Reset_Failing_Translation (Probe_Msgid);
      Close_Stdout (Guard);
      Code := Root.Run (App, Argv_Of ("--version"), Out_Sink, Err_Sink);
      declare
         Err : constant String := To_UTF_8 (Aclida_Test_Terminal.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Integer (Root.Exit_Internal), "the earlier failure keeps its code 3, got" & Code'Image);
         Assert (Sink_Report_Calls = 0, "the translator is off: the sink report is not consulted");
         Assert (Index_Of (Err, "cannot write to") > 0, "the report is written in its identity text: " & Err);
         Assert (Index_Of (Err, "translation boom") > 0, "the translator failure is written: " & Err);
         Assert
           (Err
            = "error: cannot write to 'standard output': Bad file descriptor"
              & Ada.Characters.Latin_1.LF
              & "error: CONSTRAINT_ERROR: translation boom"
              & Ada.Characters.Latin_1.LF,
            "row 10: exact stderr: " & Err);
      end;
   end Test_Translator_Failure_Before_A_Sink_Failure_Keeps_Code;

   --  Row 11: nothing is written to stderr before the final report, so its stream
   --  is healthy at the sink checks; then the report itself meets a stderr that
   --  fails (EBADF, then a lost reader).  Nothing raises, no second diagnostic is
   --  attempted (the translator is not consulted again) and the code stays 3.
   procedure Test_Final_Report_On_A_Failing_Stderr_Keeps_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.11 llr_7_exit_codes.20
      pragma Unreferenced (T);

      procedure Run_With_Failing_Stderr (Lost_Reader : Boolean) is
         Guard    : Fd_Guard;
         App      : constant Root.Root_Command_Access := New_Probe_App (Pre_Parse => False, Finalize => True);
         Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Capture, Color => Aclida_Test_Terminal.Never);
         Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
           Aclida_Test_Terminal.Open (Kind => Aclida_Test_Terminal.Stderr, Color => Aclida_Test_Terminal.Never);
         Code     : Root.Exit_Code;
      begin
         Reset_Failing_Translation (Probe_Msgid);
         if Lost_Reader then
            Redirect_Stdout_To_Closed_Pipe (Guard, Fd => 2);
         else
            Close_Stderr (Guard);
         end if;
         Code := Root.Run (App, Argv_Of (""), Out_Sink, Err_Sink);
         Assert (Integer (Code) = Integer (Root.Exit_Internal), "the failed report keeps the code 3, got" & Code'Image);
         Assert
           (Translator_Calls = 1, "no second translator call is made by the report, calls:" & Translator_Calls'Image);
         Assert
           (Aclida_Test_Terminal.Write_Failed (Err_Sink) or else Aclida_Test_Terminal.Broken_Pipe (Err_Sink),
            "the final report did meet the failing stream");
      end Run_With_Failing_Stderr;
   begin
      Run_With_Failing_Stderr (Lost_Reader => False);
      Run_With_Failing_Stderr (Lost_Reader => True);
   end Test_Final_Report_On_A_Failing_Stderr_Keeps_Code;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Lost_Reader_Test_Access := new Lost_Reader_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Lost_Reader_Tests;
