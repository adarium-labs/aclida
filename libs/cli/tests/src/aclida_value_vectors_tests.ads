-------------------------------------------------------------------------------
--  Aclida_Value_Vectors_Tests - Unit Tests for the UTF-8 description vector
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Value_Vectors_Tests
--
--  Purpose: AUnit test suite for Aclida.CLI.Value_Vectors, the provable UTF-8
--    vector of one-of description texts (decision A-U5b-42): iteration,
--    cursors at the bounds, element access by index and cursor, replacement,
--    concatenation, clearing, first and last element, search, insertion,
--    deletion, appending and prepending, with exact and non-ASCII values.
--
--  Requirements Verification:
--    @covers none: support of the UTF-8 description vector (A-U5b-42)

with AUnit.Test_Suites;

package Aclida_Value_Vectors_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Value_Vectors_Tests;
