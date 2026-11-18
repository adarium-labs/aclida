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
--  analysed by the proof, and the callers rely on the Global of To_Wide being
--  none (the production body reads no state and writes none).
--
with String_Types; use String_Types;

package Aclida.CLI.Conversion_Boundary
  with SPARK_Mode => Off
is

   --  The code points of Source: To_Wide_Wide_String (Source), one conversion.
   function To_Wide (Source : String_Type) return Wide_Wide_String;

end Aclida.CLI.Conversion_Boundary;
