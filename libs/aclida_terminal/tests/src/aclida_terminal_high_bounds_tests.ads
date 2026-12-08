-------------------------------------------------------------------------------
--  Aclida.Terminal High-Bounds Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Terminal_High_Bounds_Tests
--
--  Purpose: AUnit suite for text arguments whose bounds sit at the top of
--  Positive (Positive'Last .. Positive'Last).  A UTF_8_String may have any
--  bounds; every Aclida.Terminal result has a lower bound of 1 (ADR-0045,
--  "String bounds").  The arguments are one octet long: nothing large is
--  allocated.

with AUnit.Test_Suites;

package Aclida_Terminal_High_Bounds_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Terminal_High_Bounds_Tests;
