-------------------------------------------------------------------------------
--  Positional Args Demo Handler - Command Handler Spec
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Handler for the positional_args_demo root command.
--  Demonstrates type-safe captured-handle access for all positional argument
--  kinds without Execution_Context name or index lookup.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with String_Types;

package Positional_Args_Demo_Handler is

   package Ctx renames Aclida.CLI.Context;
   use String_Types;

    --  Handler for the converter root command.
    --  Displays each positional argument's kind, declaration pattern, and value.
    procedure Handle_Convert (Context : in out Ctx.Execution_Context);

    --  Handler for the archive subcommand.
    --  Demonstrates variadic positional argument access (1..infinity).
    procedure Handle_Archive (Context : in out Ctx.Execution_Context);

    --  Handler for the root command (no positional args).
    --  Prints a brief welcome message listing available subcommands.
    procedure Handle_Root (Context : in out Ctx.Execution_Context);

 end Positional_Args_Demo_Handler;
