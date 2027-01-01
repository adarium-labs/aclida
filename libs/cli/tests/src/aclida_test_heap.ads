-------------------------------------------------------------------------------
--  Aclida_Test_Heap - Bytes in use of the C heap, for the leak protocol (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The measurement is chosen when the shim is compiled (aclida_test_heap_shim.c): glibc 2.33 or later measures, any
--  other C library reports that it cannot. The path that cannot measure is NOT VERIFIED LOCALLY (macOS, musl).

with Interfaces.C;

package Aclida_Test_Heap is

   --  True when Bytes_In_Use measures the heap on this platform.
   --
   --  @return False on a C library without mallinfo2
   function Measurable return Boolean;

   --  The bytes the program has allocated from the C heap and not freed (glibc: uordblks).
   --
   --  @return The bytes in use, or 0 when the heap is not Measurable
   function Bytes_In_Use return Interfaces.C.size_t;

end Aclida_Test_Heap;
