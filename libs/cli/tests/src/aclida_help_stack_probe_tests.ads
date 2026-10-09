-------------------------------------------------------------------------------
--  Aclida_Help_Stack_Probe_Tests - Production --help path on an 8 MiB stack
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Help_Stack_Probe_Tests
--
--  Purpose:
--    Guard the AoRTE regression that Track 2 / W2-RL fixed (A20) and the
--    opaque-handle design of W2-RL2 (A22): the help IR is 12-31 MB, so
--    neither the production --help path nor the public Builder / Renderer
--    handle API may place it on the caller's stack.  This suite runs the
--    full Run (Root, Argv) path for the root and for a sub-command inside a
--    task whose stack is limited to 8 MiB (the default main-thread stack on
--    macOS and the reviewer's probe budget), with categories so the Options
--    section carries groups and entries, and drives Help.Builder +
--    Help.Renderer over an owning handle on the same 8 MiB budget.
--
--  Design Notes:
--    A task with Storage_Size => 8 * 1024 * 1024 is used rather than an
--    e2e ulimit so every anystrings backend exercises it through
--    libs/cli/tests/scripts/run-all-backends.sh.  A Storage_Error raised in
--    the task is recorded, not propagated, so the enclosing assertion can
--    report the failure with a readable message.
--
--  External Effects: Runs Root.Run into in-memory Capture sinks
--  Thread Safety: The probe is a single task that completes before the
--    assertions read its results (task scope).
--  SPARK Status: Not Applicable (test code).
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)

with AUnit.Test_Suites;

package Aclida_Help_Stack_Probe_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Help_Stack_Probe_Tests;
