-------------------------------------------------------------------------------
--  Completion Demo Handler - Command Handlers for Completion Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Completion_Demo_Handler
--
--  Purpose: Handlers for the completion_demo example.
--
--  Responsibilities:
--    * Expose captured handles so completion_demo.adb can register them.
--    * Provide handler procedures that read parsed values through those
--      handles — never through Ctx.Get_Option_Or (FUNC-HCAA-002).
--
--  External Effects: Writes to Ada.Text_IO standard output.
--  Thread Safety: Not applicable (single-threaded CLI example).
--  SPARK Status: Not Applicable.

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Completion;
with String_Types; use String_Types;

package Completion_Demo_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Completion renames Aclida.CLI.Completion;

   ---------------------------------------------------------------------------
   --  Completion provider (declared before handles that reference it)
   --
   --  Returns json / yaml / text completion suggestions for --format.
   ---------------------------------------------------------------------------

   function Provide_Format_Completions (Incomplete : String_Type) return Completion.Completion_Result;

   ---------------------------------------------------------------------------
   --  Captured Handles  (Registration Site)
   --
   --  Allocated at elaboration time.  completion_demo.adb registers each
   --  handle on the appropriate subcommand.  Handler bodies read parsed
   --  values directly through Is_Set / Args.Get_Value — no Ctx lookups.
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   --  generate --output: file-path hint for shell-native path completion.
   Output_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("output"),
        Short_Name  => 'o',
        Description => To_String_Type ("Write generated output to a file"),
        Value_Hint  => Completion.File_Path);

   --  generate --format: custom completion provider with json/yaml/text values.
   Format_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name           => To_String_Type ("format"),
        Short_Name          => 'f',
        Description         => To_String_Type ("Choose json, yaml, or text"),
        Completion_Provider => Provide_Format_Completions'Access);

   --  inspect --config-dir: directory-path hint for shell-native dir completion.
   Config_Dir_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("config-dir"),
        Description => To_String_Type ("Inspect a shell configuration directory"),
        Value_Hint  => Completion.Dir_Path);

   ---------------------------------------------------------------------------
   --  Handler procedures
   ---------------------------------------------------------------------------

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Generate (Context : in out Ctx.Execution_Context);
   procedure Handle_Inspect (Context : in out Ctx.Execution_Context);

end Completion_Demo_Handler;
