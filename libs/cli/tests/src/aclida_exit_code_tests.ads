-------------------------------------------------------------------------------
--  Aclida_Exit_Code_Tests - Tests for Exit Code Declaration API
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Exit_Code_Tests
--
--  Purpose: AUnit test suite validating the exit code declaration API
--           (Add_Exit_Code / Set_Exit_Code_Style), per-command scoping,
--           Help IR surface (Section_Exit_Codes), terminal renderer output,
--           and runtime exit-code round-trip.
--
--  Requirements Verification:
--    @relation(REQ-EXIT-001) through @relation(REQ-EXIT-009)
--
--  Coverage map:
--    REQ-EXIT-002 : Add_Exit_Code append / replace / bound semantics.
--    REQ-EXIT-003 : Defaults constants reused (no parallel constants).
--    REQ-EXIT-004 : Style bundles (Plain 0/1/2/3/4, Sysexits 64..78, None).
--    REQ-EXIT-005 : Per-command scoping; no ancestor inheritance.
--    REQ-EXIT-006 : Section_Exit_Codes in Help IR, ascending code order.
--    REQ-EXIT-007 : Terminal renderer "Exit status:" determinism.
--    REQ-EXIT-008 : Runtime round-trip (declared code == requested code).
--
--  TDD note: Help IR and renderer tests assert the TARGET surface and are
--  the intended RED state until the Help.Builder/Renderer wiring lands.
--  They MUST COMPILE under every backend.

with AUnit.Test_Suites;

package Aclida_Exit_Code_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Exit_Code_Tests;
