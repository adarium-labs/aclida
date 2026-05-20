-------------------------------------------------------------------------------
--  Subcommands App Handlers - Library-level Command Handlers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Subcommands_App_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   Key_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("key"),
        Description => To_String_Type ("Configuration key"),
        Arity_In    => Args.Required_Single_Arity);

   Value_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("value"),
        Description => To_String_Type ("Configuration value"),
        Arity_In    => Args.Required_Single_Arity);

   All_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("all"), Short_Name => 'a', Description => To_String_Type ("Show all values"));

   procedure Handle_Get (Context : in out Ctx.Execution_Context);
   procedure Handle_Set (Context : in out Ctx.Execution_Context);
   procedure Handle_List (Context : in out Ctx.Execution_Context);

end Subcommands_App_Handlers;
