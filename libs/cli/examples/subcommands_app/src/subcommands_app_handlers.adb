-------------------------------------------------------------------------------
--  Subcommands App Handlers - Library-level Command Handlers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Subcommands_App_Handlers is

   package IO renames Ada.Text_IO;

   type String_Constant_Access is access constant String;

   type Config_Item is record
      Key   : String_Constant_Access;
      Value : String_Constant_Access;
   end record;

   Config_Store : constant array (1 .. 5) of Config_Item :=
     [1 => (new String'("database.host"), new String'("localhost")),
      2 => (new String'("database.port"), new String'("5432")),
      3 => (new String'("database.name"), new String'("myapp")),
      4 => (new String'("app.debug"), new String'("false")),
      5 => (new String'("app.log_level"), new String'("info"))];

   procedure Handle_Get (Context : in out Ctx.Execution_Context) is
   begin
      if not Strings.Has_Value (Key_Arg) then
         IO.Put_Line ("Error: Missing key argument");
         IO.Put_Line ("Usage: subcommands_app get <key>");
         return;
      end if;

      declare
         Key : constant String := To_Latin_1 (Strings.Get_Value (Key_Arg));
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
      pragma Unreferenced (Context);
   begin
      if not Strings.Has_Value (Key_Arg) then
         IO.Put_Line ("Error: Missing key argument");
         IO.Put_Line ("Usage: subcommands_app set <key> <value>");
         return;
      end if;

      if not Strings.Has_Value (Value_Arg) then
         IO.Put_Line ("Error: Missing value argument");
         IO.Put_Line ("Usage: subcommands_app set <key> <value>");
         return;
      end if;

      declare
         Key   : constant String := To_Latin_1 (Strings.Get_Value (Key_Arg));
         Value : constant String := To_Latin_1 (Strings.Get_Value (Value_Arg));
      begin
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
      pragma Unreferenced (Context);
      Show_All : constant Boolean := Args.Get_Flag (All_Flag);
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
