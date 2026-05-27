--------------------------------------------------------------------------------
--  Aclida.Defaults.Hooks - Hook System Capacity Constants
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults.Hooks
--
--  Purpose:
--    Centralise hook-system capacity bounds.  Provides a single reference
--    point for all hook-related configuration limits.
--
--  Responsibilities:
--    * Declare maximum hooks per named point (FUNC-CONF-001)
--    * Declare maximum total hooks across all points (FUNC-CONF-001)
--    * Declare maximum Hook_Context key-value entries (FUNC-CONF-001)
--
--  Design Notes:
--    These constants are the canonical declarations for the hook system.
--    Aclida.CLI.Hooks references them so that SPARK container capacity
--    types match their use site while still exposing a centralised
--    configuration surface.
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)

package Aclida.Defaults.Hooks
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Hook Capacity Bounds  @relation(FUNC-CONF-001)
   ---------------------------------------------------------------------------

   --  Maximum number of hooks registered at a single named point.
   Default_Max_Hooks_Per_Point : constant Positive := 16;

   --  Maximum total hooks across all points.
   --  10 points * 16 hooks per point = 160, capped at 128 for SPARK bounds.
   Default_Max_Total_Hooks : constant Positive := 128;

   --  Maximum entries in Hook_Context (scope-limited key-value store).
   Default_Max_Hook_Context_Entries : constant Positive := 16;

   ---------------------------------------------------------------------------
   --  Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Aggregated hook defaults for runtime override or generic instantiation.
   type Hooks_Defaults is record
      Max_Hooks_Per_Point      : Positive;
      Max_Total_Hooks          : Positive;
      Max_Hook_Context_Entries : Positive;
   end record;

   --  Default configuration initialised to framework standard values
   Default_Hooks_Config : constant Hooks_Defaults :=
     (Max_Hooks_Per_Point      => Default_Max_Hooks_Per_Point,
      Max_Total_Hooks          => Default_Max_Total_Hooks,
      Max_Hook_Context_Entries => Default_Max_Hook_Context_Entries);

end Aclida.Defaults.Hooks;
