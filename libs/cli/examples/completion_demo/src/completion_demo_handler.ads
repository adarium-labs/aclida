-------------------------------------------------------------------------------
--  Completion Demo Handler - Command Handlers for Completion Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Enumerations;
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

   --  FUNC-SHELL-014: a Repeatable option remains a TAB suggestion even after
   --  it has been matched; non-repeatable options are excluded once used.
   --  Tag_Option declares the Repeatable occurrence policy (ADR-0029) so
   --  Is_Repeatable is True in the completion engine.
   --  FUNC-SHELL-020 / FUNC-PARSE-015: it also declares the delimiters ','
   --  (canonical) and ';' (one word per occurrence, split on both), so
   --  "--tag quick,s<TAB>" keeps "quick," and completes the last field
   --  against the allowed values (quick, slow, debug).
   Tag_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("tag"),
        Short_Name  => 't',
        Description => To_String_Type ("Repeatable tag (suggested again even after use)"),
        Arity_In    => Aclida.CLI.Arity.One_Plus,
        Delimiters  => To_String_Type (",;"),
        Occurrences => Args.Repeatable);

   --  FUNC-SHELL-020 AC3/AC4 / FUNC-PARSE-029: an optional-value enumeration
   --  (overload A: implicit value, no default).  A bare --color is a
   --  complete occurrence, so the next word never completes as a color;
   --  "--color=<TAB>" offers always, never, auto (declaration order).
   type Color_When is (Always, Never, Auto);

   package Colors is new Aclida.CLI.Types.Constrained.Enumerations (T => Color_When);

   Color_Option : constant Args.Argument_Access :=
     Colors.Create_Optional_Value_Option
       (Long_Name      => To_String_Type ("color"),
        Description    => To_String_Type ("Colorize the build log (a bare --color means always)"),
        Implicit_Value => Always);

   --  FUNC-SHELL-015: this option is registered on the 'project' (ancestor)
   --  command and, being Inheritable (the default), is offered when completing
   --  options at the end of the nested chain 'completion_demo project build --'.
   Project_Dir_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("project-dir"),
        Description => To_String_Type ("Root project directory (inherited by nested subcommands)"),
        Value_Hint  => Completion.Dir_Path);

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Generate (Context : in out Ctx.Execution_Context);
   procedure Handle_Inspect (Context : in out Ctx.Execution_Context);

   --  FUNC-SHELL-014 / 015 demo handlers.  The repeatable/inheritable policy is
   --  declared on Tag_Option / Project_Dir_Option above; these handlers only
   --  narrate the demo.
   procedure Handle_Project (Context : in out Ctx.Execution_Context);
   procedure Handle_Project_Build (Context : in out Ctx.Execution_Context);

end Completion_Demo_Handler;
