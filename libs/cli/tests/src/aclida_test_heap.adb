-------------------------------------------------------------------------------
--  Aclida_Test_Heap - Bytes in use of the C heap, for the leak protocol (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida_Test_Heap is

   function C_Measurable return Interfaces.C.int
   with Import, Convention => C, External_Name => "aclida_test_heap_measurable";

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
