-------------------------------------------------------------------------------
--  Aclida - Environment Variable Mapping Example
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Env_Mapping_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   procedure Register_Constraints;

   Token_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => "token",
        Short_Name  => 't',
        Description => "API token used for authentication.");

   Output_Dir_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => "output-dir",
        Short_Name  => 'o',
        Description => "Output directory for build artifacts.");

   Log_Level_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name => "log-level", Description => "Log verbosity level.");

   --  Repeatable: one directory per --search-path occurrence; a
   --  colon-delimited environment value decodes to one value per entry.
   Search_Path_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => "search-path",
        Description => "Colon-delimited search directories.",
        Occurrences => Args.Repeatable);

   procedure Handle_Env_Mapping (Context : in out Ctx.Execution_Context);

end Env_Mapping_Handler;
