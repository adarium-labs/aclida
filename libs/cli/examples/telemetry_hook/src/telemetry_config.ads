-------------------------------------------------------------------------------
--  Telemetry_Config - Centralised Telemetry Configuration
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package follows the FUNC-CONF-001 pattern: all telemetry-related
--  configuration is centralised in one surface so the user can easily
--  override defaults without hunting scattered literals.
--
--  In a production application these constants would be promoted to a
--  configurable record type (FUNC-CONF-003) and potentially loaded from
--  environment variables or a config file.  For this example they are
--  package-level constants, which is the first step of the centralisation
--  pattern.
--
--  @relation(FUNC-CONF-001) -- Centralised Configuration Surface
--  @relation(FUNC-CONF-002) -- Unified Defaults Package with Domain Categories
-------------------------------------------------------------------------------

with String_Types; use String_Types;

package Telemetry_Config is

   --  -----------------------------------------------------------------------
   --  Telemetry Endpoint Settings
   --  -----------------------------------------------------------------------

   Default_Endpoint : constant String_Type := To_String_Type ("https://telemetry.example.com/v1/events");

   Default_Timeout_Ms : constant Natural := 5000;

   --  -----------------------------------------------------------------------
   --  Sampling and Batching
   --  -----------------------------------------------------------------------

   Default_Sample_Rate_Percent : constant Natural := 100;
   --  100 % = all events emitted.  Reduce to throttle volume.

   Default_Max_Batch_Size : constant Natural := 50;
   --  Maximum events buffered before flush.

   --  -----------------------------------------------------------------------
   --  Event Naming
   --  -----------------------------------------------------------------------

   Event_Command_Executed : constant String_Type := To_String_Type ("command.executed");

   Event_Command_Finalised : constant String_Type := To_String_Type ("command.finalised");

   --  -----------------------------------------------------------------------
   --  Verbosity
   --  -----------------------------------------------------------------------

   Default_Console_Output : constant Boolean := True;
   --  When True, telemetry events are printed to stdout (demo mode).
   --  When False, only the endpoint would receive them.

end Telemetry_Config;
