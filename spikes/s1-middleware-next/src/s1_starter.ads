-------------------------------------------------------------------------------
--  S1_Starter - a middleware that runs a whole inner stage (test support)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: S1_Starter
--
--  Purpose: Nested-run scenario of the S1 scenario driver. Starter is a
--  middleware. It runs a complete inner stage (its own Run_Record, its own
--  Machine) before it calls Next on its own chain. Inner_Result keeps the
--  inner outcome for the scenario check.
--
--  Design Notes:
--    Test support only; it lives outside the proved core. Library-level so
--    that Starter'Access fits the library-level middleware access type.
--
--  External Effects: None.
--  Thread Safety:    Not thread-safe (test support, one scenario at a time).
--  SPARK Status:     Off.

with S1_Driver;

package S1_Starter
  with SPARK_Mode => Off
is

   Inner_Trace_Expected : constant String := "E1 H HR R1 P";

   Inner_Result : S1_Driver.Stage_Result;

   procedure Starter (Next : in out S1_Driver.Continuation);

end S1_Starter;
