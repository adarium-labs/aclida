-------------------------------------------------------------------------------
--  Aclida_Code_Point_Slice_Tests - Code-point slices of argv tokens (KI-046 L6)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Aclida.CLI.Code_Point_Slice.Slice driven directly: multibyte text before the
--  range and inside it, the clamp at the end, the empty and out-of-range
--  cases.  A byte-indexed slice fails the multibyte cases (the mutation check
--  of the study, section 11.5).

with AUnit.Test_Suites;

package Aclida_Code_Point_Slice_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Code_Point_Slice_Tests;
