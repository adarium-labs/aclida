-------------------------------------------------------------------------------
--  Aclida CLI - Constrained Strings Demo Handler Body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Reads typed string values through captured handles only.
--  No Execution_Context name/index lookup is performed (FUNC-CS-010).
--

with Ada.Text_IO;
with String_Types;
with Constrained_Strings_Demo_Types;

package body Constrained_Strings_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Constrained_Strings_Demo_Types;
   use String_Types;

   ---------------------------------------------------------------------------
   --  Handle_Register
   ---------------------------------------------------------------------------

   procedure Handle_Register (Context : in out Ctx.Execution_Context) is
      --  Read values through the captured handles.        @relation(FUNC-CS-004)
      --  Types.Strings.Has_Value / Get_Value are the only access points;
      --  no Execution_Context.Get_Option_Or or similar is used here.

      Username_Set : constant Boolean := Types.Strings.Has_Value (Types.Username_Arg);

      Email_Set : constant Boolean := Types.Strings.Has_Value (Types.Email_Option);

      Format_Set : constant Boolean := Types.Strings.Has_Value (Types.Format_Option);

   begin
      IO.Put_Line ("=== register command ===");
      IO.New_Line;

      --  Username (positional argument)
      if Username_Set then
         IO.Put_Line ("  username : " & To_Latin_1 (Types.Strings.Get_Value (Types.Username_Arg)));
      else
         IO.Put_Line ("  username : (not provided)");
      end if;

      --  Email option
      if Email_Set then
         IO.Put_Line ("  email    : " & To_Latin_1 (Types.Strings.Get_Value (Types.Email_Option)));
      else
         IO.Put_Line ("  email    : (not provided)");
      end if;

      --  Format option (has default "text")
      if Format_Set then
         IO.Put_Line ("  format   : " & To_Latin_1 (Types.Strings.Get_Value (Types.Format_Option)));
      else
         IO.Put_Line ("  format   : text (default)");
      end if;

      IO.New_Line;
      IO.Put_Line ("Registration complete.");

      --  Suppress unused-parameter warning
      pragma Unreferenced (Context);
   end Handle_Register;

   ---------------------------------------------------------------------------
   --  Handle_Tag
   ---------------------------------------------------------------------------

   procedure Handle_Tag (Context : in out Ctx.Execution_Context) is
      --  Read values through captured handles.            @relation(FUNC-CS-004)

      Tag_Name_Set : constant Boolean := Types.Strings.Has_Value (Types.Tag_Name_Arg);

      Output_Set : constant Boolean := Types.Strings.Has_Value (Types.Output_Option);

   begin
      IO.Put_Line ("=== tag command ===");
      IO.New_Line;

      if Tag_Name_Set then
         IO.Put_Line ("  tag name : " & To_Latin_1 (Types.Strings.Get_Value (Types.Tag_Name_Arg)));
      else
         IO.Put_Line ("  tag name : (not provided)");
      end if;

      if Output_Set then
         IO.Put_Line ("  output   : " & To_Latin_1 (Types.Strings.Get_Value (Types.Output_Option)));
      else
         IO.Put_Line ("  output   : /tmp/svc.log (default)");
      end if;

      IO.New_Line;
      IO.Put_Line ("Tag applied.");

      pragma Unreferenced (Context);
   end Handle_Tag;

end Constrained_Strings_Demo_Handler;
