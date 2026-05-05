-------------------------------------------------------------------------------
--  Aclida - Environment Variable Mapping Example
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

with Ada.Text_IO;
with String_Types;
with Aclida.CLI.Command.Options;

package body Env_Mapping_Handler is

   package IO renames Ada.Text_IO;
   use String_Types;

   ---------------------------------------------------------------------------
   --  Handle_Env_Mapping                          @relation(FUNC-SHELL-002)
   ---------------------------------------------------------------------------

   procedure Handle_Env_Mapping (Context : in out Ctx.Execution_Context) is

      --  FUNC-SHELL-002-A: explicit env name APP_TOKEN (set via Set_Env_Name)
      --  FUNC-SHELL-002-G: marked Sensitive — redacted in error/log output
      Token_Value : constant String :=
        Ctx.Get_Option_Or (Context, To_String_Type ("token"), To_String_Type ("<not set>"));
      --  @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-G)

      --  FUNC-SHELL-002-B: auto-derived name MYAPP_OUTPUT_DIR
      --  (Set_Env_Prefix "MYAPP" + long name "output-dir" => MYAPP_OUTPUT_DIR)
      Output_Dir_Value : constant String :=
        Ctx.Get_Option_Or (Context, To_String_Type ("output-dir"), To_String_Type ("<not set>"));
      --  @relation(FUNC-SHELL-002-B)

      --  FUNC-SHELL-002-F: Set_Allow_Empty_Env True, so "" is accepted
      Log_Level_Value : constant String :=
        Ctx.Get_Option_Or (Context, To_String_Type ("log-level"), To_String_Type ("<not set>"));
      --  @relation(FUNC-SHELL-002-F)

      --  FUNC-SHELL-002-H: multi-value option, env split on ':' delimiter
      Search_Path_Values : constant Ctx.Opt.Value_Vector :=
        Ctx.Get_Option_Values (Context, To_String_Type ("search-path"));
      --  @relation(FUNC-SHELL-002-H)

   begin
      IO.Put_Line ("=== Environment Variable Mapping Demo ===");
      IO.New_Line;

      --  token: explicit env name APP_TOKEN, sensitive.
      IO.Put_Line ("--token  (env: APP_TOKEN, sensitive):");
      IO.Put_Line ("  value = " & Token_Value);
      IO.New_Line;

      --  output-dir: auto-derived MYAPP_OUTPUT_DIR via Set_Env_Prefix.
      IO.Put_Line ("--output-dir  (env: MYAPP_OUTPUT_DIR, auto-derived):");
      IO.Put_Line ("  value = " & Output_Dir_Value);
      IO.New_Line;

      --  log-level: Allow_Empty_Env=True so an empty var is accepted.
      IO.Put_Line ("--log-level  (env: MYAPP_LOG_LEVEL, allow-empty):");
      IO.Put_Line ("  value = " & Log_Level_Value);
      IO.New_Line;

      --  search-path: multi-value, split on ':' via Decode_Multi_Value.
      IO.Put_Line ("--search-path  (env: MYAPP_SEARCH_PATH, multi-value ':'):");
      declare
         package OV renames Aclida.CLI.Command.Options.Value_Vectors;
         Count : constant Natural :=
           Natural (OV.Length (Search_Path_Values));
      begin
         if Count = 0 then
            IO.Put_Line ("  (no paths)");
         else
            for Index in 1 .. Count loop
               IO.Put_Line
                 ("  [" & Index'Image & "] "
                  & To_Latin_1 (OV.Element (Search_Path_Values, Index)));
            end loop;
         end if;
      end;
      IO.New_Line;

      IO.Put_Line ("Done.");
   end Handle_Env_Mapping;

end Env_Mapping_Handler;
