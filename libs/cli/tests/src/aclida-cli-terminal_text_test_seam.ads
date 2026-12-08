-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-only window on Aclida.CLI.Terminal_Seam.To_Text (utf8-string-type U4-T).
--
--  @description
--  Aclida.CLI.Terminal_Seam is a private child, so Aclida_Test_Terminal (a root
--  unit) cannot name it. This public child lives in the test crate only, and
--  forwards to the seam, so the test facade has the very contract of the
--  production conversion, including the fixed diagnostic above the limit.

with Aclida.UTF_8;
with String_Types;

package Aclida.CLI.Terminal_Text_Test_Seam
  with SPARK_Mode => Off
is

   --  Aclida.CLI.Terminal_Seam.To_Text.
   function To_Text (Item : String_Types.String_Type) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Terminal_Text_Test_Seam;
