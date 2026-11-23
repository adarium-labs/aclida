-------------------------------------------------------------------------------
--  Aclida_Constraint_Shapes_Tests - Rendered constraint errors, rule shapes (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Constraint_Shapes_Tests
--
--  Purpose: Public-path tests (Root_Command.Run with captured sinks) for the
--           rendered errors of typed rule shapes that the other constraint
--           suites do not reach: an unconditional forbidden argument, an
--           unconditional requirement of all and of one of several arguments,
--           a value condition and a presence condition that require one of
--           several arguments, a reversed mutual exclusion (the last
--           occurrence is the primary span) and a value rule with a custom
--           message (the value is the fault).
--
--  Requirements Coverage: llr_9_val.3, llr_9_val.13, llr_9_val.14,
--                         llr_9_val.15, llr_15_diagnostics.7
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Constraint_Shapes_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Constraint_Shapes_Tests;
