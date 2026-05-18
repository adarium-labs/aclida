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
--    - String positional argument: host via captured Host_Arg handle
--    - Flag access: Verbose_Flag, Force_Flag via captured Flag_Access handles
--
--  All argument values are read through captured handles declared here
--  (FUNC-HCAA-001..005).  No by-name context lookup is used.
--
--  NOTE for advanced_parsing.adb maintainers (batch 2 scope):
--    advanced_parsing.adb must be updated to pass the handles declared below
--    (Verbose_Flag, Force_Flag, Build_Target_Arg, Host_Arg, Port_Option) to
--    the relevant Root.Add_Flag / Root.Add_Option calls instead of
--    re-declaring its own local variables.
--
--  Requirements Coverage:
--    - FUNC-HCAA-001: Capturable registration handles  @relation(FUNC-HCAA-001)
--    - FUNC-HCAA-002: Typed value access via captured handles  @relation(FUNC-HCAA-002)
--    - FUNC-HCAA-003: Flag state via captured Flag_Access  @relation(FUNC-HCAA-003)
--    - FUNC-PARSE-005: Conflict resolution strategy  @relation(FUNC-PARSE-005)
--    - FUNC-PARSE-007: Unknown parameter handling  @relation(FUNC-PARSE-007)
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Advanced_Parsing_Types;
with String_Types; use String_Types;

package Advanced_Parsing_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;
   package Port_Opts renames Advanced_Parsing_Types.Port_Options;
   package Build_Opts renames Advanced_Parsing_Types.Build_Target_Options;

   ---------------------------------------------------------------------------
   --  Captured Flag Handles
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   --  Global verbose flag — registered on root, inherited by all subcommands.
   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   --  Force flag — registered only on the push subcommand.
   Force_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("force"), Short_Name => 'f', Description => To_String_Type ("Force overwrite"));

   ---------------------------------------------------------------------------
   --  Captured Argument / Option Handles
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   --  Typed port option with automatic range validation (1..65535).
   Port_Option : constant Args.Argument_Access :=
     Port_Opts.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Short_Name  => 'p',
        Description => To_String_Type ("Server port number"),
        Default     => 8080);

   --  Typed enum positional: build target (application|docker|archive).
   Build_Target_Arg : constant Args.Argument_Access :=
     Build_Opts.Create_Argument
       (Name        => To_String_Type ("target"),
        Description => To_String_Type ("Build target (application, docker, archive)"),
        Arity_In    => Args.Optional_Single_Arity,
        Default     => Advanced_Parsing_Types.Application);

   --  String (untyped) positional: host address for deploy run.
   Host_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("host"),
        Description => To_String_Type ("Host address to run on (default: localhost)"),
        Arity_In    => Args.Optional_Single_Arity);

   ---------------------------------------------------------------------------
   --  Handler Procedures
   ---------------------------------------------------------------------------

   --  Root command handler (when no subcommand is given)
   procedure Handle_Root (Context : in out Ctx.Execution_Context);

   --  deploy build: simple build with verbose support
   procedure Handle_Build (Context : in out Ctx.Execution_Context);

   --  deploy push: demonstrates unknown parameter collection (FUNC-PARSE-007)
   --  Shows Has_Unknown_Parameters, Unknown_Parameter_Count, and
   --  Get_Unknown_Parameter for options not registered on the command.
   procedure Handle_Push (Context : in out Ctx.Execution_Context);

   --  deploy run: demonstrates typed integer option access and string positional
   --  argument. Uses Port_Option and Host_Arg captured handles.
   procedure Handle_Run (Context : in out Ctx.Execution_Context);

end Advanced_Parsing_Handlers;
