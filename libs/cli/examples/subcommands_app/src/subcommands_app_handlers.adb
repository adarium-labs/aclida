-------------------------------------------------------------------------------
--  Subcommands App Handlers - Library-level Command Handlers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Subcommands_App_Handlers is

   package IO renames Ada.Text_IO;

   ---------------------------------------------------------------------------
   --  Simulated Configuration Store
   ---------------------------------------------------------------------------

   type Config_Item is record
      Key   : access constant String;
      Value : access constant String;
   end record;

   Config_Store : constant array (1 .. 5) of Config_Item :=
     [1 => (new String'("database.host"), new String'("localhost")),
      2 => (new String'("database.port"), new String'("5432")),
      3 => (new String'("database.name"), new String'("myapp")),
      4 => (new String'("app.debug"), new String'("false")),
      5 => (new String'("app.log_level"), new String'("info"))];

   ---------------------------------------------------------------------------
   --  Handler Implementations
   ---------------------------------------------------------------------------

   procedure Handle_Get (Context : in out Ctx.Execution_Context) is
      --  For this demo, we get the first positional argument by index
      Key_Result : constant Ctx.Argument_Result :=
        Ctx.Get_Argument (Context, 1);
   begin
      if not Ctx.Has_Value (Key_Result) then
         IO.Put_Line ("Error: Missing key argument");
         IO.Put_Line ("Usage: subcommands_app get <key>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Key : constant String := Ctx.Get_Value (Key_Result);
      begin
         for Item of Config_Store loop
            if Item.Key.all = Key then
               IO.Put_Line (Item.Key.all & " = " & Item.Value.all);
               return;
            end if;
         end loop;

         IO.Put_Line ("Error: Key '" & Key & "' not found");
         Ctx.Set_Exit_Code (Context, 1);
      end;
   end Handle_Get;

   procedure Handle_Set (Context : in out Ctx.Execution_Context) is
      Key_Result   : constant Ctx.Argument_Result :=
        Ctx.Get_Argument (Context, 1);
      Value_Result : constant Ctx.Argument_Result :=
        Ctx.Get_Argument (Context, 2);
   begin
      if not Ctx.Has_Value (Key_Result) then
         IO.Put_Line ("Error: Missing key argument");
         IO.Put_Line ("Usage: subcommands_app set <key> <value>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      if not Ctx.Has_Value (Value_Result) then
         IO.Put_Line ("Error: Missing value argument");
         IO.Put_Line ("Usage: subcommands_app set <key> <value>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Key   : constant String := Ctx.Get_Value (Key_Result);
         Value : constant String := Ctx.Get_Value (Value_Result);
      begin
         --  Find and update (simulated)
         for Item of Config_Store loop
            if Item.Key.all = Key then
               IO.Put_Line ("Updated: " & Key & " = " & Value);
               IO.Put_Line ("(Previous value: " & Item.Value.all & ")");
               return;
            end if;
         end loop;

         IO.Put_Line ("Created: " & Key & " = " & Value);
      end;
   end Handle_Set;

   procedure Handle_List (Context : in out Ctx.Execution_Context) is
      Show_All : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("all"));
   begin
      IO.Put_Line ("=== Configuration ===");
      IO.New_Line;

      if Show_All then
         IO.Put_Line ("All configuration values:");
      else
         IO.Put_Line ("User configuration values:");
      end if;

      IO.New_Line;

      for Item of Config_Store loop
         IO.Put_Line ("  " & Item.Key.all & " = " & Item.Value.all);
      end loop;

      IO.New_Line;
      if not Show_All then
         IO.Put_Line ("(Use --all to show default values)");
      end if;
   end Handle_List;

end Subcommands_App_Handlers;
