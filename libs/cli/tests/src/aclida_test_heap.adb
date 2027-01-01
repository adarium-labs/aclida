-------------------------------------------------------------------------------
--  Aclida_Test_Heap - Bytes in use of the C heap, for the leak protocol (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida_Test_Heap is

   --  C_Measurable: 1 when the C library measures its heap (glibc 2.33 or later), 0 otherwise. Imported from
   --  aclida_test_heap_shim.c; 0 is the answer of a platform without a measure, not a zero heap.
   function C_Measurable return Interfaces.C.int
   with Import, Convention => C, External_Name => "aclida_test_heap_measurable";

   --  C_Bytes_In_Use: the bytes in use of the C heap (mallinfo2 uordblks), or 0 when the platform cannot measure
   --  it. Read it only when C_Measurable is 1: on a platform without a measure, 0 means NOT MEASURED.
   function C_Bytes_In_Use return Interfaces.C.size_t
   with Import, Convention => C, External_Name => "aclida_test_heap_in_use";

   function Measurable return Boolean is
      use type Interfaces.C.int;
   begin
      return C_Measurable /= 0;
   end Measurable;

   function Bytes_In_Use return Interfaces.C.size_t
   is (C_Bytes_In_Use);

end Aclida_Test_Heap;
