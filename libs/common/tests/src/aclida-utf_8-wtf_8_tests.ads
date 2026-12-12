-------------------------------------------------------------------------------
--  Aclida.UTF_8.WTF_8_Tests - Unit Tests for WTF-8 and the UTF-16 walk
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.UTF_8.WTF_8 (Is_WTF_8, To_UTF_16, From_UTF_16) and
--  for Aclida.UTF_16_Walk (text, scalar count and raw octets of UTF-16 units).
--
--  @description
--  The vectors are exact octet and code unit values: an unpaired surrogate
--  gives ED A0 80 (D800) or ED B0 80 (DC00), a pair gives its four-octet form,
--  and the text of an unpaired surrogate is one U+FFFD (EF BF BD). The tests
--  are pure functions and run on every host.

with AUnit.Test_Suites;

package Aclida.UTF_8.WTF_8_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.UTF_8.WTF_8_Tests;
