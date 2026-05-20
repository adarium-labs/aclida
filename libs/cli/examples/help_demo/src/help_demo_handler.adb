-------------------------------------------------------------------------------
--  Help Demo Handler - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Help_Demo_Handler is

   package IO renames Ada.Text_IO;

   function Get_Help_Format (Value : Help_Output_Format) return Hlp.Help_Format is
   begin
      case Value is
         when Terminal =>
            return Hlp.Format_Terminal;

         when Markdown =>
            return Hlp.Format_Markdown;

         when Man      =>
            return Hlp.Format_Man_Page;

         when Color    =>
            return Hlp.Format_Terminal_Color;
      end case;
   end Get_Help_Format;

   function Generate_Custom_Help
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Format : Hlp.Help_Format) return String
   is
      Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
   begin
      Hlp.Add_Example
        (Help_Data, To_String_Type ("Basic file processing"), To_String_Type ("help_demo --input data.txt"));

      Hlp.Add_Example
        (Help_Data,
         To_String_Type ("Process with output file"),
         To_String_Type ("help_demo -i input.txt -o output.txt"));

      Hlp.Add_Example
        (Help_Data, To_String_Type ("Verbose processing"), To_String_Type ("help_demo --input data.txt --verbose"));

      Hlp.Add_Example (Help_Data, To_String_Type ("Get markdown help"), To_String_Type ("help_demo --format=markdown"));
      Hlp.Add_Example (Help_Data, To_String_Type ("Get man page help"), To_String_Type ("help_demo --format=man"));

      Hlp.Add_See_Also (Help_Data, To_String_Type ("flags_demo"));
      Hlp.Add_See_Also (Help_Data, To_String_Type ("options_demo"));
      Hlp.Add_See_Also (Help_Data, To_String_Type ("validation_app"));

      return Hlp.To_String (Hlp.Generate_Help (Registry, Root_Id, Format, Help_Data));
   end Generate_Custom_Help;

   procedure Handle_Demo (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Format_Value : constant Help_Output_Format :=
        (if Format_Options.Has_Value (Format_Option) then Format_Options.Get_Value (Format_Option) else Terminal);
      Input_Str    : constant String :=
        (if Strings.Has_Value (Input_Option) then To_Latin_1 (Strings.Get_Value (Input_Option)) else "");
      Output_Str   : constant String :=
        (if Strings.Has_Value (Output_Option) then To_Latin_1 (Strings.Get_Value (Output_Option)) else "");
      Verbose      : constant Boolean := Verbose_Flag.Is_Set;
      Format_Str   : constant String := Help_Output_Format'Image (Format_Value);
      Help_Format  : constant Hlp.Help_Format := Get_Help_Format (Format_Value);
      pragma Unreferenced (Help_Format);
   begin
      if Format_Value /= Terminal and then Input_Str = "" then
         IO.Put_Line ("Use --help for help, or specify --input for processing.");
         IO.Put_Line ("Format '" & Format_Str & "' requires custom help data.");
         IO.New_Line;
         IO.Put_Line ("The --format option demonstrates that different help formats");
         IO.Put_Line ("(terminal, markdown, man, color) can be generated using:");
         IO.Put_Line ("  Aclida.CLI.Help.Generate_Help with custom Help_Data");
         return;
      end if;

      if Input_Str = "" then
         IO.Put_Line ("No input file specified. Use --help for usage.");
         return;
      end if;

      IO.Put_Line ("=== Help Demo Processing ===");
      IO.New_Line;

      if Verbose then
         IO.Put_Line ("[Verbose] Starting file processing...");
      end if;

      IO.Put_Line ("Input:  " & Input_Str);
      IO.Put_Line ("Output: " & (if Output_Str /= "" then Output_Str else "stdout"));

      if Verbose then
         IO.Put_Line ("[Verbose] Processing complete.");
      end if;

      IO.New_Line;
      IO.Put_Line ("Processing complete. (This is a demo - no actual processing occurs.)");
      IO.New_Line;
      IO.Put_Line ("Try 'help_demo --help' to see help output.");
   end Handle_Demo;

end Help_Demo_Handler;
