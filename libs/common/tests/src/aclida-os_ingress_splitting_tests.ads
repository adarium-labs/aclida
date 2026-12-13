-------------------------------------------------------------------------------
--  Aclida.OS_Ingress_Splitting_Tests - Unit Tests for the Windows command-line split
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.OS_Ingress_Splitting: the split of a UTF-16 command
--  line into arguments with the GNAT 16 run-time grammar.
--
--  @description
--  The vectors are the 20 command lines measured on Windows
--  (workflow/utf8-u3w/win-probe/results.txt, ADA column) with the two
--  exceptions of the decisions A-U3w-2 (no wildcard expansion, apostrophes
--  kept) and O-U3w-2 (units kept as they are, unpaired surrogates included),
--  and the cases of the grammar: separators, quotes, backslashes, an unclosed
--  quote, the program name alone. The tests are pure functions and run on
--  every host.

with AUnit.Test_Suites;

package Aclida.OS_Ingress_Splitting_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.OS_Ingress_Splitting_Tests;
