-------------------------------------------------------------------------------
--  Aclida.Terminal Capacity Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Terminal_Capacity_Tests
--
--  Purpose: AUnit suite for the octet-capacity contracts of Aclida.Terminal
--  (Byte_Length, Indent_Count and the Pre/Post of Concat, "&", Append_Newline,
--  Indent and Repeat_Plain). The Post are checked on small inputs; the Pre
--  are checked where a violating call allocates nothing large.

with AUnit.Test_Suites;

package Aclida_Terminal_Capacity_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Terminal_Capacity_Tests;
