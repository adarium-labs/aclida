-------------------------------------------------------------------------------
--  Completion Demo Handler - Command Handlers for Completion Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Completion;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Completion_Demo_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Completion renames Aclida.CLI.Completion;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   procedure Register_Constraints;
   function Provide_Format_Completions (Incomplete : String_Type) return Completion.Completion_Result;

   Output_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("output"),
        Short_Name  => 'o',
        Description => To_String_Type ("Write generated output to a file"),
        Value_Hint  => Completion.File_Path);

   Format_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name           => To_String_Type ("format"),
        Short_Name          => 'f',
        Description         => To_String_Type ("Choose json, yaml, or text"),
        Completion_Provider => Provide_Format_Completions'Access);

   Config_Dir_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("config-dir"),
        Description => To_String_Type ("Inspect a shell configuration directory"),
        Value_Hint  => Completion.Dir_Path);

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Generate (Context : in out Ctx.Execution_Context);
   procedure Handle_Inspect (Context : in out Ctx.Execution_Context);

end Completion_Demo_Handler;
