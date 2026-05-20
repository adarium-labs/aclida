-------------------------------------------------------------------------------
--  Help Demo Handler - Command Handler for Help System Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Help;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Help_Demo_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Hlp renames Aclida.CLI.Help;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   type Help_Output_Format is (Terminal, Markdown, Man, Color);
   package Format_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Help_Output_Format);

   Format_Option : constant Args.Argument_Access :=
     Format_Options.Create_Option
       (Long_Name   => To_String_Type ("format"),
        Short_Name  => 'f',
        Description => To_String_Type ("Help output format"),
        Default     => Terminal);

   Input_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("input"),
        Short_Name  => 'i',
        Description => To_String_Type ("Input file to process"));

   Output_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("output"),
        Short_Name  => 'o',
        Description => To_String_Type ("Output file (default: stdout)"));

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   procedure Handle_Demo (Context : in out Ctx.Execution_Context);
   function Get_Help_Format (Value : Help_Output_Format) return Hlp.Help_Format;
   function Generate_Custom_Help
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Format : Hlp.Help_Format) return String;

end Help_Demo_Handler;
