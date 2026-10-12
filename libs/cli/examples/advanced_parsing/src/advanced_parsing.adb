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
--  6. Typed String Positional Argument:
--     The run subcommand takes <host> as a typed string optional
--     positional argument. String args are the base for future constraints
--     (URL validation, file path checks, etc.).
--
--  Captured-Handle Pattern (FUNC-HCAA-001..005):
--     All argument and flag handles are declared in Advanced_Parsing_Handlers.
--     This file passes those handles to the registration calls; handler bodies
--     read runtime values through the same objects (FUNC-HCAA-004).
--
--  Command Structure:
--    deploy                         - root command
--      build [target]               - build artifact (typed enum positional)
--      push                         - push to registry (unknown params demo)
--      run [host]           - run locally (string positional + typed port)
--
--    Global options (on root):
--      --verbose / -v               - enable verbose output
--
--    Per-command options/args:
--      build: <target>  - build target (application|docker|archive)
--      push:  --force / -f          - force overwrite
--      run:   <host>    - host address (string, default: localhost)
--             --port / -p <value>   - server port (typed: 1..65535)
--
--  Usage Examples:
--    deploy build                          (default target: application)
--    deploy build docker                   (typed enum validation)
--    deploy build invalid                  (enum validation error)
--    deploy push --force --docker-tag=v2.0 --registry=ghcr.io
--    deploy run                            (host defaults to localhost)
--    deploy run myhost.local               (string positional)
--    deploy run myhost.local --port 3000   (string positional + typed option)
--    deploy run --port 99999               (range validation error)
--    deploy --help
--    deploy build --help  (shows <target> positional in help)
--    deploy run --help    (shows <host> positional in help)
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Parsing.Parser;
with Advanced_Parsing_Handlers;

procedure Advanced_Parsing is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Handler renames Advanced_Parsing_Handlers;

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
   --
   --  Handler.Verbose_Flag is declared in Advanced_Parsing_Handlers.
   --  The handler body reads it via Args.Get_Flag (Verbose_Flag) (FUNC-HCAA-003).
   ---------------------------------------------------------------------------
   Root.Add_Flag (App, Handler.Verbose_Flag);

   ---------------------------------------------------------------------------
   --  4. Register Subcommands (returns Command_Id for per-command options)
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Build_Cmd, Build_Id, Handler.Handle_Build'Access);
   Root.Add_Subcommand (App, Push_Cmd, Push_Id, Handler.Handle_Push'Access);
   Root.Add_Subcommand (App, Run_Cmd, Run_Id, Handler.Handle_Run'Access);

   ---------------------------------------------------------------------------
   --  5. Register Per-Command Options and Positional Arguments
   --
   --  All handles come from Advanced_Parsing_Handlers so that registration
   --  and handler access use the same objects (FUNC-HCAA-004).
   --
   --  --force belongs only to push.
   --  --port belongs only to run.
   --  <target> positional belongs only to build.
   --  <host> positional belongs only to run.
   ---------------------------------------------------------------------------

   Root.Add_Flag (App, Push_Id, Handler.Force_Flag);
   Root.Add_Option (App, Build_Id, Handler.Build_Target_Arg);
   Root.Add_Option (App, Run_Id, Handler.Port_Option);
   Root.Add_Option (App, Run_Id, Handler.Host_Arg);

   ---------------------------------------------------------------------------
   --  6. Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Advanced_Parsing;
