-------------------------------------------------------------------------------
--  Aclida_Conversion_Golden_Tests - Golden outputs of the conversion paths
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  KI-046 L5 and L6: the outputs of Split_By_Delimiter, Parse_And_Validate
--  and the diagnostic rendering over multibyte and U+FFFD values are pinned
--  as committed golden files under libs/cli/tests/golden/.  The same file must
--  match on every anystrings back end.  Set ACLIDA_GOLDEN_CAPTURE to rewrite
--  the files instead of comparing (a deliberate, reviewed act).

with AUnit.Test_Suites;

package Aclida_Conversion_Golden_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Conversion_Golden_Tests;
