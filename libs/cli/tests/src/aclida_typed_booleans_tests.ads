-------------------------------------------------------------------------------
--  Aclida_Typed_Booleans_Tests - Typed Boolean positionals and options
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Typed_Booleans_Tests
--
--  Purpose: AUnit suite for the typed Boolean argument and option factories
--           Create_Argument / Create_Option of
--           Aclida.CLI.Types.Constrained.Booleans (llr_40_typed_booleans.1
--           to .9). Every test goes through the public path: it declares a
--           Boolean on a root command, runs an argv in process through the
--           captured sinks, and reads the value through the captured handle
--           (ADR-0015: never by name or index).
--
--  Requirements Coverage: llr_40_typed_booleans.1 to .9
--  External Effects: none beyond the process-wide alias storage of the
--                    Boolean instantiation (Bool_Enums), which is shared
--                    by every declaration of that instantiation.
--  Thread Safety: Not thread-safe (library-level captured state).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Typed_Booleans_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Typed_Booleans_Tests;
