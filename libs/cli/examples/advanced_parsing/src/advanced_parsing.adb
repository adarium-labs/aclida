-------------------------------------------------------------------------------
--  Advanced Parsing Example - Per-Command Options, Typed Args, and Positional
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates advanced parsing features:
--
--  1. Per-Command Options:
--     Options/flags registered on specific subcommands. Each subcommand
--     shows its own options in help, plus inherited options from root.
--
--  2. Unknown Parameter Handling (FUNC-PARSE-007):
--     Mode_Collector on root - unknown options are stored, not rejected.
--     The push handler iterates collected unknowns for passthrough.
--
--  3. Conflict Resolution Strategy (FUNC-PARSE-005):
--     Set_Conflict_Strategy configures how overlapping option names at
--     different hierarchy levels are resolved. Default: Local_Priority.
--
--  4. Typed Integer Options:
--     The run subcommand uses Port_Options from Constrained.Integers for
--     type-safe --port access with automatic range validation (1..65535).
--
--  5. Typed Enum Positional Argument:
--     The build subcommand takes <target> as a typed positional argument
--     (application|docker|archive), with automatic enum validation and
--     a default of Application.
--
--  6. String Positional Argument:
--     The run subcommand takes <host> as an untyped (string) optional
--     positional argument. String args are the base for future constraints
--     (URL validation, file path checks, etc.).
--
--  Command Structure:
--    deploy                         - root command
--      build [target]               - build artifact (typed enum positional)
--      push                         - push to registry (unknown params demo)
--      run [host]                   - run locally (string positional + typed port)
--
--    Global options (on root):
--      --verbose / -v               - enable verbose output
--
--    Per-command options/args:
--      build: <target>              - build target (application|docker|archive)
--      push:  --force / -f          - force overwrite
--      run:   <host>                - host address (string, default: localhost)
--             --port / -p <value>   - server port (typed: 1..65535)
--
--  Usage Examples:
--    deploy build                             (default target: application)
--    deploy build docker                      (typed enum validation)
--    deploy build invalid                     (enum validation error)
--    deploy push --force --docker-tag=v2.0 --registry=ghcr.io
--    deploy run                               (host defaults to localhost)
--    deploy run myhost.local                  (string positional)
--    deploy run myhost.local --port 3000      (string positional + typed option)
--    deploy run --port 99999                  (range validation error)
--    deploy --help
--    deploy build --help                      (shows <target> positional in help)
--    deploy run --help                        (shows <host> positional in help)
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Parsing.Parser;
with Advanced_Parsing_Handlers;
with Advanced_Parsing_Types;

