-------------------------------------------------------------------------------
--  Options Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This handler demonstrates TYPE-SAFE value access via the CAPTURED-HANDLE
--  pattern (FUNC-HCAA-001..005):
--
--  This handler demonstrates TYPE-SAFE value access using the
--  captured-handle pattern (FUNC-HCAA-002, ADR-0015):
--    - Reads typed option values through the shared handles declared in
--      Options_Demo_Types — no Ctx.Get_Argument_Ref calls.
--    - Type conversion and range/enum validation happened at parse time.
--
--  Pattern:
--    Types.Port_Options.Get_Value (Types.Port_Option)   -> Port_Number
--    Types.Format_Options.Get_Value (Types.Format_Option) -> Output_Format
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Options_Demo_Types;

package body Options_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Options_Demo_Types;

   procedure Handle_Options (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      --  Read typed values directly through the shared handles declared in
      --  Options_Demo_Types — no Ctx.Get_Argument_Ref calls (FUNC-HCAA-002).
      Port_Value   : constant Types.Port_Number :=
        (if Types.Port_Options.Has_Value (Types.Port_Option)
         then Types.Port_Options.Get_Value (Types.Port_Option)
         else 8080);
      Format_Value : constant Types.Output_Format :=
        (if Types.Format_Options.Has_Value (Types.Format_Option)
         then Types.Format_Options.Get_Value (Types.Format_Option)
         else Types.Text);
   begin
      IO.Put_Line ("=== Options Demo Output ===");
      IO.New_Line;

      --  Port value is already validated and typed
      IO.Put_Line ("Port (-p, --port):");
      IO.Put_Line ("  Value: " & Types.Port_Number'Image (Port_Value));
      IO.Put_Line ("  Range: 0 .. 65_535 (validated during parsing)");
      IO.New_Line;

      --  Format value is already validated and typed
      IO.Put_Line ("Format (-f, --format):");
      IO.Put_Line ("  Value: " & Types.Output_Format'Image (Format_Value));
      IO.Put_Line ("  Allowed: text, json, xml");
      IO.New_Line;

      --  Demonstrate using typed values for logic
      case Format_Value is
         when Types.Text =>
            IO.Put_Line ("Output: Plain text format selected");

         when Types.Json =>
            IO.Put_Line ("Output: JSON format selected");

         when Types.Xml  =>
            IO.Put_Line ("Output: XML format selected");
      end case;

      IO.New_Line;
      IO.Put_Line ("Try: options_demo --port=3000 --format=json");
      IO.Put_Line ("Try: options_demo --port=99999 (validation error at parse time)");
      IO.Put_Line ("Try: options_demo --help (to see type info in help)");

   end Handle_Options;

end Options_Demo_Handler;
