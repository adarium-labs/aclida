-------------------------------------------------------------------------------
--  Aclida_Predicate_Handle_Tests - Opaque prerequisite predicate handles (ADR-0042)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Purpose: the opaque handle that carries a prerequisite predicate. A handle
--           made by To_Handle calls the predicate it was made from; No_Handle
--           is null; two handles from the same 'Access are equal, handles from
--           distinct predicates are not.
--
--  Requirements Coverage: llr_2_cmd_prerequisites.9
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Predicate_Handle_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Predicate_Handle_Tests;
