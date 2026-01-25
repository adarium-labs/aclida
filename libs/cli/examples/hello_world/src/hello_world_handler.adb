-------------------------------------------------------------------------------
--  Hello World Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Hello_World_Handler is

   package IO renames Ada.Text_IO;

   procedure Handle_Greet (Context : in out Ctx.Execution_Context) is
   begin
      --  Check if a name argument was provided
      if Ctx.Argument_Count (Context) >= 1 then
         declare
            Name_Result : constant Ctx.Argument_Result :=
              Ctx.Get_Argument (Context, 1);
         begin
            IO.Put_Line ("Hello, " & Ctx.Get_Value (Name_Result) & "!");
         end;
      else
         IO.Put_Line ("Hello, World!");
      end if;
   end Handle_Greet;

end Hello_World_Handler;
