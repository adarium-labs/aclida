-------------------------------------------------------------------------------
--  Aclida_Help_Topic_Tests - Tests for the Help Topics feature
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Help_Topic_Tests
--
--  Purpose: AUnit test suite validating the Help Topics feature: declared
--           help-only entries (Mode_Topic, Make_Topic), the Run dispatch
--           bypass (raw long-description emission), the Help IR
--           Section_Topics surface, the terminal "Topics:" rendering, the
--           built-in help routing, TAB completion annotation, and the
--           REQ-TOPIC-009 missing-handler runtime diagnostic.
--
--  Requirements Verification:
--    @relation(REQ-TOPIC-001) through @relation(REQ-TOPIC-009)
--
--  Coverage map:
--    REQ-TOPIC-002 : Mode_Topic literal distinct; Is_Topic_Mode predicate.
--    REQ-TOPIC-003 : Make_Topic factory postconditions + default parameters;
--                    handler attachment prevented on topics.
--    REQ-TOPIC-004 : Dispatch bypass via Run(Argv): Exit_Success, hooks not
--                    invoked, help rendering not re-entered.
--    REQ-TOPIC-005 : Section_Topics opt-in population (builder level).
--    REQ-TOPIC-006 : "Topics:" terminal section format (definition list
--                    style, hidden excluded, no extra decoration).
--    REQ-TOPIC-007 : Built-in help routing (app help <topic> / <command> /
--                    unknown / no-args).
--    REQ-TOPIC-008 : Completion includes topics with "(topic)" annotation.
--    REQ-TOPIC-009 : Handler-less leaf diagnostic; bare group shows help;
--                    topics never trigger the diagnostic.
--
--  TDD note (phase 4, spec-to-test): the suite is the intended RED state
--  until the phase-6 bodies land (builder/renderer/completion wiring, the
--  REQ-TOPIC-009 diagnostic, the REQ-TOPIC-004 bypass and the Run(Argv)
--  argv re-threading).  The Run (Root, Argv) overload currently IGNORES the
--  Argv parameter (temporary shim delegating to the parameterless Run), so
--  Run-level tests behave as against an EMPTY process argv.  Every test
--  MUST COMPILE under every backend; assertion failures are the intended
--  failing-first state.  Observed phase-4 baseline: 13 RED, 19 GREEN —
--  per-suite expected states are documented in the suite bodies.
--
--  Test-strategy note (tech-spec §7.3): byte-level output assertions for a
--  dispatched topic (REQ-TOPIC-004 "stdout equals the long description
--  exactly") cannot be expressed in-process: the terminal sinks write to
--  the process's standard handles and no fd-level Dup/Dup2 exists in the
--  GNAT runtime.  Output contracts are therefore pinned here at the
--  return-value surfaces (Generate_Help / Renderer.Render / Help.Builder),
--  and at the Run level via exit codes and hook non-invocation.  Run-level
--  byte capture belongs to the phase-6 harness (or an fd-redirection
--  follow-up with a portability win).

with AUnit.Test_Suites;

package Aclida_Help_Topic_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Help_Topic_Tests;
