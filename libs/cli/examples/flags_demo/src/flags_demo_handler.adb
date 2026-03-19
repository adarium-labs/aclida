-------------------------------------------------------------------------------
--  Flags Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Flags_Demo_Handler is

   package IO renames Ada.Text_IO;

   procedure Handle_Flags (Context : in out Ctx.Execution_Context) is
      --  Access flags from the execution context
      Verbose_Set : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("verbose"));
      Debug_Set   : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("debug"));
      Force_Set   : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("force"));
      Quiet_Set   : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("quiet"));
   begin
      IO.Put_Line ("=== Flags Demo Output ===");
      IO.New_Line;

      --  Show verbose flag state (negatable: --verbose or --no-verbose)
      IO.Put ("Verbose mode: ");
      if Verbose_Set then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      --  Show debug flag state (negatable: --debug or --no-debug)
      IO.Put ("Debug mode:   ");
      if Debug_Set then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      --  Show force flag state (non-negatable: only --force)
      IO.Put ("Force mode:   ");
      if Force_Set then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      --  Show quiet flag state (hidden default)
      IO.Put ("Quiet mode:   ");
      if Quiet_Set then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      --  Show short-only flag state (no long name, looked up by "S")
      declare
         Special_Set : constant Boolean :=
           Ctx.Get_Flag (Context, To_String_Type ("S"));
      begin
         IO.Put ("Special mode: ");
         if Special_Set then
            IO.Put_Line ("ENABLED");
         else
            IO.Put_Line ("disabled");
         end if;
      end;

      IO.New_Line;
      IO.Put_Line ("Try: flags_demo --verbose --debug");
      IO.Put_Line ("Try: flags_demo --no-verbose --force");
      IO.Put_Line ("Try: flags_demo -S (short-only flag, no long form)");
      IO.Put_Line ("Try: flags_demo --help (to see flag definitions)");

   end Handle_Flags;

end Flags_Demo_Handler;
