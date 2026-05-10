-------------------------------------------------------------------------------
--  Completion Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;

with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with String_Types;          use String_Types;

package body Completion_Demo_Handler is

   package IO renames Ada.Text_IO;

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
      IO.New_Line;
      IO.Put_Line ("Try:");
      IO.Put_Line ("  completion_demo completion bash");
      IO.Put_Line ("  completion_demo generate --output ./demo.sh --format json");
      IO.Put_Line ("  completion_demo inspect --config-dir ~/.config/completion_demo");
   end Handle_Root;

   procedure Handle_Generate (Context : in out Ctx.Execution_Context) is
      Output_Path : constant String :=
        Ctx.Get_Option_Or (Context, To_String_Type ("output"), To_String_Type ("stdout"));
      Format_Name : constant String := Ctx.Get_Option_Or (Context, To_String_Type ("format"), To_String_Type ("text"));
   begin
      IO.Put_Line ("=== Completion Generate Demo ===");
      IO.Put_Line ("Command: " & Ctx.Get_Command_Name (Context));
      IO.Put_Line ("Output option (--output, Value_Hint => File_Path): " & Output_Path);
      IO.Put_Line ("Format option (--format, Completion_Provider): " & Format_Name);
   end Handle_Generate;

   procedure Handle_Inspect (Context : in out Ctx.Execution_Context) is
      Config_Directory : constant String :=
        Ctx.Get_Option_Or (Context, To_String_Type ("config-dir"), To_String_Type ("<unset>"));
   begin
      IO.Put_Line ("=== Completion Inspect Demo ===");
      IO.Put_Line ("Command: " & Ctx.Get_Command_Name (Context));
      IO.Put_Line ("Config directory (--config-dir, Value_Hint => Dir_Path): " & Config_Directory);
   end Handle_Inspect;

end Completion_Demo_Handler;
