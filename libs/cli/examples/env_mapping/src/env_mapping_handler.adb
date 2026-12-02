-------------------------------------------------------------------------------
--  Aclida - Environment Variable Mapping Example
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Text_IO;

with Aclida.CLI.Types;

package body Env_Mapping_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Aclida.CLI.Types;

   --  Custom validator whose failure message quotes the rejected value: for a
   --  sensitive option read from the environment the framework must replace it
   --  with the generic rejection naming APP_TOKEN, never echo the value
   --  (FUNC-SHELL-002-G).
   function Validate_Token (Value : String_Type) return Types.Validation_Result is
   begin
      --  Code points: the message says "characters" (KI-046 H, 2026-11-18).
      if Code_Point_Length (Value) < 8 then
         return Types.Validation_Failure (To_String_Type ("token '") & Value & To_String_Type ("' is too short"));
      end if;
      return Types.Validation_Success;
   end Validate_Token;

   procedure Register_Constraints is
      Allowed_Log_Levels : Strings.Value_Vector := Strings.Value_Vectors.Empty_Vector;
   begin
      Strings.Value_Vectors.Append (Allowed_Log_Levels, Empty_String);
      Strings.Value_Vectors.Append (Allowed_Log_Levels, To_String_Type ("debug"));
      Strings.Value_Vectors.Append (Allowed_Log_Levels, To_String_Type ("info"));
      Strings.Value_Vectors.Append (Allowed_Log_Levels, To_String_Type ("warn"));
      Strings.Value_Vectors.Append (Allowed_Log_Levels, To_String_Type ("error"));
      Strings.Allow_Values (Log_Level_Option, Allowed_Log_Levels);

      --  A token shorter than 8 characters is rejected by a custom validator
      --  whose message quotes the value; the framework's sensitive path must
      --  not echo it.  @relation(FUNC-SHELL-002-G)
      Strings.Add_Validator (Token_Option, Validate_Token'Access);
   end Register_Constraints;

   --  The getters return UTF-8 octets.  Decode them to code points before the
   --  Latin-1 presentation, so every back end prints the same bytes
   --  (To_String_Type would read each octet as one character).
   function Presented (Value : String) return String is
     (To_Latin_1
        (From_Wide_Wide_String (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Value))));

   procedure Handle_Env_Mapping (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      Token_Value      : constant String :=
        (if Strings.Has_Value (Token_Option)
         then Presented (Strings.Get_Value (Token_Option))
         else "<not set>");
      Output_Dir_Value : constant String :=
        (if Strings.Has_Value (Output_Dir_Option)
         then Presented (Strings.Get_Value (Output_Dir_Option))
         else "<not set>");
      Log_Level_Value  : constant String :=
        (if Strings.Has_Value (Log_Level_Option)
         then Presented (Strings.Get_Value (Log_Level_Option))
         else "<not set>");

      package STV renames Strings.Value_Vectors;
      Search_Path_Values : constant Strings.Value_Vector := Strings.Get_Values (Search_Path_Option);
   begin
      IO.Put_Line ("=== Environment Variable Mapping Demo ===");
      IO.New_Line;
      IO.Put_Line ("Options absent from argv resolve their env variables at runtime");
      IO.Put_Line ("(prefix-derived or explicit names; precedence CLI > environment > defaults).");
      IO.New_Line;

      IO.Put_Line ("--token  (env: APP_TOKEN, sensitive):");
      IO.Put_Line ("  value = " & Token_Value);
      IO.New_Line;

      IO.Put_Line ("--output-dir  (env: MYAPP_OUTPUT_DIR, auto-derived):");
      IO.Put_Line ("  value = " & Output_Dir_Value);
      IO.New_Line;

      IO.Put_Line ("--log-level  (env: MYAPP_LOG_LEVEL, allow-empty):");
      IO.Put_Line ("  value = " & (if Log_Level_Value = "" then """""" else Log_Level_Value));
      IO.New_Line;

      IO.Put_Line ("--search-path  (env: MYAPP_SEARCH_PATH, multi-value ':'):");
      declare
         Count : constant Natural := Natural (STV.Length (Search_Path_Values));
      begin
         if Count = 0 then
            IO.Put_Line ("  (no paths)");
         else
            for Index in 1 .. Count loop
               IO.Put_Line
                 ("  ["
                  & Ada.Strings.Fixed.Trim (Index'Image, Ada.Strings.Left)
                  & "] "
                  & To_Latin_1 (STV.Element (Search_Path_Values, Index)));
            end loop;
         end if;
      end;
      IO.New_Line;

      IO.Put_Line ("Done.");
   end Handle_Env_Mapping;

end Env_Mapping_Handler;
