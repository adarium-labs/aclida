-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
--  Aclida.Terminal Standard-Stream Sink Tests — Implementation
--
--  Every case wires a real pipe (or a closed descriptor) onto fd 1 or fd 2 and
--  reads back what reached it. The wiring goes through the Fd_Guard controlled
--  type, so the descriptor and the SIGPIPE disposition are restored even when
--  an assertion fails: a failing test must not leave the suite writing into a
--  broken pipe. The POSIX calls are imported here rather than in the library,
--  which keeps its errno access in one C helper.
-------------------------------------------------------------------------------

with Ada.Finalization;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Interfaces.C;
with System;
with System.Storage_Elements;

with Aclida.Terminal;
with Aclida.Terminal.Platform;
with Aclida.Terminal.Platform.Test_Seam;

package body Aclida_Terminal_Sink_Tests is

   package Plat renames Aclida.Terminal.Platform;
   package T renames Aclida.Terminal;

   use type Interfaces.C.int;
   use type Plat.Write_Outcome;
   use type Plat.Flush_Outcome;
   use type T.Sink_Kind;

   LF : constant Character := Character'Val (10);

   type Fd_Array is array (Interfaces.C.size_t range <>) of aliased Interfaces.C.int;

   function C_Pipe (Fds : out Fd_Array) return Interfaces.C.int;
   pragma Import (C, C_Pipe, "pipe");

   function C_Close (Fd : Interfaces.C.int) return Interfaces.C.int;
   pragma Import (C, C_Close, "close");

   function C_Dup (Fd : Interfaces.C.int) return Interfaces.C.int;
   pragma Import (C, C_Dup, "dup");

   function C_Dup2 (Old_Fd, New_Fd : Interfaces.C.int) return Interfaces.C.int;
   pragma Import (C, C_Dup2, "dup2");

   function C_Read
     (Fd : Interfaces.C.int; Buffer : in out Interfaces.C.char_array; Length : Interfaces.C.size_t)
      return Interfaces.C.int;
   pragma Import (C, C_Read, "read");

   --  `signal` takes and returns a handler address; SIG_IGN is address 1 on
   --  every POSIX target this library supports.
   function C_Signal (Sig : Interfaces.C.int; Handler : System.Address) return System.Address;
   pragma Import (C, C_Signal, "signal");

   Sigpipe : constant Interfaces.C.int := 13;
   Sig_Ign : constant System.Address := System.Storage_Elements.To_Address (1);
   Failed  : constant Interfaces.C.int := -1;

   --  Restores the redirected descriptor and the SIGPIPE disposition on every
   --  exit path.
   type Fd_Guard is new Ada.Finalization.Limited_Controlled with record
      Saved_Fd      : Interfaces.C.int := Failed;
      Target        : Interfaces.C.int := Failed;
      --  The read end, when the case inspects the pipe instead of closing it.
      Read_Fd       : Interfaces.C.int := Failed;
      Handler_Saved : Boolean := False;
      Prev_Handler  : System.Address := System.Null_Address;
   end record;

   overriding
   procedure Finalize (G : in out Fd_Guard) is
      Rc      : Interfaces.C.int;
      Ignored : System.Address;
   begin
      if G.Saved_Fd /= Failed then
         Rc := C_Dup2 (G.Saved_Fd, G.Target);
         Rc := C_Close (G.Saved_Fd);
      end if;
      if G.Read_Fd /= Failed then
         Rc := C_Close (G.Read_Fd);
      end if;
      if G.Handler_Saved then
         Ignored := C_Signal (Sigpipe, G.Prev_Handler);
      end if;
      pragma Unreferenced (Rc, Ignored);
   end Finalize;

   --  Point Fd at a new pipe. The read end is kept when Keep_Reader, else it
   --  is closed at once and the next write fails with EPIPE (SIGPIPE is
   --  ignored meanwhile, as in a shell pipeline).
   procedure Wire (G : in out Fd_Guard; Fd : Interfaces.C.int; Keep_Reader : Boolean) is
      Fds : Fd_Array (0 .. 1);
      Rc  : Interfaces.C.int;
   begin
      G.Prev_Handler := C_Signal (Sigpipe, Sig_Ign);
      G.Handler_Saved := True;
      G.Target := Fd;
      G.Saved_Fd := C_Dup (Fd);
      Rc := C_Pipe (Fds);
      Assert (Rc /= Failed and then G.Saved_Fd /= Failed, "the test could not create its pipe");
      Rc := C_Dup2 (Fds (1), Fd);
      Assert (Rc /= Failed, "the test could not redirect the descriptor");
      Rc := C_Close (Fds (1));
      Assert (Rc /= Failed, "the test could not close the copied write end");
      if Keep_Reader then
         G.Read_Fd := Fds (0);
      else
         Rc := C_Close (Fds (0));
         Assert (Rc /= Failed, "the test could not close the read end");
      end if;
   end Wire;

   --  Close Fd: the next write fails with EBADF, a real I/O error.
   procedure Close_Fd (G : in out Fd_Guard; Fd : Interfaces.C.int) is
      Rc : Interfaces.C.int;
   begin
      G.Target := Fd;
      G.Saved_Fd := C_Dup (Fd);
      Assert (G.Saved_Fd /= Failed, "the test could not duplicate the descriptor");
      Rc := C_Close (Fd);
      Assert (Rc /= Failed, "the test could not close the descriptor");
   end Close_Fd;

   --  What reached the pipe: exactly Count bytes, read one at a time.
   function Read_Bytes (G : Fd_Guard; Count : Natural) return String is
      One    : Interfaces.C.char_array (0 .. 0) := [others => Interfaces.C.nul];
      Result : String (1 .. Count) := [others => ' '];
      Got    : Interfaces.C.int;
   begin
      for I in Result'Range loop
         Got := C_Read (G.Read_Fd, One, 1);
         Assert (Got = 1, "the pipe holds fewer bytes than the case wrote");
         Result (I) := Character'Val (Interfaces.C.char'Pos (One (0)));
      end loop;
      return Result;
   end Read_Bytes;

   function Text (S : String) return T.Terminal_Buffer
   is (T.Plain (S));

   type Sink_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Sink_Test_Access is access all Sink_Test;

   overriding
   function Name (Self : Sink_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (Self : in out Sink_Test);

   procedure Test_Stdout_Writes_Reach_The_Pipe (X : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Large_Emit_Is_Chunked_In_Order (X : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stderr_Writes_Reach_Fd_2 (X : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Lost_Reader_Is_Quiet_And_Sticky (X : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Closed_Descriptor_Is_Reported (X : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_New_Line_On_A_Failed_Stream (X : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Platform_Classifies_The_Errno (X : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Flush_Faults (X : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (Self : Sink_Test) return AUnit.Message_String is
      pragma Unreferenced (Self);
   begin
      return AUnit.Format ("Aclida.Terminal standard-stream sinks (llr_39_nfr.8/.9/.10)");
   end Name;

   overriding
   procedure Register_Tests (Self : in out Sink_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Stdout_Writes_Reach_The_Pipe'Access,
          AUnit.Format ("Emit, Emit_Line, New_Line and Flush on Stdout reach the pipe in order")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Large_Emit_Is_Chunked_In_Order'Access,
          AUnit.Format ("an Emit larger than one write chunk arrives whole and in order")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Stderr_Writes_Reach_Fd_2'Access, AUnit.Format ("Emit on a Stderr handle writes to fd 2")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Lost_Reader_Is_Quiet_And_Sticky'Access,
          AUnit.Format ("EPIPE marks a lost reader, stops later writes and is cleared by Reset_Failures")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Closed_Descriptor_Is_Reported'Access,
          AUnit.Format ("EBADF is a write failure with its errno and text, not a lost reader")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_New_Line_On_A_Failed_Stream'Access,
          AUnit.Format ("New_Line on a broken stream records the failure and stops")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Platform_Classifies_The_Errno'Access,
          AUnit.Format ("Platform.Write_All reports Ok, lost reader and error with the saved errno")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Flush_Faults'Access,
          AUnit.Format ("a flush that drops bytes is recorded, a closed Text_IO file is ignored")));
   end Register_Tests;

   procedure Test_Stdout_Writes_Reach_The_Pipe (X : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: healthy pipe, bytes in order; no errno, partial-write or EINTR case (llr_39_nfr.10 unasserted)
      pragma Unreferenced (X);
      Guard : Fd_Guard;
   begin
      Wire (Guard, 1, Keep_Reader => True);
      declare
         Sink : T.Terminal := T.Open (T.Stdout, T.Always);
      begin
         Assert (T.Kind_Of (Sink) = T.Stdout, "the handle is a Stdout sink");
         Assert (T.Width (Sink) = 80, "the width snapshot is the documented default");
         T.Emit (Sink, Text ("ab"));
         T.Emit_Line (Sink, Text ("c"));
         T.New_Line (Sink, 2);
         T.Flush (Sink);
         Assert
           (not T.Broken_Pipe (Sink) and then not T.Write_Failed (Sink) and then not T.Buffered_Output_Lost (Sink),
            "a healthy pipe reports nothing");
      end;
      Assert (Read_Bytes (Guard, 6) = "abc" & LF & LF & LF, "the bytes arrive in order");
   end Test_Stdout_Writes_Reach_The_Pipe;

   procedure Test_Large_Emit_Is_Chunked_In_Order (X : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: 5000-byte happy path; no partial write, EINTR or errno case forced (llr_39_nfr.10 unasserted)
      pragma Unreferenced (X);
      Guard : Fd_Guard;
      Count : constant := 5000;
   begin
      Wire (Guard, 1, Keep_Reader => True);
      declare
         Sink : T.Terminal := T.Open (T.Stdout, T.Never);
      begin
         T.Emit (Sink, T.Repeat_Plain ("z", Count));
         Assert (not T.Write_Failed (Sink) and then not T.Broken_Pipe (Sink), "no failure on a big write");
      end;
      declare
         Got : constant String := Read_Bytes (Guard, Count);
      begin
         Assert (Got = [1 .. Count => 'z'], "all bytes of a multi-chunk write arrive");
      end;
   end Test_Large_Emit_Is_Chunked_In_Order;

   procedure Test_Stderr_Writes_Reach_Fd_2 (X : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: stderr bytes reach fd 2; no errno capture, partial write or EINTR (llr_39_nfr.10 unasserted)
      pragma Unreferenced (X);
      Guard : Fd_Guard;
   begin
      Wire (Guard, 2, Keep_Reader => True);
      declare
         Sink : T.Terminal := T.Open (T.Stderr, T.Never);
      begin
         T.Emit (Sink, Text ("e"));
      end;
      Assert (Read_Bytes (Guard, 1) = "e", "a Stderr handle writes to fd 2");
   end Test_Stderr_Writes_Reach_Fd_2;

   procedure Test_Lost_Reader_Is_Quiet_And_Sticky (X : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: local state only (Broken_Pipe, Write_Failed); no quiet-run, no-op or status 141 of llr_39_nfr.8
      pragma Unreferenced (X);
      Guard : Fd_Guard;
   begin
      Wire (Guard, 1, Keep_Reader => False);
      declare
         Sink : T.Terminal := T.Open (T.Stdout, T.Never);
      begin
         T.Emit (Sink, Text ("x"));
         Assert (T.Broken_Pipe (Sink), "EPIPE is a lost reader");
         Assert (not T.Write_Failed (Sink), "a lost reader is not a write failure");
         --  Sticky: a handle that lost its reader is not written to again.
         T.Emit (Sink, Text ("y"));
         T.New_Line (Sink);
         Assert (T.Broken_Pipe (Sink), "the verdict stays");
         T.Reset_Failures (Sink);
         Assert (not T.Broken_Pipe (Sink) and then not T.Write_Failed (Sink), "Reset_Failures clears it");
         T.Emit (Sink, Text ("z"));
         Assert (T.Broken_Pipe (Sink), "the pipe is still closed, so the next write fails again");
      end;
   end Test_Lost_Reader_Is_Quiet_And_Sticky;

   procedure Test_Closed_Descriptor_Is_Reported (X : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: local state only (EBADF, errno); no diagnostic naming stream and error, no status 1 (llr_39_nfr.9)
      pragma Unreferenced (X);
      Guard : Fd_Guard;
   begin
      Close_Fd (Guard, 1);
      declare
         Sink : T.Terminal := T.Open (T.Stdout, T.Never);
      begin
         T.Emit (Sink, Text ("x"));
         Assert (T.Write_Failed (Sink), "EBADF is a write failure");
         Assert (not T.Broken_Pipe (Sink), "and not a lost reader");
         Assert (T.Write_Failure_Number (Sink) /= 0, "the errno is kept");
         Assert (T.Write_Failure_Message (Sink)'Length > 0, "and its text");
         T.Emit (Sink, Text ("y"));
         Assert (T.Write_Failed (Sink), "the failure is sticky");
         T.Reset_Failures (Sink);
         Assert
           (not T.Write_Failed (Sink) and then T.Write_Failure_Number (Sink) = 0, "Reset_Failures clears the failure");
      end;
   end Test_Closed_Descriptor_Is_Reported;

   procedure Test_New_Line_On_A_Failed_Stream (X : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: EBADF on New_Line sets Write_Failed only; no diagnostic or exit status of llr_39_nfr.9 asserted
      pragma Unreferenced (X);
      Guard : Fd_Guard;
   begin
      Close_Fd (Guard, 1);
      declare
         Sink : T.Terminal := T.Open (T.Stdout, T.Never);
      begin
         T.New_Line (Sink, 3);
         Assert (T.Write_Failed (Sink), "New_Line records the failure of its first write");
         T.New_Line (Sink);
         Assert (T.Write_Failed (Sink), "and stops there");
      end;
   end Test_New_Line_On_A_Failed_Stream;

   procedure Test_Platform_Classifies_The_Errno (X : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Write_All classifies errnos only; no diagnostic, exit status or 141 of llr_39_nfr.8/.9 asserted
      pragma Unreferenced (X);
   begin
      Assert (Plat.Write_All (1, "") = Plat.Write_Ok, "an empty write is a no-op");
      declare
         Guard : Fd_Guard;
      begin
         Wire (Guard, 1, Keep_Reader => False);
         Assert (Plat.Write_All (1, "x") = Plat.Write_Lost_Reader, "EPIPE is a lost reader");
         Assert (Plat.Is_Epipe (Plat.OS_Error), "the saved number is the OS's EPIPE");
         Assert (not Plat.Is_Epipe (0), "0 is not EPIPE");
      end;
      declare
         Guard : Fd_Guard;
      begin
         Close_Fd (Guard, 1);
         Assert (Plat.Write_All (1, "x") = Plat.Write_Error, "EBADF is an error");
         Assert (Plat.OS_Error /= 0 and then not Plat.Is_Epipe (Plat.OS_Error), "with its own errno");
         Assert (Plat.OS_Text'Length > 0, "and the OS text of that number");
      end;
   end Test_Platform_Classifies_The_Errno;

   procedure Test_Flush_Faults (X : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: flush loss on Text_IO is buffer loss, not a non-EPIPE write failure of llr_39_nfr.9
      pragma Unreferenced (X);
      Guard : Fd_Guard;
   begin
      Wire (Guard, 1, Keep_Reader => True);
      declare
         Sink : T.Terminal := T.Open (T.Stdout, T.Never);
      begin
         --  A flush that raises Device_Error drops the application's bytes
         --  on a stream that still works: recorded for stdout only.
         Plat.Test_Seam.Force_Flush_Failure (1);
         T.Emit (Sink, Text ("a"));
         Assert (T.Buffered_Output_Lost (Sink), "the dropped bytes are recorded");
         Assert (Plat.Flush_Result (1) = Plat.Flush_Lost_Bytes, "stdout is marked");
         Assert (Plat.Flush_Result (2) = Plat.Flush_Ok, "stderr is not");
         T.Reset_Failures (Sink);
         T.Flush (Sink);
         Assert (Plat.Flush_Result (1) = Plat.Flush_Ok, "a flush that works clears the mark");

         --  A closed Text_IO file raises Status_Error: nothing was buffered,
         --  so nothing is recorded, whichever family it is.
         for Family in 0 .. 2 loop
            Plat.Test_Seam.Force_Status_Error (Family, 1);
            T.Emit (Sink, Text ("b"));
            Assert
              (not T.Buffered_Output_Lost (Sink) and then not T.Write_Failed (Sink) and then not T.Broken_Pipe (Sink),
               "a closed application stream is not a failure of fd 1");
         end loop;
      end;
      Assert (Read_Bytes (Guard, 4) = "abbb", "every framework byte reached the pipe");
   end Test_Flush_Faults;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      Tst : constant Sink_Test_Access := new Sink_Test;
   begin
      Ret.Add_Test (Tst);
      return Ret;
   end Suite;

end Aclida_Terminal_Sink_Tests;