procedure Advanced_Parsing is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Opt renames Aclida.CLI.Command.Options;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Handler renames Advanced_Parsing_Handlers;
   package Port_Opts renames Advanced_Parsing_Types.Port_Options;
   package Build_Opts renames Advanced_Parsing_Types.Build_Target_Options;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("deploy"),
        Description => To_String_Type ("A package deployment tool"),
        Handler     => Handler.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  Subcommands
   ---------------------------------------------------------------------------

   Build_Cmd : Aclida.CLI.Command.Command :=
     Aclida.CLI.Command.Make_Direct_Command
       (To_String_Type ("build"), To_String_Type ("Build the application artifact"));

   Push_Cmd : Aclida.CLI.Command.Command :=
     Aclida.CLI.Command.Make_Direct_Command (To_String_Type ("push"), To_String_Type ("Push artifact to registry"));

   Run_Cmd : Aclida.CLI.Command.Command :=
     Aclida.CLI.Command.Make_Direct_Command (To_String_Type ("run"), To_String_Type ("Run the application locally"));

   --  Subcommand IDs (assigned during Add_Subcommand)
   Build_Id : Aclida.CLI.Command.Command_Id;
   Push_Id  : Aclida.CLI.Command.Command_Id;
   Run_Id   : Aclida.CLI.Command.Command_Id;

   ---------------------------------------------------------------------------
   --  Typed Options
   ---------------------------------------------------------------------------

   --  Typed port option with automatic range validation (1..65535)
   Port_Option : constant Args.Argument_Access :=
     Port_Opts.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Short_Name  => 'p',
        Description => To_String_Type ("Server port number"),
        Default     => 8080);

   ---------------------------------------------------------------------------
   --  Typed Positional Arguments
   ---------------------------------------------------------------------------

   --  5. Typed enum positional: build target (application|docker|archive)
   --
   --  Uses Constrained.Enumerations.Create_Argument — the framework
   --  converts the token to Build_Target automatically and rejects invalid
   --  values with a clear error before the handler runs.
   Build_Target_Arg : constant Args.Argument_Access :=
     Build_Opts.Create_Argument
       (Name        => To_String_Type ("target"),
        Description => To_String_Type ("Build target (application, docker, archive)"),
        Arity_In    => Args.Optional_Single_Arity,
        Default     => Advanced_Parsing_Types.Application);

   --  6. String (untyped) positional: host address for deploy run
   --
   --  Uses New_Argument — stores value as String_Type, no automatic
   --  conversion. This is the base form; future extensions could add
   --  URL / hostname validators on top.
   Host_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("host"),
        Description => To_String_Type ("Host address to run on (default: localhost)"),
        Arity_In    => Args.Optional_Single_Arity);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("0.1.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   Root.Set_Long_Description
     (App,
      To_String_Type
        ("A deployment tool demonstrating advanced parsing features:"
         & ASCII.LF
         & "  - Per-command option registration"
         & ASCII.LF
         & "  - Unknown parameter collection (FUNC-PARSE-007)"
         & ASCII.LF
         & "  - Conflict resolution strategy (FUNC-PARSE-005)"
         & ASCII.LF
         & "  - Typed integer options with range validation"
         & ASCII.LF
         & "  - Typed enum positional arguments (build <target>)"
         & ASCII.LF
         & "  - String positional arguments (run <host>)"));

   ---------------------------------------------------------------------------
   --  1. Set Unknown Parameter Mode to Collector (FUNC-PARSE-007)
   --
   --  In Collector mode, unknown options (e.g., --docker-tag=v2.0) are
   --  stored rather than rejected. Handlers can iterate them to forward
   --  to external tools.
   ---------------------------------------------------------------------------
   Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Collector);

   ---------------------------------------------------------------------------
   --  2. Set Conflict Resolution Strategy (FUNC-PARSE-005)
   --
   --  Local_Priority is the default. We set it explicitly to show the API.
   --  With per-command option registration, local (subcommand) values
   --  override parent/root values for same-named options.
   ---------------------------------------------------------------------------
   Root.Set_Conflict_Strategy (App, Opt.Local_Priority);

   ---------------------------------------------------------------------------
   --  3. Register Global Flags (on root, inherited by all subcommands)
   ---------------------------------------------------------------------------

   Root.Add_Flag
     (App,
      Args.New_Flag
        (Long_Name   => To_String_Type ("verbose"),
         Short_Name  => 'v',
         Description => To_String_Type ("Enable verbose output")));

   ---------------------------------------------------------------------------
   --  4. Register Subcommands (returns Command_Id for per-command options)
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Build_Cmd, Build_Id, Handler.Handle_Build'Access);
   Root.Add_Subcommand (App, Push_Cmd, Push_Id, Handler.Handle_Push'Access);
   Root.Add_Subcommand (App, Run_Cmd, Run_Id, Handler.Handle_Run'Access);

   ---------------------------------------------------------------------------
   --  5. Register Per-Command Options and Positional Arguments
   --
   --  --force belongs only to push.
   --  --port belongs only to run.
   --  <target> positional belongs only to build.
   --  <host> positional belongs only to run.
   --
   --  Positional arguments are registered via Add_Option (same as named
   --  options). The framework distinguishes them internally by checking
   --  Is_Argument vs Is_Option at run time.
   ---------------------------------------------------------------------------

   Root.Add_Flag
     (App,
      Push_Id,
      Args.New_Flag
        (Long_Name => To_String_Type ("force"), Short_Name => 'f', Description => To_String_Type ("Force overwrite")));

   Root.Add_Option (App, Build_Id, Build_Target_Arg);

   Root.Add_Option (App, Run_Id, Port_Option);
   Root.Add_Option (App, Run_Id, Host_Arg);

   ---------------------------------------------------------------------------
   --  6. Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Advanced_Parsing;
