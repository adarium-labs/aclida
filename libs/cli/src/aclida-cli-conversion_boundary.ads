-------------------------------------------------------------------------------
--  Aclida.CLI.Conversion_Boundary - Whole-Value Conversion Seam
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The one place where the CLI path converts a whole stored value to
--  Wide_Wide_String (code points).
--
--  @description
--  Every whole-value or whole-token conversion of the lexer, the count and
--  split of delimited values, the binding, the diagnostics, the completion,
--  the serialization and the help paths goes through To_Wide.  The production
--  body is the plain conversion and keeps no state.  The test scenario
--  ACLIDA_CONVERSION_PROBE=enabled replaces that body (libs/cli/probe) with one
--  that also counts the conversions and their code points; that body is in
--  the test build only.  The package is SPARK_Mode Off: its body is not
--  analysed by the proof.  The production body reads and writes no state, so
--  To_Wide has no global effect in the shipped build; the probe body does write
--  state, and no proof-analysed unit may depend on the probe build.
--
--  A private child: only the bodies of Aclida.CLI and of its descendants can
--  with it (no public interface exposes the seam, study section 7.1).
--
with GNAT.Source_Info;
with String_Types; use String_Types;

private package Aclida.CLI.Conversion_Boundary
  with SPARK_Mode => Off
is

   --  The code points of Source: To_Wide_Wide_String (Source), one conversion.
   --  Site is the caller's file:line (the default is evaluated at each call
   --  site); the production body ignores it, the probe body records it.
   function To_Wide
     (Source : String_Type;
      Site   : String := GNAT.Source_Info.Source_Location) return Wide_Wide_String;

end Aclida.CLI.Conversion_Boundary;
