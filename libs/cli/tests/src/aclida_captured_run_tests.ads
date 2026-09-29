-------------------------------------------------------------------------------
--  Aclida_Captured_Run_Tests - In-process runs with captured output (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Captured_Run_Tests
--
--  Purpose: In-process integration layer (KI-010): full Run pipeline with
--           injected Capture sinks; exact stdout, stderr and exit code.
--           Completes the KI-003 criteria that were only checked through the
--           translation spy (exact `Validation failed:` / `--output: required
--           option is missing` text) and runs `completion --install` into a
--           scratch HOME (FUNC-PARSE-027 AC14).
--
--  Requirements Coverage: FUNC-CMD-022, FUNC-PARSE-026, FUNC-PARSE-027,
--                         FUNC-SHELL-016
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Captured_Run_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Captured_Run_Tests;
