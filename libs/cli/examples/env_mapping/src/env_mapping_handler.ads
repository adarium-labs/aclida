-------------------------------------------------------------------------------
--  Aclida - Environment Variable Mapping Example
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Env_Mapping_Handler
--
--  Purpose: Handler for the env_mapping example, demonstrating FUNC-SHELL-002
--           environment variable backing API.
--
--  Responsibilities:
--    * Print resolved option values and their sources to stdout.
--    * Show that sensitive values are redacted in error output.
--    * Expose captured handles so env_mapping.adb can register them and the
--      handler body can read parsed values without any Ctx lookups.
--
--  Design Notes:
--    Captured handles follow the FUNC-HCAA-001..005 pattern.  The main
--    procedure (env_mapping.adb) registers each handle with Root.Add_Option
--    and applies env-mapping configuration (Set_Env_Name, Set_Sensitive,
--    Set_Allow_Empty_Env).  The handler body reads parsed state directly
--    through the handles — no Ctx.Get_Option_Or or Ctx.Get_Option_Values
--    calls are made.  @relation(FUNC-HCAA-002)
--
--  External Effects: Writes to Ada.Text_IO standard output.
--  Thread Safety: Not applicable (single-threaded CLI example).
--  SPARK Status: Not Applicable.

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with String_Types; use String_Types;

package Env_Mapping_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;

   ---------------------------------------------------------------------------
   --  Captured Handles  (Registration Site)
   --
   --  Allocated at elaboration time.  env_mapping.adb registers each handle
   --  with Root.Add_Option and configures env-mapping settings on it.
   --  The handler reads parsed values through Is_Set / Args.Get_Value and
   --  Args.Get_Values — never through Ctx lookups.
   --
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   --  --token: explicit env name APP_TOKEN, sensitive.
   --  @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-G)
   Token_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("token"),
        Short_Name  => 't',
        Description => To_String_Type ("API token used for authentication."));

   --  --output-dir: auto-derived env name MYAPP_OUTPUT_DIR.
   --  @relation(FUNC-SHELL-002-B)
   Output_Dir_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("output-dir"),
        Short_Name  => 'o',
        Description => To_String_Type ("Output directory for build artifacts."));

   --  --log-level: accepts empty env var (Set_Allow_Empty_Env True).
   --  @relation(FUNC-SHELL-002-F)
   Log_Level_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name => To_String_Type ("log-level"), Description => To_String_Type ("Log verbosity level."));

   --  --search-path: multi-value, colon-delimited MYAPP_SEARCH_PATH.
   --  @relation(FUNC-SHELL-002-H)
   Search_Path_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("search-path"),
        Description => To_String_Type ("Colon-delimited search directories."),
        Arity_In    => Args.Optional_Single_Arity);

   --  Handle the root command: print resolved option values and value sources.
   --  @relation(FUNC-SHELL-002)
   procedure Handle_Env_Mapping (Context : in out Ctx.Execution_Context);

end Env_Mapping_Handler;
