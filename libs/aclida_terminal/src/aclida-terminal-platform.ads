--  Aclida.Terminal.Platform - the OS seam of the terminal sink (Spec)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  @summary
--  Writes the standard streams and reports what the OS said when it fails.
--
--  @description
--  Aclida.Terminal must tell a lost reader (EPIPE: `prog | head -1` closed
--  the pipe) apart from a real I/O failure (ENOSPC on `prog > out.json`, EIO,
--  EBADF). Standard Ada cannot: String_Types.Text_IO raises Device_Error for
--  all of them. This child isolates the OS-specific part, so the rest of the
--  crate stays portable Ada.
--
--  The write and the errno capture happen in ONE C call
--  (src/aclida_terminal_errno.c). That is deliberate: exception construction
--  and unwinding on the Ada side are not specified to preserve the thread's
--  errno, and three separate C calls let `strerror` clobber the number read
--  afterwards. The C function loops over partial writes and retries EINTR,
--  stores the errno of the failing `write` before returning, and derives the
--  message from that SAVED number. `errno` itself is a macro over
--  __errno_location() (glibc) / __error() (macOS), so no Ada import of it
--  would be portable; the helper also keeps GNAT.* and System.OS_* out of the
--  Ada sources (llr_39_nfr.1).
--
--  Encoding: the caller passes bytes it has already encoded (the anystrings
--  facade's To_UTF_8, byte-identical to what String_Types.Text_IO writes on
--  every backend), and the helper writes exactly those bytes, so switching the
--  standard sinks to this path cannot change the output.

with Interfaces.C;
with System;

package Aclida.Terminal.Platform
  with SPARK_Mode => Off
is

   --  How a write ended.
   type Write_Outcome is (Write_Ok, Write_Lost_Reader, Write_Error);
   --  Write_Ok:            every byte was written.
   --  Write_Lost_Reader:   the write failed with EPIPE: nobody is reading.
   --  Write_Error:         the write failed for another reason; OS_Error
   --                       carries the errno and its text.

   subtype Stream_Fd is Integer range 1 .. 2;
   --  Flush every Ada text stream a user can have written through, on both
   --  standard streams, so a buffered application write cannot appear AFTER
   --  the raw bytes this package is about to write.
   --
   --  Aclida writes with write(); an application's handler usually writes
   --  with Ada.Text_IO, which buffers per stream. Flushing only the target
   --  stream would keep a buffered stderr line behind a later stdout write,
   --  so both standard streams of all three Text_IO flavours are flushed,
   --  each one on its own: a failure on one never skips or marks another:
   --  Ada.Text_IO, Ada.Wide_Text_IO and Ada.Wide_Wide_Text_IO (anystrings'
   --  String_Types.Text_IO has no buffers of its own -- it forwards to
   --  Ada.Text_IO, which this flushes).
   --
   --  A flush of a stream whose reader has gone raises Device_Error. That is
   --  not an error of the program either, so it is swallowed here; the
   --  stream is marked so the next write on it can finish the story (see
   --  Flush_Failed). Flushing must never raise into the sink, and must never
   --  turn a lost reader into a reported failure.
   procedure Flush_Application_Streams;

   --  How the flush that preceded a write went, per stream.
   type Flush_Outcome is (Flush_Ok, Flush_Lost_Bytes);

   --  Whether the last Flush_Application_Streams lost buffered bytes on Fd
   --  (its flush raised).
   --
   --  A flush that fails means the application's own buffered output did not
   --  reach the OS. Whether that is benign depends on the write that follows
   --  on the same stream: EPIPE there means the reader left (a quiet stop,
   --  nothing to report); a successful write, or any other errno, means
   --  bytes were lost while the stream still worked, and that must be
   --  reported (llr_39_nfr.9). The caller reads this to decide.
   --
   --  @param Fd 1 or 2.
   --  @return Flush_Lost_Bytes when the flush on that stream raised.
   function Flush_Result (Fd : Stream_Fd) return Flush_Outcome;

   --  Write Bytes to Fd, looping over partial writes and retrying EINTR.
   --
   --  The errno of a failure is captured inside the call, in the same
   --  function that performed the write, and is reported through
   --  OS_Error/OS_Text; nothing is re-read later.
   --
   --  @param Fd    1 (standard output) or 2 (standard error).
   --  @param Bytes Already-encoded bytes.
   --  @return How the write ended.
   function Write_All (Fd : Stream_Fd; Bytes : String) return Write_Outcome;

   --  The errno of the last Write_All that returned Write_Error, 0 otherwise.
   --
   --  @return The saved errno number.
   function OS_Error return Integer;

   --  The strerror() text of OS_Error, empty when the OS has no text.
   --
   --  @return The message.
   function OS_Text return String;

   --  Whether an errno number is EPIPE, as the OS defines it (never a
   --  hard-coded constant on the Ada side).
   --
   --  @param Number An errno value.
   --  @return True for EPIPE.
   function Is_Epipe (Number : Integer) return Boolean;

private

   --  Test seam state: when set for a stream, the next flush of it raises
   --  once. Only the test-project child Aclida.Terminal.Platform.Test_Seam
   --  sets it (a real failing flush needs an application buffer on a closed
   --  stream, which a test cannot arrange); the public API has no way to.
   Forced_Flush_Failure : array (Stream_Fd) of Boolean := [others => False];

   --  The three Text_IO flavours whose standard streams are flushed. A
   --  standard file cannot be closed and reopened in Ada, so the tests
   --  simulate the Status_Error of a closed one through this seam state.
   type Flush_Family is (Narrow, Wide, Wide_Wide);
   Forced_Status_Error : array (Flush_Family, Stream_Fd) of Boolean := [others => [others => False]];

   function C_Write_All
     (Fd          : Interfaces.C.int;
      Buffer      : System.Address;
      Length      : Interfaces.C.size_t;
      Saved_Errno : access Interfaces.C.int;
      Is_Epipe    : access Interfaces.C.int) return Interfaces.C.int
   with Import, Convention => C, External_Name => "aclida_write_all";

   function C_Errno_Text
     (Number : Interfaces.C.int; Buffer : in out Interfaces.C.char_array; Size : Interfaces.C.int)
      return Interfaces.C.int
   with Import, Convention => C, External_Name => "aclida_errno_text";

   function C_Errno_Is_Epipe_Number (Number : Interfaces.C.int) return Interfaces.C.int
   with Import, Convention => C, External_Name => "aclida_errno_is_epipe_number";

end Aclida.Terminal.Platform;
