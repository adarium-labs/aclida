-------------------------------------------------------------------------------
--  Subcommands App Handlers - Library-level Command Handlers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates the CAPTURED-HANDLE pattern for positional argument and flag
--  access (FUNC-HCAA-001..005):
--
--    - Key_Arg.Is_Set / Args.Get_Value (Key_Arg)   — positional key argument
--    - Value_Arg.Is_Set / Args.Get_Value (Value_Arg) — positional value argument
--    - All_Flag.Is_Set                               — boolean flag
--
--  No by-name (Ctx.Get_Argument / Ctx.Get_Flag) or index-based
--  (Ctx.Get_Argument (N)) lookups are used anywhere in this body.
--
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
      pragma Unreferenced (Context);
   begin
      --  Read key through captured handle — no by-name / by-index Ctx lookup.
      --  @relation(FUNC-HCAA-002)
      if not Key_Arg.Is_Set then
         IO.Put_Line ("Error: Missing key argument");
         IO.Put_Line ("Usage: subcommands_app get <key>");
         return;
      end if;

      declare
         Key : constant String := To_Latin_1 (Args.Get_Value (Key_Arg));
      begin
         for Item of Config_Store loop
            if Item.Key.all = Key then
               IO.Put_Line (Item.Key.all & " = " & Item.Value.all);
               return;
            end if;
         end loop;

         IO.Put_Line ("Error: Key '" & Key & "' not found");
      end;
   end Handle_Get;

   procedure Handle_Set (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      --  Read key and value through captured handles.
      --  @relation(FUNC-HCAA-002)
      if not Key_Arg.Is_Set then
         IO.Put_Line ("Error: Missing key argument");
         IO.Put_Line ("Usage: subcommands_app set <key> <value>");
         return;
      end if;

      if not Value_Arg.Is_Set then
         IO.Put_Line ("Error: Missing value argument");
         IO.Put_Line ("Usage: subcommands_app set <key> <value>");
         return;
      end if;

      declare
         Key   : constant String := To_Latin_1 (Args.Get_Value (Key_Arg));
         Value : constant String := To_Latin_1 (Args.Get_Value (Value_Arg));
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
      pragma Unreferenced (Context);

      --  Read flag state through captured handle — no Ctx.Get_Flag call.
      --  @relation(FUNC-HCAA-003)
      Show_All : constant Boolean := All_Flag.Is_Set;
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
