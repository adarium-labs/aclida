-------------------------------------------------------------------------------
--  Advanced Parsing Handlers - Command Handlers for Deploy Tool
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates Sprint 2 handler patterns for unknown parameter
--  collection and typed option access.
--
--  Requirements Coverage:
--    - FUNC-PARSE-005: Conflict resolution strategy @relation(FUNC-PARSE-005)
--    - FUNC-PARSE-007: Unknown parameter handling @relation(FUNC-PARSE-007)
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with String_Types;

package Advanced_Parsing_Handlers is

   package Ctx renames Aclida.CLI.Context;
   use String_Types;

   --  Root command handler (when no subcommand is given)
   procedure Handle_Root (Context : in out Ctx.Execution_Context);

   --  deploy build: simple build with verbose support
   procedure Handle_Build (Context : in out Ctx.Execution_Context);

   --  deploy push: demonstrates unknown parameter collection
   --  (FUNC-PARSE-007) ÃÂÃÂ¢ÃÂÃÂÃÂÃÂ shows Has_Unknown_Parameters, Unknown_Parameter_Count,
   --  and Get_Unknown_Parameter for options not registered on the command.
   procedure Handle_Push (Context : in out Ctx.Execution_Context);

   --  deploy run: demonstrates typed integer option access
   --  Uses Port_Options.Has_Value and Get_Value for type-safe --port access.
   procedure Handle_Run (Context : in out Ctx.Execution_Context);

end Advanced_Parsing_Handlers;
