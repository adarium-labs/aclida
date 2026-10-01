-------------------------------------------------------------------------------
--  Completion Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;

with Aclida.CLI.Completion; use Aclida.CLI.Completion;

package body Completion_Demo_Handler is

   package IO renames Ada.Text_IO;

   procedure Register_Constraints is
      Allowed_Formats : Strings.Value_Vector := Strings.Value_Vectors.Empty_Vector;
      Allowed_Tags    : Strings.Value_Vector := Strings.Value_Vectors.Empty_Vector;
   begin
      Strings.Value_Vectors.Append (Allowed_Formats, To_String_Type ("json"));
      Strings.Value_Vectors.Append (Allowed_Formats, To_String_Type ("yaml"));
      Strings.Value_Vectors.Append (Allowed_Formats, To_String_Type ("text"));
      Strings.Allow_Values (Format_Option, Allowed_Formats);

      --  FUNC-SHELL-014: give the repeatable --tag option a small vocabulary so
      --  value completion is meaningful too (it stays repeatable because its
      --  arity is unbounded, see Tag_Option in the spec).
      Strings.Value_Vectors.Append (Allowed_Tags, To_String_Type ("quick"));
      Strings.Value_Vectors.Append (Allowed_Tags, To_String_Type ("slow"));
      Strings.Value_Vectors.Append (Allowed_Tags, To_String_Type ("debug"));
      Strings.Allow_Values (Tag_Option, Allowed_Tags);
   end Register_Constraints;

   function Provide_Format_Completions (Incomplete : String_Type) return Completion.Completion_Result is
      pragma Unreferenced (Incomplete);
      Result : Completion_Result := Empty_Result;
   begin
      Append (Result, To_String_Type ("json"), To_String_Type ("Structured JSON output"));
      Append (Result, To_String_Type ("yaml"), To_String_Type ("Readable YAML output"));
      Append (Result, To_String_Type ("text"), To_String_Type ("Plain text output"));
      Result.Directive := Directive_Keep_Order;
      return Result;
   end Provide_Format_Completions;

   procedure Handle_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("completion_demo");
      IO.Put_Line ("  generate  Configure options that expose completion metadata");
      IO.Put_Line ("  inspect   Show values parsed for completion-focused options");
      IO.Put_Line ("  project   FUNC-SHELL-015: inherited-option chain (project -> build)");
      IO.Put_Line ("  project build  Nested leaf that inherits --project-dir from 'project'");
      IO.New_Line;
      IO.Put_Line ("Try:");
      IO.Put_Line ("  completion_demo completion bash");
      IO.Put_Line ("  completion_demo completion zsh");
      IO.Put_Line ("  completion_demo generate --output ./demo.sh --format json");
      IO.Put_Line ("  completion_demo inspect --config-dir ~/.config/completion_demo");
   end Handle_Root;

   procedure Handle_Generate (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Output_Path : constant String :=
        (if Strings.Has_Value (Output_Option) then To_Latin_1 (Strings.Get_Value (Output_Option)) else "stdout");
      Format_Name : constant String :=
        (if Strings.Has_Value (Format_Option) then To_Latin_1 (Strings.Get_Value (Format_Option)) else "text");
   begin
      IO.Put_Line ("=== Completion Generate Demo ===");
      IO.Put_Line ("Output option (--output, Value_Hint => File_Path): " & Output_Path);
      IO.Put_Line ("Format option (--format, Completion_Provider): " & Format_Name);
   end Handle_Generate;

   procedure Handle_Inspect (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Config_Directory : constant String :=
        (if Strings.Has_Value (Config_Dir_Option)
         then To_Latin_1 (Strings.Get_Value (Config_Dir_Option))
         else "<unset>");
   begin
      IO.Put_Line ("=== Completion Inspect Demo ===");
      IO.Put_Line ("Config directory (--config-dir, Value_Hint => Dir_Path): " & Config_Directory);
   end Handle_Inspect;

   procedure Handle_Project (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("=== Completion Nested-Chain Demo (FUNC-SHELL-015) ===");
      IO.Put_Line ("'project' is an ancestor command. Its inheritable --project-dir");
      IO.Put_Line ("option is offered when completing options at the end of the chain:");
      IO.Put_Line ("  completion_demo project build --<TAB>");
      IO.Put_Line ("    -> --project-dir (inherited from 'project')");
      IO.Put_Line ("    -> --tag        (local to 'build')");
      IO.Put_Line ("    -> --color      (local to 'build', optional value)");
   end Handle_Project;

   procedure Handle_Project_Build (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("=== Completion Repeatable / Inherited Options Demo ===");
      IO.Put_Line ("'project build' offers the repeatable --tag option and inherits");
      IO.Put_Line ("--project-dir from its ancestor 'project' (FUNC-SHELL-015).");
      IO.Put_Line ("FUNC-SHELL-014: --tag stays suggested after use (repeatable);");
      IO.Put_Line ("an already-used non-repeatable option (--project-dir) is dropped from TAB.");
   end Handle_Project_Build;

end Completion_Demo_Handler;
