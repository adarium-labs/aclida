-------------------------------------------------------------------------------
--  Telemetry_Handlers - Command Handlers for Telemetry Example
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package demonstrates the captured-handle pattern (FUNC-HCAA-001..005):
--  1. Factory functions (Create_Argument / New_Flag) return access values.
--     These are captured as library-level constants below.
--  2. The handles are registered with the Root_Command (Add_Option / Add_Flag).
--  3. At run-time the parser populates the objects the handles point to.
--  4. Inside the handler body, values are read DIRECTLY through the captured
--     handles -- no Ctx.Get_Argument / Get_Option / Get_Flag calls.
--
--  The handles are also visible to telemetry hooks (see Telemetry_Hooks),
--  which read argument/flag values directly via the same handles rather than
--  through Execution_Context metadata.  This follows FUNC-VCAR-XXX:
--  metadata is reserved for framework-level and computed data, not for
--  passing argument values between handler and hook.
--
--  Requirements:
--    FUNC-HCAA-001..005  -- captured-handle pattern
--    FUNC-HOOK-001..007  -- expanded hook points
--    FUNC-VCAR-XXX       -- validation-callback argument reference
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Telemetry_Handlers is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Captured Handles for the 'deploy' Subcommand
   ---------------------------------------------------------------------------

   --  Positional argument: the target environment (production, staging, dev)
   --  @relation(FUNC-HCAA-001)
   Environment_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("env"),
        Description => To_String_Type ("Target environment (production, staging, dev)"),
        Arity_In    => Args.Required_Single_Arity);

   --  Dry-run flag: skip actual deployment, just show what would happen
   --  @relation(FUNC-HCAA-001)
   Dry_Run_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("dry-run"),
        Short_Name  => 'd',
        Description => To_String_Type ("Show what would be deployed without deploying"));

   --  Verbose flag: enable detailed output
   --  @relation(FUNC-HCAA-001)
   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   ---------------------------------------------------------------------------
   --  Command Handlers
   ---------------------------------------------------------------------------

   --  Handler for 'deploy' command -- reads captured handles and stores
   --  only the computed deployment result in Execution_Context metadata.
   procedure Handle_Deploy (Context : in out Ctx.Execution_Context);

   --  Handler for 'status' command
   procedure Handle_Status (Context : in out Ctx.Execution_Context);

end Telemetry_Handlers;
