-------------------------------------------------------------------------------
--  Env Vars Example - Standalone Typed Environment Variables (TYPED-ENV-VARS)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates standalone Environment_Variable entities (FUNC-ENV-001..013)
--  plus FUNC-CE-001 enum aliases and FUNC-ENV-011 sensitive masking.
--
--  Captured-handle pattern (ADR-0015): factories execute at library-level
--  elaboration of Env_Vars_Handler; the captured Argument_Access handles are
--  then registered with the Root_Command. The handler body reads values
--  through those handles -- no Ctx.Get_Argument / Get_Option lookups.
--
--  Requirements: FUNC-ENV-002, FUNC-ENV-005, FUNC-ENV-007, FUNC-ENV-010,
--                FUNC-ENV-011, FUNC-ENV-013, FUNC-CE-001
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types; use String_Types;
with Aclida.CLI.Commands.Root_Command;
with Env_Vars_Handler;

procedure Env_Vars is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handler renames Env_Vars_Handler;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("env_vars"),
        Description => To_String_Type ("Standalone typed environment variables across constrained families"),
        Handler     => Handler.Handle_Report'Access);

   Exit_Status : Root.Exit_Code;

begin
   Root.Set_Version (App, To_String_Type ("0.1.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));
   Root.Set_Env_Section_In_Help (App, True);

   --  Registration order preserved (FUNC-ENV-013); help section groups by category.
   Root.Add_Environment_Variable (App, Handler.PORT_Var);
   Root.Add_Environment_Variable (App, Handler.LOG_LEVEL_Var);
   Root.Add_Environment_Variable (App, Handler.API_TOKEN_Var);
   Root.Add_Environment_Variable (App, Handler.FORCE_COLOR_Var);
   Root.Add_Environment_Variable (App, Handler.ENABLE_CACHE_Var);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Env_Vars;
