-------------------------------------------------------------------------------
--  Aclida - Environment Variable Mapping Example
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Handler body for the env_mapping example (FUNC-SHELL-002).
--
--  All option values are read through the captured handles declared in the
--  spec (Env_Mapping_Handler).  No Ctx.Get_Option_Or or Ctx.Get_Option_Values
--  calls are made here (FUNC-HCAA-002, FUNC-ECN-004).
--
--  For multi-value options use Args.Get_Values on the captured
--  Argument_Access — not the deleted Ctx.Get_Option_Values.
--  @relation(FUNC-HCAA-002)
--

with Ada.Text_IO;

package body Env_Mapping_Handler is

   package IO renames Ada.Text_IO;

   ---------------------------------------------------------------------------
   --  Handle_Env_Mapping                          @relation(FUNC-SHELL-002)
   ---------------------------------------------------------------------------

   procedure Handle_Env_Mapping (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      --  FUNC-SHELL-002-A: explicit env name APP_TOKEN (Set_Env_Name).
      --  FUNC-SHELL-002-G: marked Sensitive — redacted in error/log output.
      Token_Value : constant String :=
        (if Token_Option.Is_Set then To_Latin_1 (Args.Get_Value (Token_Option)) else "<not set>");
      --  @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-G)

      --  FUNC-SHELL-002-B: auto-derived env name MYAPP_OUTPUT_DIR.
      Output_Dir_Value : constant String :=
        (if Output_Dir_Option.Is_Set then To_Latin_1 (Args.Get_Value (Output_Dir_Option)) else "<not set>");
      --  @relation(FUNC-SHELL-002-B)

      --  FUNC-SHELL-002-F: Set_Allow_Empty_Env True, so "" is accepted.
      Log_Level_Value : constant String :=
        (if Log_Level_Option.Is_Set then To_Latin_1 (Args.Get_Value (Log_Level_Option)) else "<not set>");
      --  @relation(FUNC-SHELL-002-F)

      --  FUNC-SHELL-002-H: multi-value option, env split on ':' delimiter.
      --  Use Args.Get_Values on the captured handle — no Ctx lookup.
      --  @relation(FUNC-SHELL-002-H)
      package STV renames Args.String_Type_Vectors;
      Search_Path_Values : constant STV.Vector := Args.Get_Values (Search_Path_Option);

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
         Count : constant Natural := Natural (STV.Length (Search_Path_Values));
      begin
         if Count = 0 then
            IO.Put_Line ("  (no paths)");
         else
            for Index in 1 .. Count loop
               IO.Put_Line ("  [" & Index'Image & "] " & To_Latin_1 (STV.Element (Search_Path_Values, Index)));
            end loop;
         end if;
      end;
      IO.New_Line;

      IO.Put_Line ("Done.");
   end Handle_Env_Mapping;

end Env_Mapping_Handler;
