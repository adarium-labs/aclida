-------------------------------------------------------------------------------
--  S1_Starter - a middleware that runs a whole inner stage (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with S1_Machine;

package body S1_Starter
  with SPARK_Mode => Off
is

   procedure Starter (Next : in out S1_Driver.Continuation) is
      Inner : constant S1_Driver.Stage_Input :=
        (Count       => 1,
         Has_Handler => True,
         Mws         => [others => S1_Driver.Scripted'Access],
         Script      => [others => (others => <>)],
         Handler     => (Effect => S1_Driver.No_Effect, Raises => False),
         Hook        => S1_Machine.Hook_Ok,
         Pre_Stage   => False,
         Save_Token  => False,
         Escape      => False);
   begin
      S1_Driver.Execute_Stage (Inner, Inner_Result);
      S1_Driver.Proceed (Next);
   end Starter;

end S1_Starter;
