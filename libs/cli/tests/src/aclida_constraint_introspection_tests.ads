-------------------------------------------------------------------------------
--  Aclida_Constraint_Introspection_Tests - Rule origin, members, Describe
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Purpose: Exactly_One evaluation, Typed_Rule.Origin / Members for every
--  relationship helper, and the Describe trees of the value-driven helpers
--  and of composed generic rules (ADR-0033 §9).
--
--  Requirements Verification:
--    @relation(FUNC-VAL-003) @relation(FUNC-VAL-011) @relation(FUNC-VAL-014)

with AUnit.Test_Suites;

package Aclida_Constraint_Introspection_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Constraint_Introspection_Tests;
