--------------------------------------------------------------------------------
--  Aclida.Defaults.Prerequisites - Prerequisite System Capacity Constants
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults.Prerequisites
--
--  Purpose:
--    Centralise prerequisite-system capacity bounds.  Provides a single
--    reference point for all prerequisite-related configuration limits.
--
--  Responsibilities:
--    * Declare maximum prerequisites per command (FUNC-CONF-001)
--
--  Design Notes:
--    These constants are the canonical declarations for the prerequisite
--    system.  Aclida.CLI.Prerequisites references them so that SPARK
--    container capacity types match their use site while still exposing
--    a centralised configuration surface.
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)

package Aclida.Defaults.Prerequisites
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Prerequisite Capacity Bounds  @relation(FUNC-CONF-001)
   ---------------------------------------------------------------------------

   --  Maximum number of prerequisites registered on a single command.
   Default_Max_Prerequisites_Per_Command : constant Positive := 16;

   ---------------------------------------------------------------------------
   --  Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Aggregated prerequisite defaults for runtime override or generic
   --  instantiation.
   type Prerequisites_Defaults is record
      Max_Prerequisites_Per_Command : Positive;
   end record;

   --  Default configuration initialised to framework standard values
   Default_Prerequisites_Config : constant Prerequisites_Defaults :=
     (Max_Prerequisites_Per_Command => Default_Max_Prerequisites_Per_Command);

end Aclida.Defaults.Prerequisites;
