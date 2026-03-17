-------------------------------------------------------------------------------
--  Options Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This handler demonstrates TYPE-SAFE value access:
--    - Uses Ctx.Get_Argument_Ref to retrieve typed argument references
--    - Uses typed package Get_Value for direct type-safe access
--    - NO manual Integer'Value or string conversion needed
--    - Type conversion errors are caught during parsing, not here
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Options_Demo_Types;

package body Options_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Options_Demo_Types;

   procedure Handle_Options (Context : in out Ctx.Execution_Context) is
      --  Get typed values directly - no manual string conversion needed!
      --  Type conversion happened during parsing via Add_Value_From_String.
      Port_Value   : constant Types.Port_Number :=
        Types.Port_Options.Get_Value
          (Ctx.Get_Argument_Ref (Context, To_String_Type ("port")));
      Format_Value : constant Types.Output_Format :=
        Types.Format_Options.Get_Value
          (Ctx.Get_Argument_Ref (Context, To_String_Type ("format")));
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

         when Types.Xml =>
            IO.Put_Line ("Output: XML format selected");
      end case;

      IO.New_Line;
      IO.Put_Line ("Try: options_demo --port=3000 --format=json");
      IO.Put_Line
        ("Try: options_demo --port=99999 (validation error at parse time)");
      IO.Put_Line ("Try: options_demo --help (to see type info in help)");

   end Handle_Options;

end Options_Demo_Handler;
