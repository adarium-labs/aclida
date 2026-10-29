/* aclida_test_errno_shim.c
 *
 * Test-only helper for Aclida.Terminal output-sink tests. Two jobs:
 *
 *   1. Set the caller's errno, so a test can plant a STALE value (EPIPE
 *      before an EBADF failure, and the reverse) and prove the sink reports
 *      the errno of the failing write, not whatever was lying around.
 *   2. Save and restore the SIGPIPE disposition through sigaction, into an
 *      opaque struct: `signal` takes and returns a function pointer, which
 *      cannot be modelled faithfully with Ada's `int`.
 *
 * Not part of any library; the test crate lists C in `Languages`.
 */

#include <errno.h>
#include <signal.h>
#include <string.h>

void aclida_test_set_errno (int number)
{
   errno = number;
}

/* The opaque save slot is a struct sigaction, 2 pointers plus a mask on the
 * supported systems; 256 bytes is ample and keeps Ada out of the layout. */
int aclida_test_sigaction_save (int sig, void *slot, unsigned long size)
{
   struct sigaction old;

   if (slot == 0 || size < sizeof (struct sigaction))
   {
      return -1;
   }

   memset (slot, 0, size);
   if (sigaction (sig, 0, &old) != 0)
   {
      return -1;
   }

   memcpy (slot, &old, sizeof (struct sigaction));
   return 0;
}

int aclida_test_sigaction_restore (int sig, void *slot)
{
   if (slot == 0)
   {
      return -1;
   }

   return sigaction (sig, (const struct sigaction *) slot, 0);
}

/* Ignore Sig, returning 0 on success. */
int aclida_test_signal_ignore (int sig)
{
   struct sigaction act;

   memset (&act, 0, sizeof act);
   act.sa_handler = SIG_IGN;
   sigemptyset (&act.sa_mask);
   return sigaction (sig, &act, 0);
}

unsigned long aclida_test_sigaction_size (void)
{
   return (unsigned long) sizeof (struct sigaction);
}
