-------------------------------------------------------------------------------
--  Aclida_UTF8_Test_Text_Tests - Latin-1 projection oracle of the test suites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_UTF8_Test_Text_Tests
--
--  Purpose: AUnit suite of the test-support helper Aclida_UTF8_Test_Text.To_Latin_1, the oracle that
--           several suites use to compare a UTF-8 text with its Latin-1 projection. The expected
--           values are those of the former anystrings To_Latin_1 (pin c5ca8f6).

with AUnit.Test_Suites;

package Aclida_UTF8_Test_Text_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_UTF8_Test_Text_Tests;
