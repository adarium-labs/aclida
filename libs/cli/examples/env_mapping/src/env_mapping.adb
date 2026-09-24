-------------------------------------------------------------------------------
--  Aclida - Environment Variable Mapping Example (FUNC-SHELL-002)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates the Environment Variable Mapping API
--  (FUNC-SHELL-002) together with its runtime activation (ENV-PREFIX-RUNTIME-BINDING,
--  REQ-ENVPREF-001/002). Four options are registered on the root command.
--  Env metadata is rendered automatically in help (per-option annotations and
--  the optional Environment variables: section), and the SAME names are
--  consulted at RUNTIME: the run pipeline reads each still-unset entity's
--  effective env variable — resolved through Resolve_Effective_Name, the
--  single point of truth shared by help and the Command IR dump — and binds
--  the value with Value_Source stamped as Environment.
--
--    --token        Explicit env name "APP_TOKEN" via Set_Env_Name.
--                   Also marked Sensitive via Set_Sensitive.
--                   @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-G)
--
--    --output-dir   Auto-derived env name "MYAPP_OUTPUT_DIR".
--                   The root command has Set_Env_Prefix ("MYAPP"), so the
--                   framework derives  UPPER(long_name) with '-' → '_' then
--                   prepends the prefix — in help, in the IR dump, and when
--                   reading the variable at runtime.
--                   @relation(FUNC-SHELL-002-B) @relation(REQ-ENVPREF-001)
--
--    --log-level    Allow empty env var: Set_Allow_Empty_Env (True).
--                   MYAPP_LOG_LEVEL="" is accepted as a valid (empty) value.
--                   @relation(FUNC-SHELL-002-F)
--
--    --search-path  Multi-value: colon-delimited MYAPP_SEARCH_PATH is split
--                   by the framework via Decode_Multi_Value (':').
--                   @relation(FUNC-SHELL-002-H)
--
--  Precedence (CLI > environment > configuration provider > default) is
--  expressed by Value_Source: an entity present on argv is never touched by
--  the env phase, and an entity bound from the environment skips the provider
--  and default slots.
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
--  Runtime semantics (REQ-ENVPREF-001):
--    * An explicit Set_Env_Name mapping always wins over prefix derivation
--      (FUNC-SHELL-002-B).
--    * An empty prefix disables derivation: options without an explicit
--      mapping fall through to the configuration-provider and default slots.
--    * An empty-string variable binds only when Allow_Empty_Env is set;
--      otherwise the entity is treated as unset (FUNC-SHELL-002-F).
--    * A malformed env value (e.g. non-numeric text on a typed option) is
--      reported as an env-attributed usage error via the Result pattern
--      (aggregate, Exit_Usage_Error) — never an exception (FUNC-SHELL-002-D).
--    * Sensitive options keep their values out of framework error messages;
--      the variable NAME is shown, the value is not (FUNC-SHELL-002-G).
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
   package Handler renames Env_Mapping_Handler;
   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command
   --
   --  Set_Env_Prefix "MYAPP" makes every option that does NOT have an
   --  explicit Set_Env_Name call auto-bind to a derived env variable —
   --  both in help/dump annotations and when the run pipeline reads the
   --  variable at runtime.
   --  @relation(FUNC-SHELL-002-B) @relation(REQ-ENVPREF-001)
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("env_mapping"),
        Description => To_String_Type ("Demo: environment variable mapping (FUNC-SHELL-002)"),
        Handler     => Handler.Handle_Env_Mapping'Access);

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
   --  After this call, every option without an explicit Set_Env_Name gets
   --  its env name derived as  MYAPP_<UPPER(long_name, '-' -> '_')>  and that
   --  name is consulted at runtime when the option is absent from argv.
   --  @relation(FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   Root.Set_Env_Prefix (App, To_String_Type ("MYAPP"));
   Root.Set_Env_Section_In_Help (App, false);  --  @relation(FUNC-HELP-010)

   Handler.Register_Constraints;

   ---------------------------------------------------------------------------
   --  Configure --token with explicit env name + sensitive flag.
   --
   --  Set_Env_Name overrides auto-derivation so the framework looks up
   --  "APP_TOKEN" rather than "MYAPP_TOKEN".
   --  Set_Sensitive tells the framework to redact the value in error output.
   --  @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-G)
   ---------------------------------------------------------------------------

   Args.Set_Env_Name (Handler.Token_Option.all, To_String_Type ("APP_TOKEN"));
   Args.Set_Sensitive (Handler.Token_Option.all, True);

   ---------------------------------------------------------------------------
   --  Configure --log-level to accept an empty env var.
   --
   --  By default an empty MYAPP_LOG_LEVEL would be treated as unset.
   --  Set_Allow_Empty_Env (True) makes "" a valid bound value.
   --  @relation(FUNC-SHELL-002-F)
   ---------------------------------------------------------------------------

   Args.Set_Allow_Empty_Env (Handler.Log_Level_Option.all, True);

   ---------------------------------------------------------------------------
   --  Register all options on the root command.
   ---------------------------------------------------------------------------

   Root.Add_Option (App, Handler.Token_Option);
   Root.Add_Option (App, Handler.Output_Dir_Option);
   Root.Add_Option (App, Handler.Log_Level_Option);
   Root.Add_Option (App, Handler.Search_Path_Option);

   ---------------------------------------------------------------------------
   --  Run  (handles parsing, env lookup, help, version, dispatch)
   ---------------------------------------------------------------------------

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Env_Mapping;
