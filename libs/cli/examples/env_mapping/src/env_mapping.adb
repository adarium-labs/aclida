-------------------------------------------------------------------------------
--  Aclida - Environment Variable Mapping Example (FUNC-SHELL-002)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates the Environment Variable Mapping API
--  (FUNC-SHELL-002). Four options are registered on the root command, and
--  the framework now auto-renders env metadata in help output. Per-option
--  env annotations and the optional Environment variables: section are both
--  generated automatically, so applications do not need to hand-write env
--  hints in descriptions or epilogue text.
--
--    --token        Explicit env name "APP_TOKEN" via Set_Env_Name.
--                   Also marked Sensitive via Set_Sensitive.
--                   @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-G)
--
--    --output-dir   Auto-derived env name "MYAPP_OUTPUT_DIR".
--                   The root command has Set_Env_Prefix ("MYAPP"), so the
--                   framework derives  UPPER(long_name) with '-' → '_' then
--                   prepends the prefix.
--                   @relation(FUNC-SHELL-002-B)
--
--    --log-level    Allow empty env var: Set_Allow_Empty_Env (True).
--                   MYAPP_LOG_LEVEL="" is accepted as a valid (empty) value.
--                   @relation(FUNC-SHELL-002-F)
--
--    --search-path  Multi-value: colon-delimited MYAPP_SEARCH_PATH is split
--                   by the framework via Decode_Multi_Value (':').
--                   @relation(FUNC-SHELL-002-H)
--
--  Precedence (CLI > ENV > Default) is expressed by Value_Source.
--  @relation(FUNC-SHELL-002-C)
--
--  Usage:
--    alr build
--    export APP_TOKEN="secret123"
--    export MYAPP_OUTPUT_DIR="/tmp/out"
--    export MYAPP_LOG_LEVEL=""           # empty — accepted due to allow-empty
--    export MYAPP_SEARCH_PATH="/bin:/usr/bin:/usr/local/bin"
--    ./bin/env_mapping
--    ./bin/env_mapping --help
--    ./bin/env_mapping --token=override  # CLI takes precedence over env
--
--  NOTE: Runtime env-lookup requires Phase 6 bodies.  The example compiles
--  (Phase 5 goal) but produces stub output until bodies exist.
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Env_Mapping_Handler;

procedure Env_Mapping is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command
   --
   --  Set_Env_Prefix "MYAPP" enables automatic env name derivation for every
   --  option that does NOT have an explicit Set_Env_Name call.
   --  @relation(FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("env_mapping"),
        Description => To_String_Type
          ("Demo: environment variable mapping (FUNC-SHELL-002)"),
        Handler     => Env_Mapping_Handler.Handle_Env_Mapping'Access);

   ---------------------------------------------------------------------------
   --  Option: --token  (explicit env name + sensitive)
   --  @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-G)
   ---------------------------------------------------------------------------

   Token_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("token"),
        Short_Name  => 't',
        Description =>
          To_String_Type
            ("API token used for authentication."));

   ---------------------------------------------------------------------------
   --  Option: --output-dir  (auto-derived env name via prefix)
   --  @relation(FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   Output_Dir_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("output-dir"),
        Short_Name  => 'o',
        Description =>
          To_String_Type
            ("Output directory for build artifacts."));

   ---------------------------------------------------------------------------
   --  Option: --log-level  (allow empty env var)
   --  @relation(FUNC-SHELL-002-F)
   ---------------------------------------------------------------------------

   Log_Level_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("log-level"),
        Description =>
          To_String_Type
            ("Log verbosity level."));

   ---------------------------------------------------------------------------
   --  Option: --search-path  (multi-value via delimiter ':')
   --  @relation(FUNC-SHELL-002-H)
   ---------------------------------------------------------------------------

   Search_Path_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("search-path"),
        Description =>
          To_String_Type
            ("Colon-delimited search directories."),
        Arity_In    => Args.Optional_Single_Arity);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Application metadata
   ---------------------------------------------------------------------------

   Root.Set_Version (App, To_String_Type ("0.1.0-dev"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Configure application-level env prefix.
   --
   --  After this call, every option without an explicit Set_Env_Name will
   --  have its env name derived as:  MYAPP_<UPPER(long_name, '-' -> '_')>
   --  @relation(FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   Root.Set_Env_Prefix (App, To_String_Type ("MYAPP"));
   Root.Set_Env_Section_In_Help (App, false);  --  @relation(FUNC-HELP-010)

   ---------------------------------------------------------------------------
   --  Configure --token with explicit env name + sensitive flag.
   --
   --  Set_Env_Name overrides auto-derivation so the framework looks up
   --  "APP_TOKEN" rather than "MYAPP_TOKEN".
   --  Set_Sensitive tells the framework to redact the value in error output.
   --  @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-G)
   ---------------------------------------------------------------------------

   Args.Set_Env_Name  (Token_Option.all, To_String_Type ("APP_TOKEN"));
   Args.Set_Sensitive (Token_Option.all, True);

   ---------------------------------------------------------------------------
   --  Configure --log-level to accept an empty env var.
   --
   --  By default an empty MYAPP_LOG_LEVEL would be treated as unset.
   --  Set_Allow_Empty_Env (True) makes "" a valid bound value.
   --  @relation(FUNC-SHELL-002-F)
   ---------------------------------------------------------------------------

   Args.Set_Allow_Empty_Env (Log_Level_Option.all, True);

   ---------------------------------------------------------------------------
   --  Register all options on the root command.
   ---------------------------------------------------------------------------

   Root.Add_Option (App, Token_Option);
   Root.Add_Option (App, Output_Dir_Option);
   Root.Add_Option (App, Log_Level_Option);
   Root.Add_Option (App, Search_Path_Option);

   ---------------------------------------------------------------------------
   --  Run  (handles parsing, env lookup, help, version, dispatch)
   ---------------------------------------------------------------------------

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Env_Mapping;
