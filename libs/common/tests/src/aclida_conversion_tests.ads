-------------------------------------------------------------------------------
--  Aclida_Conversion_Tests - Unit Tests for Aclida.Conversion
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the Aclida.Conversion package (Vaton wrapper).
--
--  @description
--  Tests string-to-number conversion operations:
--  - Valid integer conversions (positive, negative, zero)
--  - Valid float conversions (decimal, scientific notation)
--  - Invalid input handling (empty, malformed, non-numeric)
--  - Boundary values (type limits)
--  - Integration with Aclida.Results

with AUnit.Test_Suites;

package Aclida_Conversion_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Conversion_Tests;
