-------------------------------------------------------------------------------
--  Flags Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Handler body for the flags_demo example.
--  This procedure contains ZERO calls to Ctx.Get_Flag (FUNC-HCAA-005,
--  ADR-0015).  All flag state is read via the captured Flag_Access handles
--  declared in Flags_Demo_Handler.
--
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Flags_Demo_Handler is

   package IO renames Ada.Text_IO;

   procedure Handle_Flags (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      --  Read flag values through captured handles — no context lookups.
      --  Get_Flag is the value (False after --no-verbose); Is_Set only
      --  tells whether the flag appeared.
      --  @relation(FUNC-HCAA-003)
      Verbose_On : constant Boolean := Args.Get_Flag (Verbose_Flag);
      Debug_On   : constant Boolean := Args.Get_Flag (Debug_Flag);
      Force_On   : constant Boolean := Args.Get_Flag (Force_Flag);
      Quiet_On   : constant Boolean := Args.Get_Flag (Quiet_Flag);
      Special_On : constant Boolean := Args.Get_Flag (Short_Only_Flag);
   begin
      IO.Put_Line ("=== Flags Demo Output ===");
      IO.New_Line;

      --  Show verbose flag state (negatable: --verbose or --no-verbose)
      IO.Put ("Verbose mode: ");
      if Verbose_On then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      --  Show debug flag state (negatable: --debug or --no-debug)
      IO.Put ("Debug mode:   ");
      if Debug_On then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      --  Show force flag state (non-negatable: only --force)
      IO.Put ("Force mode:   ");
      if Force_On then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      --  Show quiet flag state (hidden default)
      IO.Put ("Quiet mode:   ");
      if Quiet_On then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      --  Show short-only flag state (-S, no long name)
      IO.Put ("Special mode: ");
      if Special_On then
         IO.Put_Line ("ENABLED");
      else
         IO.Put_Line ("disabled");
      end if;

      IO.New_Line;
      IO.Put_Line ("Try: flags_demo --verbose --debug");
      IO.Put_Line ("Try: flags_demo --no-verbose --force");
      IO.Put_Line ("Try: flags_demo -S (short-only flag, no long form)");
      IO.Put_Line ("Try: flags_demo --help (to see flag definitions)");

   end Handle_Flags;

end Flags_Demo_Handler;
