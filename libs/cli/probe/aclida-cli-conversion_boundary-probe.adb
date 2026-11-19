-------------------------------------------------------------------------------
--  Aclida.CLI.Conversion_Boundary - Whole-Value Conversion Seam (Probe Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Test-only body, compiled instead of src/aclida-cli-conversion_boundary.adb
--  when ACLIDA_CONVERSION_PROBE=enabled (aclida_cli.gpr maps the unit to this
--  file).  Same result as the production body; it also records the conversion,
--  its code points and the caller's site (Conversion_Probe).

with Aclida.CLI.Conversion_Probe;

package body Aclida.CLI.Conversion_Boundary
  with SPARK_Mode => Off
is

   function To_Wide
     (Source : String_Type;
      Site   : String := GNAT.Source_Info.Source_Location) return Wide_Wide_String
   is
      Result : constant Wide_Wide_String := To_Wide_Wide_String (Source);
   begin
      Aclida.CLI.Conversion_Probe.Record_Conversion (Result'Length, Site);
      return Result;
   end To_Wide;

end Aclida.CLI.Conversion_Boundary;
