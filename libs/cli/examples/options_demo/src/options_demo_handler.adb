-------------------------------------------------------------------------------
--  Options Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Options_Demo_Types;

package body Options_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Options_Demo_Types;

   --  Helper to convert string to Output_Format (case-insensitive)
   function To_Format (S : String) return Types.Output_Format is
   begin
      if S = "json" or else S = "Json" or else S = "JSON" then
         return Types.Json;
      elsif S = "xml" or else S = "Xml" or else S = "XML" then
         return Types.Xml;
      else
         return Types.Text;
      end if;
   end To_Format;

   procedure Handle_Options (Context : in Out Ctx.Execution_Context) is
      --  Get option values from context (as strings)
      Port_Str   : constant String := Ctx.Get_Option_Or (Context, "port", "8080");
      Format_Str : constant String := Ctx.Get_Option_Or (Context, "format", "text");

      --  Convert to typed values (with automatic validation via Ada type system)
      Port_Value   : Types.Port_Number;
      Format_Value : Types.Output_Format;
   begin
      IO.Put_Line ("=== Options Demo Output ===");
      IO.New_Line;
      
      --  Parse port with range validation
      begin
         Port_Value := Types.Port_Number'Value (Port_Str);
         IO.Put_Line ("Port (-p, --port):");
         IO.Put_Line ("  Value: " & Types.Port_Number'Image (Port_Value));
         IO.Put_Line ("  Range: 0 .. 65_535 (validated automatically)");
      exception
         when Constraint_Error =>
            IO.Put_Line ("Port (-p, --port):");
            IO.Put_Line ("  ERROR: '" & Port_Str & "' is not valid (must be 0..65_535)");
            Ctx.Set_Exit_Code (Context, 1);
            return;
      end;
      IO.New_Line;

      --  Parse format with enum validation
      Format_Value := To_Format (Format_Str);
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
      IO.Put_Line ("Try: options_demo --port=99999 (shows validation error)");
      IO.Put_Line ("Try: options_demo --help (to see type info in help)");

   end Handle_Options;

end Options_Demo_Handler;
