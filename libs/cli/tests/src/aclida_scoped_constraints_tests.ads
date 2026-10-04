-------------------------------------------------------------------------------
--  Aclida_Scoped_Constraints_Tests - Command-scoped constraints
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Purpose:
--    Verify the scope of a constraint declared on a command (FUNC-VAL-017,
--    ADR-0034): evaluation in and out of scope, the non-inheritable
--    restriction, the unchanged global root-level registration, the
--    visibility check of the declaration, the scope queries, the unchanged
--    diagnostic and the Command IR ownership facet.
--
--  Responsibilities:
--    * Run-time evaluation only on the declaring command and, when
--      inheritable, its descendants
--    * Has_Unreachable_Member and the Add_Constraint precondition
--    * x-aclida-constraints on the declaring node, "recursive" marker
--
--  Requirements Verification:
--    @relation(FUNC-VAL-017) @relation(FUNC-VAL-003) @relation(REQ-IRJSON-021)
--
--  SPARK Status: Not applicable (test code)
-------------------------------------------------------------------------------

with AUnit.Test_Suites;

package Aclida_Scoped_Constraints_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Scoped_Constraints_Tests;
