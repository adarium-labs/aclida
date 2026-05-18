-------------------------------------------------------------------------------
--  Flags Demo Handler - Command Handler for Flags Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package provides the handler for the flags_demo example,
--  demonstrating flag access patterns using the captured-handle pattern
--  (FUNC-HCAA-001, FUNC-HCAA-003, ADR-0015).
--
--  All five flag handles are declared here so both flags_demo.adb (which
--  registers them with the Root_Command) and flags_demo_handler.adb (which
--  reads them) share the same allocated Flag objects.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with String_Types; use String_Types;

package Flags_Demo_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;

   ---------------------------------------------------------------------------
   --  Captured Flag Handles  (Registration Site)
   --
   --  Declared here so flags_demo.adb can register them with Add_Flag and
   --  this handler body can read them without any Ctx.Get_Flag call.
   --
   --  @relation(FUNC-HCAA-001)
   --  @relation(FUNC-HCAA-003)
   ---------------------------------------------------------------------------

   --  Negatable flag: --verbose or --no-verbose
   --  @relation(FUNC-HCAA-001)
   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   --  Negatable flag: --debug or --no-debug
   --  @relation(FUNC-HCAA-001)
   Debug_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("debug"), Short_Name => 'd', Description => To_String_Type ("Enable debug mode"));

   --  Non-negatable flag: only --force (not --no-force)
   --  @relation(FUNC-HCAA-001)
   Force_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("force"),
        Short_Name  => 'f',
        Description => To_String_Type ("Force operation without confirmation"),
        No_Negation => True);

   --  Flag with hidden default value in help
   --  @relation(FUNC-HCAA-001)
   Quiet_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name          => To_String_Type ("quiet"),
        Short_Name         => 'q',
        Description        => To_String_Type ("Suppress non-essential output"),
        Hide_Default_Value => True);

   --  Short-only flag: only -S (no long name)
   --  @relation(FUNC-HCAA-001)
   Short_Only_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Short_Name => 'S', Description => To_String_Type ("Enable special mode (short-only)"), No_Negation => True);

   ---------------------------------------------------------------------------
   --  Handler
   --
   --  Reads all flag handles exclusively — zero Ctx.Get_Flag calls.
   --  @relation(FUNC-HCAA-003)
   --  @relation(FUNC-HCAA-005)
   ---------------------------------------------------------------------------

   procedure Handle_Flags (Context : in out Ctx.Execution_Context);

end Flags_Demo_Handler;
