-------------------------------------------------------------------------------
--  Aclida.CLI.Conversion_Probe - Conversion Counter (Test Scenario Only)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Counts the whole-value conversions made through Aclida.CLI.Conversion_Boundary
--  and the code points they convert (KI-046 study, section 7.1 and 7.2).
--
--  @description
--  This unit exists only in the ACLIDA_CONVERSION_PROBE=enabled scenario
--  (libs/cli/probe).  The production build has no such unit.

package Aclida.CLI.Conversion_Probe
  with SPARK_Mode => Off
is

   --  Called by the probe body of Conversion_Boundary.To_Wide once per conversion.
   procedure Record_Conversion (Code_Points : Natural);

   --  Number of conversions recorded since the last Reset.
   function Conversions return Long_Long_Integer;

   --  Sum of the code points converted since the last Reset.
   function Total_Code_Points return Long_Long_Integer;

   procedure Reset;

end Aclida.CLI.Conversion_Probe;
