-------------------------------------------------------------------------------
--  Aclida_Delimited_Boundary_Tests - Boundaries of delimited values (KI-046 7.3)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Split_Delimited and Field_Count_Up_To at the limits M in {1, 2, 64, 512},
--  the field spans, the single-field and empty paths, and the continuation
--  tokens of a variadic delimited option at Max_Values = 256 (255, 256 and
--  257 fields over two and three argv tokens).

with AUnit.Test_Suites;

package Aclida_Delimited_Boundary_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Delimited_Boundary_Tests;
