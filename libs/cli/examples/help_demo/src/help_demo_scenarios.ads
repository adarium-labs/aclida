-------------------------------------------------------------------------------
--  Help Demo Scenarios - New Help-Pipeline Public API Demonstrations
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Help_Demo_Scenarios
--
--  Purpose:
--    Groups all seven demonstration scenarios for the new help-pipeline
--    customization API into a single package.  Each scenario builds an
--    independent Root_Command, applies a specific customization, calls
--    Generate_Help, and prints the result to Ada.Text_IO output.
--
--  Responsibilities:
--    * Scenario 1 -- Default rendering (Width => 80)           @relation(FUNC-HELP-001)
--    * Scenario 2 -- Custom section order (Examples before Options)
--                                                               @relation(FUNC-HELP-004)
--    * Scenario 3 -- Hide a section (Section_See_Also)         @relation(FUNC-HELP-004)
--    * Scenario 4 -- Custom section renderer (ASCII-box for Description)
--                                                               @relation(FUNC-HELP-004)
--    * Scenario 5 -- Group display priority (option categories) @relation(FUNC-HELP-009)
--    * Scenario 6 -- Width variation (40 vs 120)               @relation(FUNC-HELP-001)
--    * Scenario 7 -- Legacy String-returning Generate_Help overload
--                                                               @relation(FUNC-HELP-001)
--
--  Design Notes:
--    All scenarios will raise Program_Error when RUN because Phase 6 stub
--    bodies have not been written yet.  This is expected TDD "red" state.
--    The example is intended to validate that the Phase 3 public API surface
--    compiles correctly and is ergonomic for end users.
--
--  External Effects: Writes to Ada.Text_IO standard output
--  Thread Safety: Single-threaded (called from main procedure only)
--  SPARK Status: Not Applicable (example application)

package Help_Demo_Scenarios is

   --  Run all seven scenarios sequentially.
   --  Each scenario is preceded by a banner line for readability.
   procedure Run_All_Scenarios;

end Help_Demo_Scenarios;
