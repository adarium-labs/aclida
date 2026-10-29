# aclida_terminal

`Aclida.Terminal` — the workspace-wide output abstraction (ADR-0019): styled
buffers rendered to the process's standard streams or to an in-memory Capture
sink.

## The one C source file

`src/aclida_terminal_errno.c` is the only non-Ada source in the library, and it
exists for one reason: distinguishing a lost reader from a real write failure
(llr_39_nfr.8, `.9`, `.10`).

- `errno` is **not** a plain variable on the supported systems: glibc defines
  it as `(*__errno_location ())` and macOS as `(*__error ())`. An Ada
  `pragma Import` of `errno` would therefore be wrong on at least one of them,
  and importing `__errno_location`/`__error` would hard-code the platform.
- **The write and the errno capture share one C call.** `aclida_write_all`
  loops over `write()`, retries `EINTR`, handles partial writes, and stores the
  errno of the failing call before returning. Reading errno from Ada after
  `Device_Error` was raised is not safe: exception construction and unwinding
  are not specified to preserve the thread's errno, and separate calls let
  `strerror()` clobber the number. The message is derived from the saved
  number, never from the live errno.
- The helper also answers "is it EPIPE" and returns `strerror()`, so no
  numeric errno value is assumed anywhere in the Ada sources.
- Keeping it in C keeps `GNAT.*` and `System.OS_*` out of the library, which
  NFR-COMPAT-001 (llr_39_nfr.1) forbids.

### Platforms

`docs/architecture/05-deployment-view.md` lists Linux, macOS and Windows as
supported. The helper follows that: `write()` from `<unistd.h>` on Linux and
macOS, `_write()` from `<io.h>` on Windows, selected with `#if defined(_WIN32)`
in the one file.

On Windows there is no reliable errno for "the reader of this pipe is gone":
it surfaces as `ERROR_NO_DATA`, which the CRT maps inconsistently (`EINVAL` on
some versions, `ENOENT` on others, and both also mean "bad argument" and "no
such file"). So the rule there is conservative: **only `EPIPE` counts**, and
every other failure is reported. The consequence is explicit: on Windows a
reader that closes the pipe may end as a reported error (status 1 plus a
diagnostic) instead of a quiet 141. Detecting it reliably needs a native
handle adapter (`GetLastError` / `PeekNamedPipe`), which is future work. The
Windows branch is written and reviewed here but **not compiled** on this
machine: only the POSIX branch is exercised by the local gates and CI.

### Flush and ordering

Aclida writes with the OS primitive, so from the framework's point of view
nothing is buffered. Applications do buffer: `Ada.Text_IO` (and the wide
variants) keep a per-stream buffer. Before every framework write,
`Platform.Flush_Application_Streams` flushes all three flavours on **both**
standard streams, so a handler's buffered line can never appear after a
framework diagnostic. The flush runs once per top-level `Emit`/`New_Line`
call, before its first chunk, not once per chunk. `Aclida.Terminal.Flush` runs
the same flush for callers that want their own bytes visible now.

A flush that raises is recorded, not ignored: if the write that follows then
fails with EPIPE the reader is gone and nothing needs reporting, but if it
succeeds the application's buffered bytes were dropped on a stream that still
worked, and the run prints `buffered output on 'standard output' is lost`.
The flush itself raises `Device_Error` on a dead stream; it is swallowed
there and handed to the write that follows, which reports or ignores it
exactly as usual. A `Status_Error` (the application closed that Text_IO file)
means nothing is buffered there: it is ignored, with no flag and no diagnostic.

### Concurrency

Standard-stream I/O through `Aclida.Terminal` is **process-global and not
task-safe**. The last write failure (errno and its text) and the flush outcome
are package state shared by every `Stdout`/`Stderr` handle, so handles used
from different tasks can overwrite each other's facts. Serialize all
standard-stream output externally. A `Capture` handle touches none of that
state.

### Build

`aclida_terminal.gpr` declares `for Languages use ("Ada", "C");` and compiles
the file with `-std=c99 -Wall -Wextra -Werror`, in both build profiles.
gprbuild puts the object into `libaclida_terminal.a` like any other source;
consumers link it transparently, and nothing in the public interface refers to
it. `Aclida.Terminal.Platform` is its Ada face and the only place the imports
live.

The standard streams go through this writer; the Capture sink stays in memory,
unchanged.

### Relation to the analysis tools

- **gnatcov** instruments Ada only. The C file is compiled into the library but
  is not instrumented, so its statements do not appear in the coverage reports
  and cannot lower the Ada coverage gates. The Ada side (`Platform.Write_All`
  and the sink paths that call it) is covered by
  `libs/cli/tests/src/aclida_lost_reader_tests.adb`.
- **gnatprove** never analyses the C file: the library is proved per unit from
  its Ada sources, and `Aclida.Terminal.Platform` carries `SPARK_Mode => Off`
  because it calls imported C. No proof obligation is generated for the helper.

`strerror()` text is copied into the caller's buffer before it is read by Ada,
so no pointer outlives the call.
