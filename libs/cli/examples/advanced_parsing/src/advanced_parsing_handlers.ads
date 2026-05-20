-------------------------------------------------------------------------------
--  Advanced Parsing Handlers - Command Handlers for Deploy Tool
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates handler patterns for:
--    - Unknown parameter collection (FUNC-PARSE-007): iterate and display
--    - Typed integer option access: Port_Options via captured Port_Option handle
--    - Typed enum positional argument: Build_Target via captured Build_Target_Arg handle
--    - Typed string positional argument: host via captured Host_Arg handle
--    - Flag access: Verbose_Flag, Force_Flag via captured Flag_Access handles
--
--  All argument values are read through captured handles declared here
--  (FUNC-HCAA-001..005).  No by-name context lookup is used.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with Advanced_Parsing_Types;
with String_Types; use String_Types;

package Advanced_Parsing_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;
   package Port_Opts renames Advanced_Parsing_Types.Port_Options;
   package Build_Opts renames Advanced_Parsing_Types.Build_Target_Options;

   ---------------------------------------------------------------------------
   --  Captured Flag Handles
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   Force_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("force"), Short_Name => 'f', Description => To_String_Type ("Force overwrite"));

   ---------------------------------------------------------------------------
   --  Captured Argument / Option Handles
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Port_Option : constant Args.Argument_Access :=
     Port_Opts.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Short_Name  => 'p',
        Description => To_String_Type ("Server port number"),
        Default     => 8080);

   Build_Target_Arg : constant Args.Argument_Access :=
     Build_Opts.Create_Argument
       (Name        => To_String_Type ("target"),
        Description => To_String_Type ("Build target (application, docker, archive)"),
        Arity_In    => Args.Optional_Single_Arity,
        Default     => Advanced_Parsing_Types.Application);

   Host_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("host"),
        Description => To_String_Type ("Host address to run on (default: localhost)"),
        Arity_In    => Args.Optional_Single_Arity);

   ---------------------------------------------------------------------------
   --  Handler Procedures
   ---------------------------------------------------------------------------

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Build (Context : in out Ctx.Execution_Context);
   procedure Handle_Push (Context : in out Ctx.Execution_Context);
   procedure Handle_Run (Context : in out Ctx.Execution_Context);

end Advanced_Parsing_Handlers;
