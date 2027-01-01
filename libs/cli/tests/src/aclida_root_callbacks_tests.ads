-------------------------------------------------------------------------------
--  Aclida_Root_Callbacks_Tests - Callbacks on legacy and new roots (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Root_Callbacks_Tests
--
--  Purpose: Hooks and handlers run on a root command (KI-051 sub-lot K3 S3), on both kinds of root: the
--           legacy root made by New_Root_Command and the root made by Initialize. The same scenario runs on
--           each kind, with the same exact assertions: the hooks of the named points On_Pre_Handler,
--           On_Post_Handler and On_Finalize are called the exact number of times, in the exact order, with the
--           exit code the handler chose; the main command and a sub-command run their handler with the exit code
--           it sets. A new root, after Destroy and Initialize, runs its hooks only when they are registered
--           again: the calls of the previous life are not replayed.
--
--           Middleware is not part of this suite: a root command offers no middleware registration
--           (Register_Middleware belongs to the execution engine, which a root does not expose).
--
--  Requirements Coverage: none yet. Each test carries a "K3:" comment naming the backlog requirement it will
--                         cover; they are promoted in sub-lot S4.
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Root_Callbacks_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Root_Callbacks_Tests;
