-------------------------------------------------------------------------------
--  Aclida.Style.Environment_Key_Test_Seam - test-only view of the environment key
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Test-only public child of Aclida.Style. It exposes Environment_Key.Key so
--  that the test crate can exercise the length limit with a small Limit
--  (O-U4-9). Not part of the library API; the body names the private package.

with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

package Aclida.Style.Environment_Key_Test_Seam
  with SPARK_Mode => Off
is

   --  Environment_Key.Key with the same contract.
   function Key (Value : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String
   with Pre => Limit <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

end Aclida.Style.Environment_Key_Test_Seam;
