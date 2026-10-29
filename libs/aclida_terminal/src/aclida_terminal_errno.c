/* aclida_terminal_errno.c
 *
 * The one piece of operating-system access the framework needs, kept on the
 * C side on purpose: `errno` is a macro in glibc (__errno_location), macOS
 * (__error) and MSVC (a per-thread value behind a macro), so an Ada
 * `pragma Import` of the variable would be wrong on at least one of them.
 *
 * Build: the crate's GPR lists C in `Languages`, so gprbuild compiles this
 * file into the library. Only ISO C plus each system's own write primitive
 * is used; no GNAT unit is involved, so NFR-COMPAT-001 (no compiler-specific
 * package) still holds.
 *
 * Contract (mirrored by Aclida.Terminal.Platform):
 *   aclida_write_all         write the whole buffer, reporting the failure
 *                            inline (errno and "is it a closed pipe")
 *   aclida_errno_text        strerror() of a SAVED errno number
 *   aclida_errno_is_epipe_number  whether a SAVED errno is a closed pipe
 *
 * The errno is captured inside aclida_write_all, in the same call that
 * performs the write and before returning: exception construction and
 * unwinding on the Ada side are not specified to preserve the thread's
 * errno, and later calls that produce the message must not disturb it
 * either. That is why the number is saved by the writer and the text is
 * derived from the saved number, never from a live errno.
 *
 * Platforms (docs/architecture/05-deployment-view.md): Linux and macOS write
 * with POSIX write(); Windows with _write() from <io.h>. A closed pipe means
 * EPIPE on every platform, and nothing else: Windows has no reliable errno
 * for "the reader of this pipe is gone" (it surfaces as ERROR_NO_DATA, which
 * the CRT maps inconsistently to EINVAL or ENOENT -- values that also mean
 * "bad argument" and "no such file"), so there a closed pipe may end as a
 * reported error (status 1 plus a diagnostic) instead of a quiet 141. That is
 * the safe direction: when in doubt the code reports, it never silences.
 * Telling the pipe case apart needs a native handle adapter (GetLastError /
 * PeekNamedPipe), which is future work; the README says so.
 */

#include <errno.h>
#include <string.h>

#if defined(_WIN32)
#  include <io.h>
#  include <limits.h>
#else
#  include <unistd.h>
#endif

/* Is Number the "the reader of this pipe is gone" errno on this system? */
static int is_closed_pipe_errno (int number)
{
   return number == EPIPE;
}

/* Write Len bytes from Buf to Fd, looping over partial writes and retrying
 * on interruption, so a short write never loses a suffix. Fd is 1 (stdout)
 * or 2 (stderr), i.e. an OS descriptor, matching what the Ada side passes.
 *
 * Returns 0 on success. On failure returns -1 and stores, through the
 * out-parameters, the errno of the failing write and whether the target was
 * a closed pipe. Both out-parameters are always written when the call fails,
 * so the Ada side never reads an uninitialised value. */
int aclida_write_all (int fd, const char *buf, size_t len, int *saved_errno, int *is_closed_pipe)
{
   size_t done = 0;

   while (done < len)
   {
      long n;

#if defined(_WIN32)
      /* _write takes an unsigned int count and returns an int: bound each
       * call so a buffer wider than that is written in several pieces. */
      size_t left = len - done;

      if (left > (size_t) INT_MAX)
      {
         left = (size_t) INT_MAX;
      }
      n = (long) _write (fd, buf + done, (unsigned int) left);
#else
      n = (long) write (fd, buf + done, len - done);
#endif

      if (n < 0)
      {
#if !defined(_WIN32)
         if (errno == EINTR)
         {
            continue;               /* interrupted before writing: retry */
         }
#endif

         if (saved_errno != 0)
         {
            *saved_errno = (int) errno;
         }

         if (is_closed_pipe != 0)
         {
            /* Same test on every platform: EPIPE only (see the note on
             * is_closed_pipe_errno for why Windows is conservative). */
            *is_closed_pipe = is_closed_pipe_errno ((int) errno);
         }

         return -1;
      }

      if (n == 0)
      {
         /* No progress and no error: report it as an I/O failure rather
          * than spinning. */
         if (saved_errno != 0)
         {
            *saved_errno = EIO;
         }

         if (is_closed_pipe != 0)
         {
            *is_closed_pipe = 0;
         }

         return -1;
      }

      done += (size_t) n;
   }

   return 0;
}

/* strerror() of an errno number saved by aclida_write_all. Copies into the
 * caller's buffer so no pointer outlives the call, and never reads the live
 * errno. Returns the number of bytes written, never the terminator. */
int aclida_errno_text (int number, char *buffer, int size)
{
   const char *msg;
   size_t len;

   if (buffer == 0 || size <= 1)
   {
      return 0;
   }

   msg = strerror (number);
   if (msg == 0)
   {
      buffer[0] = '\0';
      return 0;
   }

   len = strlen (msg);
   if (len > (size_t) (size - 1))
   {
      len = (size_t) (size - 1);
   }

   memcpy (buffer, msg, len);
   buffer[len] = '\0';

   return (int) len;
}

/* Whether a saved errno number is the closed-pipe condition. */
int aclida_errno_is_epipe_number (int number)
{
   return is_closed_pipe_errno (number);
}
