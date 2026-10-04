-------------------------------------------------------------------------------
--  Aclida_Doc_Facts_Tests - Documentation facts in the Command IR
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Purpose:
--    Verify the documentation facts an application declares on
--    Root_Command (ADR-0035): license, contact, man-page header defaults,
--    per-command see-also / files / standards / bugs / history / custom
--    sections, and the derived info.description and built-in roles, as the
--    Command IR dump carries them; the declaration preconditions; the
--    unchanged --help output.
--
--  Requirements Verification:
--    @relation(FUNC-DOCF-001) @relation(FUNC-DOCF-002) @relation(FUNC-DOCF-003)
--    @relation(FUNC-DOCF-004) @relation(REQ-IRJSON-022)
--
--  SPARK Status: Not applicable (test code)
-------------------------------------------------------------------------------

with AUnit.Test_Suites;

package Aclida_Doc_Facts_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Doc_Facts_Tests;
