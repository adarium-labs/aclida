/* aclida_test_heap_shim.c
 *
 * Test-only helper for the leak protocol of the root command (Aclida_Root_Lifecycle_Tests). Reads the bytes in use
 * of the C heap with glibc's mallinfo2 (glibc 2.33 or later). The function is chosen when the file is compiled: on
 * another C library (macOS, musl) the shim reports that the heap cannot be measured, and nothing refers to
 * mallinfo2, so the test binary still links there. The non-glibc path is NOT VERIFIED LOCALLY (this machine is
 * Linux/glibc).
 *
 * Not part of any library; the test crate lists C in `Languages`.
 */

#include <stddef.h>
#include <stdlib.h>
#if defined(__GLIBC__) && defined(__GLIBC_MINOR__)
#include <malloc.h>
#endif

#if defined(__GLIBC__) && defined(__GLIBC_MINOR__) && (__GLIBC__ > 2 || (__GLIBC__ == 2 && __GLIBC_MINOR__ >= 33))
#define ACLIDA_TEST_HEAP_MEASURABLE 1
#else
#define ACLIDA_TEST_HEAP_MEASURABLE 0
#endif

int aclida_test_heap_measurable (void)
{
   return ACLIDA_TEST_HEAP_MEASURABLE;
}

size_t aclida_test_heap_in_use (void)
{
#if ACLIDA_TEST_HEAP_MEASURABLE
   return mallinfo2 ().uordblks;
#else
   return 0;
#endif
}
