-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_WTF8_Kernel;

package body Aclida.UTF_8.WTF_8
  with SPARK_Mode
is

   --  The bodies are the ones of the private kernel, which holds the proofs (its contracts
   --  are stronger than the public ones).

   function To_UTF_16 (Raw : String) return Wide_String
   with
     Refined_Post =>
       To_UTF_16'Result'First = 1
       and then To_UTF_16'Result'Length <= Raw'Length
       and then To_UTF_16'Result = Aclida.UTF_8_WTF8_Kernel.To_UTF_16 (Raw)
   is
   begin
      return Aclida.UTF_8_WTF8_Kernel.To_UTF_16 (Raw);
   end To_UTF_16;

   function From_UTF_16 (Units : Wide_String) return String is
      Result : constant String := Aclida.UTF_8_WTF8_Kernel.From_UTF_16 (Units);
      Back   : constant Wide_String := To_UTF_16 (Result);
   begin
      pragma Assert (Back = Units);
      return Result;
   end From_UTF_16;

end Aclida.UTF_8.WTF_8;
